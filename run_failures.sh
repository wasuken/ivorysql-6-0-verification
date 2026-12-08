#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"

stamp="$(date +%Y%m%dT%H%M%S%z)_$$"
project="ivorysql-failures-$(date +%Y%m%d%H%M%S)-$$"
compose=(docker compose --project-name "$project")
log_prefix="results/${stamp}_failures"
environment_log="${log_prefix}_environment.log"

mkdir -p results
set -o noclobber
printf 'Compose project %s\nLogs %s_*.log\n' "$project" "$log_prefix"
trap 'printf "Run failed. See %s_*.log\n" "$log_prefix" >&2' ERR

psql_oracle() {
    "${compose[@]}" exec -T ivorysql sh -c '
        PGPASSWORD="$IVORYSQL_PASSWORD" exec psql -X -h 127.0.0.1 -p 1521 \
            -U "$IVORYSQL_USER" -d "$IVORYSQL_DB" -v ON_ERROR_STOP=1 "$@" 2>&1
    ' sh "$@"
}

{
    printf 'compose_project=%s\n' "$project"
    "${compose[@]}" up -d ivorysql
    container_id=$("${compose[@]}" ps -q ivorysql)
    image_id=$(docker inspect --format '{{.Image}}' "$container_id")
    image_digest=$(docker image inspect --format '{{range .RepoDigests}}{{println .}}{{end}}' "$image_id" |
        awk '/^ivorysql\/ivorysql@sha256:/ && !found {print; found=1} END {if (!found) exit 1}')
    printf 'image_digest=%s\n' "$image_digest"

    for ((attempt=1; attempt<=90; attempt++)); do
        if mode=$(psql_oracle -At -c 'SHOW ivorysql.compatible_mode'); then
            break
        fi
        if (( attempt == 90 )); then
            printf '%s\n' "$mode"
            exit 1
        fi
        sleep 1
    done
    printf 'port=1521\ncompatible_mode=%s\n' "$mode"
    [[ "$mode" == oracle ]]
    psql_oracle -At -c 'SELECT version(), current_database(), current_schema()'
} >"$environment_log" 2>&1

for sql_file in sql/failures/*.sql; do
    test_name=${sql_file##*/}
    logfile="${log_prefix}_${test_name%.sql}.log"
    status=0
    psql_oracle -a -f - <"$sql_file" >"$logfile" 2>&1 || status=$?
    printf 'exit=%s\n' "$status" >>"$logfile"
    (( status == 0 )) || exit "$status"
done
