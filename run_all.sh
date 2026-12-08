#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"

stamp="$(date +%Y%m%dT%H%M%S%z)_$$"
results="results/$stamp"
mkdir -p "$results"
compose=(docker compose --project-name "ivorysql-check-$(date +%Y%m%d%H%M%S)-$$")

psql_at() {
    local service=$1 port=$2
    shift 2
    "${compose[@]}" exec -T "$service" env "PGPASSWORD=${service}_check_dummy" \
        psql -X -h 127.0.0.1 -p "$port" -U "$service" -d "$service" \
        -v ON_ERROR_STOP=1 "$@"
}

run_logged() {
    local logfile=$1 status=0
    shift
    "$@" >"$logfile" 2>&1 || status=$?
    printf 'exit=%s\n' "$status" >>"$logfile"
    return "$status"
}

expect_line() {
    if ! grep -Fxq -- "$1" "$2"; then
        printf 'Expected %s in %s\n' "$1" "$2" >&2
        return 1
    fi
}

wait_for_database() {
    local service=$1 port=$2 probe=$3 expected=$4 attempt output
    for ((attempt=1; attempt<=15; attempt++)); do
        if output=$(psql_at "$service" "$port" -At -c "$probe" 2>&1); then
            printf '%s\n' "$output"
            [[ "$output" == "$expected" ]]
            return
        fi
        printf '%s\n' "$output"
        sleep 1
    done
    return 1
}

printf 'Results directory %s\n' "$results"
printf 'Compose project %s\n' "${compose[3]}"
trap 'printf "Run blocked. See %s\n" "$results" >&2' ERR

run_logged "$results/00_docker.log" docker info --format '{{.ServerVersion}}'
run_logged "$results/00_up.log" "${compose[@]}" up -d --wait --wait-timeout 90
run_logged "$results/00_ivorysql_ready.log" wait_for_database ivorysql 5432 'SELECT 1' 1
run_logged "$results/00_postgres_ready.log" wait_for_database postgres 5432 'SELECT 1' 1
run_logged "$results/00_ps.log" "${compose[@]}" ps
for port in 5432 1521; do
    run_logged "$results/00_ivorysql_$port.log" psql_at ivorysql "$port" -At \
        -c 'SHOW ivorysql.compatible_mode' -c 'SELECT version()' \
        -c 'SELECT system_identifier FROM pg_control_system()'
done
expect_line pg "$results/00_ivorysql_5432.log"
expect_line oracle "$results/00_ivorysql_1521.log"
run_logged "$results/00_postgres.log" psql_at postgres 5432 -At \
    -c 'SELECT version()' -c 'SHOW server_version_num'
grep -Eq '^19[0-9]{4}$' "$results/00_postgres.log"
run_logged "$results/00_shared_write.log" psql_at ivorysql 5432 -At \
    -c 'CREATE TABLE ivorysql_check_phase0_marker (id integer)' \
    -c 'INSERT INTO ivorysql_check_phase0_marker VALUES (600)'
run_logged "$results/00_shared_read.log" psql_at ivorysql 1521 -At \
    -c 'SELECT id FROM ivorysql_check_phase0_marker'
expect_line 600 "$results/00_shared_read.log"
run_logged "$results/00_shared_cleanup.log" psql_at ivorysql 5432 -At \
    -c 'DROP TABLE ivorysql_check_phase0_marker'

for sql_file in sql/compat/*.sql; do
    test_name=${sql_file##*/}
    status=0
    run_logged "$results/compat_${test_name%.sql}.log" psql_at ivorysql 1521 \
        -At -a -P 'null=[NULL]' -f - <"$sql_file" || status=$?
    case "$status" in
        0 | 3) ;; # A SQL error is evidence for the individual test.
        *) printf 'Compatibility run blocked. See %s\n' "$results" >&2; exit "$status" ;;
    esac
done

for service in ivorysql postgres; do
    run_logged "$results/data_${service}_generate.log" psql_at "$service" 5432 \
        -At -a -f - <sql/data/01_generate.sql
    run_logged "$results/data_${service}_5432.log" psql_at "$service" 5432 \
        -At -a -f - <sql/data/02_verify.sql
done
run_logged "$results/data_ivorysql_1521.log" psql_at ivorysql 1521 \
    -At -a -f - <sql/data/02_verify.sql
for logfile in "$results"/data_*_*.log; do
    case "$logfile" in
        *_generate.log) continue ;;
    esac
    expect_line 'departments|100' "$logfile"
    expect_line 'employees|1000000' "$logfile"
    expect_line 'salaries|3000000' "$logfile"
done

for workload in 01_join 02_update_simple 03_update_correlated; do
    for engine in oracle postgres; do
        service=postgres port=5432 probe='SELECT 1' expected=1
        if [[ "$engine" == oracle ]]; then
            service=ivorysql port=1521 probe='SHOW ivorysql.compatible_mode' expected=oracle
        fi
        name="${workload}_${engine}"
        run_logged "$results/perf_${name}_restart.log" "${compose[@]}" restart "$service"
        run_logged "$results/perf_${name}_ready.log" wait_for_database "$service" "$port" "$probe" "$expected"
        for trial in 1 2 3; do
            run_logged "$results/perf_${name}_${trial}.log" psql_at "$service" "$port" \
                -a -f - <"sql/perf/$name.sql"
        done
    done
done

printf 'Review the compatibility outcomes and all three timings per workload in %s\n' "$results"
