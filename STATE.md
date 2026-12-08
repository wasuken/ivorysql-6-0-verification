# IvorySQL 6.0 検証プロジェクト 状態管理ファイル

> このファイルは作業の進行に合わせて更新する。各フェーズ終了ごとに、状態・実施内容・結果ファイルへの参照・発見事項を記録する。
> 状態の表記：`未着手` / `実施中` / `完了` / `ブロック`（理由必須） / `未実施`（理由必須）

## 現在の状態

- 全体ステータス：完了
- 現在のフェーズ：4
- Oracle互換モードのポート：1521（コンテナ内のTCP）
- 最終更新：2026-12-08T09:31:57+09:00

## フェーズ進捗

### フェーズ0：環境構築とモード確認 — 完了

- Docker サーバー `29.10.1` への接続が回復。指定の2イメージを [docker-compose.yml](docker-compose.yml) で起動し、両サービスへの接続を確認した。テスト用のリスナーはホストに公開せず、コンテナ内のTCPで接続した。
- 5432 の `SHOW ivorysql.compatible_mode` は `pg`、1521 は `oracle`。
- 両ポートの `SELECT version()` は同一。`PostgreSQL 19.0 (IvorySQL 6.0) on x86_64-pc-linux-gnu, compiled by gcc (GCC) 8.5.0 20210514 (Red Hat 8.5.0-31), 64-bit`
- PostgreSQL 19 の `SELECT version()` は `PostgreSQL 19.0 (Debian 19.0-1.pgdg13+1) on x86_64-pc-linux-gnu, compiled by gcc (Debian 14.2.0-19) 14.2.0, 64-bit`。
- 両リスナーのシステム識別子は `7716705453548003364`。5432 で表に投入した `600` を 1521 から読み取り、データの共有を確認した。確認用の表とスキーマは削除済み。
- 実行ログ：[起動・接続・モード確認](results/20261208T081719+0900_phase0.log)

### フェーズ1：Oracle互換テスト — 完了

| # | テスト | 結果（合格/不一致/未実施） | 実出力の保存先 | 備考 |
|---|---|---|---|---|
| 01 | 空文字列とNULL | 合格 | [実出力](results/20261208T081953+0900_compat_01_empty_null.log) | `IS_NULL`、`[NULL]` [Nulls](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/Nulls.html)、[LENGTH](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/LENGTH.html) |
| 02 | ROWNUMの評価順序 | 合格 | [実出力](results/20261208T081953+0900_compat_02_rownum.log) | `50,30,10`。Oracleの仕様では最初に選ばれる行はアクセス経路に依存する。 [ROWNUM](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/ROWNUM-Pseudocolumn.html) |
| 03 | 自律トランザクション | 不一致 | [実出力](results/20261208T081953+0900_compat_03_autonomous.log) | 匿名ブロックで `cache lookup failed for function 0`。psql が停止して明示 `ROLLBACK` と最終SELECTに到達せず、接続終了後の別セッションで0行を確認した。[事後確認](results/20261208T081953+0900_compat_03_after_error.log) [Autonomous Transactions](https://docs.oracle.com/en/database/oracle/oracle-database/19/lnpls/autonomous-transactions.html) |
| 04 | CONNECT BY階層問い合わせ | 不一致 | [実出力](results/20261208T081953+0900_compat_04_connect_by.log) | `START WITH` の `WITH` で構文エラー。 [Hierarchical Queries](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/Hierarchical-Queries.html) |
| 05 | DUAL表とSYSDATE | 合格 | [実出力](results/20261208T081953+0900_compat_05_sysdate.log) | 単独表示は `2026-12-07` と `2026-12-08`。明示書式で両方の時刻は `23:19:53`、差は `1` 日。 [SYSDATE](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/SYSDATE.html)、[Data Types](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/Data-Types.html) |
| 06 | シーケンス | 合格 | [実出力](results/20261208T081953+0900_compat_06_sequence.log) | `1,2,2`。 [Sequence Pseudocolumns](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/Sequence-Pseudocolumns.html) |
| 07 | DECODE / NVL / NVL2 | 合格 | [実出力](results/20261208T081953+0900_compat_07_decode_nvl.log) | `one`、`fallback`、`notnull`。 [DECODE](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/DECODE.html)、[NVL](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/NVL.html)、[NVL2](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/NVL2.html) |
| 08 | (+) 外部結合 | 合格 | [実出力](results/20261208T081953+0900_compat_08_outer_join.log) | `(1,10)` と `(2,NULL)`。 [Joins](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/Joins.html) |
| 09 | MINUS | 不一致 | [実出力](results/20261208T081953+0900_compat_09_minus.log) | `MINUS` の直後の `SELECT` で構文エラー。 [Set Operators](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/The-UNION-ALL-INTERSECT-MINUS-Operators.html) |
| 10 | LISTAGG | 合格 | [実出力](results/20261208T081953+0900_compat_10_listagg.log) | `Alice,Bob,Charlie`。 [LISTAGG](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/LISTAGG.html) |
| 11 | PL/SQL例外 | 不一致 | [実出力](results/20261208T081953+0900_compat_11_plsql_exception.log) | `procedure raise_application_error(pg_catalog.int4, unknown) does not exist`。`-20001` は伝播しなかった。 [PL/SQL Error Handling](https://docs.oracle.com/en/database/oracle/oracle-database/19/lnpls/plsql-error-handling.html) |
| 12 | DBMS_OUTPUT | 合格 | [実出力](results/20261208T081953+0900_compat_12_dbms_output.log) | `DO` で正常終了。 [DBMS_OUTPUT](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_OUTPUT.html) |
| 13 | Oracle型 | 合格 | [実出力](results/20261208T081953+0900_compat_13_oracle_types.log) | `Alice`、`1234.56`、`2026-12-08 13:14:15`。 [Data Types](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/Data-Types.html) |

1521 に対して番号順に13件を実行し、9件合格、4件不一致。03 は IvorySQL の手順に従って事前に `dblink` を作成した。[IvorySQL 6.0 の自律トランザクション](https://docs.ivorysql.org/en/ivorysql-doc/v6.0/ivorysql.pdf#page=141)

### フェーズ2：テストデータ生成 — 完了

- 生成方法：5432 で両環境に同じ [スキーマと決定的な生成SQL](sql/data/01_generate.sql) を実行。部署は均等配分し、従業員1名につき給与履歴を3件生成。給与履歴の主キーは `(emp_id, from_date)`。各表の統計を `ANALYZE` で収集した。
- departments 件数（IvorySQL / PG19）：100 / 100
- employees 件数（IvorySQL / PG19）：1,000,000 / 1,000,000
- salaries 件数（IvorySQL / PG19）：3,000,000 / 3,000,000

- 件数確認ログ：[IvorySQL 5432](results/20261208T0821_phase2_ivorysql_pg.log)、[IvorySQL 1521](results/20261208T0821_phase2_ivorysql_oracle.log)、[PostgreSQL 19](results/20261208T0821_phase2_postgres.log)。1521 でも同じ件数を確認。

### フェーズ3：性能測定 — 完了

`psql` の `\timing` に表示された `EXPLAIN (ANALYZE, BUFFERS)` 文の経過時間（ms）を実行順に記載した。リンク先にはサーバー側の `Execution Time` と実行計画も含む。IvorySQL は1521、PostgreSQL 19は5432で実行した。

| クエリ | IvorySQL 1回目 / 2回目 / 3回目 | PostgreSQL 19 1回目 / 2回目 / 3回目 | 確認結果 |
|---|---:|---:|---|
| 重いJOIN | [984.371](results/20261208T082218+0900_perf_01_join_oracle_1.log) / [966.956](results/20261208T082218+0900_perf_01_join_oracle_2.log) / [981.817](results/20261208T082218+0900_perf_01_join_oracle_3.log) | [786.302](results/20261208T082218+0900_perf_01_join_postgres_1.log) / [750.252](results/20261208T082218+0900_perf_01_join_postgres_2.log) / [739.180](results/20261208T082218+0900_perf_01_join_postgres_3.log) | 給与履歴300万行を走査し、100部署を集計。 |
| 大量UPDATE（単純） | [18809.177](results/20261208T082218+0900_perf_02_update_simple_oracle_1.log) / [19331.977](results/20261208T082218+0900_perf_02_update_simple_oracle_2.log) / [17162.855](results/20261208T082218+0900_perf_02_update_simple_oracle_3.log) | [13221.915](results/20261208T082218+0900_perf_02_update_simple_postgres_1.log) / [13983.339](results/20261208T082218+0900_perf_02_update_simple_postgres_2.log) / [13286.344](results/20261208T082218+0900_perf_02_update_simple_postgres_3.log) | 給与履歴240万行（80%）を更新対象として走査。 |
| 大量UPDATE（相関） | [15574.383](results/20261208T082218+0900_perf_03_update_correlated_oracle_1.log) / [13337.396](results/20261208T082218+0900_perf_03_update_correlated_oracle_2.log) / [13622.900](results/20261208T082218+0900_perf_03_update_correlated_oracle_3.log) | [8835.680](results/20261208T082218+0900_perf_03_update_correlated_postgres_1.log) / [9267.492](results/20261208T082218+0900_perf_03_update_correlated_postgres_2.log) / [9770.206](results/20261208T082218+0900_perf_03_update_correlated_postgres_3.log) | 従業員100万行について給与履歴の平均を集計。 |

- 1回目の直前に対象コンテナを再起動し、DBの共有バッファを初期化した。2・3回目は再起動せず、直前の測定で温まったキャッシュを使った。ホストのOSキャッシュは消去していないため、1回目はDBの共有バッファについてのコールド条件。
- UPDATE は各回をトランザクションで実行して測定後にロールバックした。給与と平均給与の論理値は各回の開始時に同じ。ロールバックで生じる不要な行バージョンやWALは残り得るため、物理状態には前回の影響がある。
- チューニング変更はなし。両環境で同じ初期スキーマと主キーを使った。
- PostgreSQLのJOIN前の起動確認で確認用SQLの引用符に誤りがあり、その時点では測定を実行していない。確認文を修正し、再起動からやり直した。[最初の起動確認](results/20261208T082218+0900_perf_01_join_postgres_restart.log)、[再確認](results/20261208T082218+0900_perf_01_join_postgres_restart_retry.log)

### フェーズ4：サマリ — 完了

#### Oracle互換テスト

| # | 判定 | 実出力と期待との差異 |
|---|---|---|
| 01 | 合格 | 空文字列はNULL扱い。`IS_NULL` とNULLを確認。 |
| 02 | 合格 | `50,30,10`。テスト用の5行ではソート前に3行を選択。 |
| 03 | 不一致 | 自律ブロックで `cache lookup failed for function 0`。期待は自律側の行だけだが、明示的ロールバック後に0行。[補足ログ](results/20261208T082638+0900_compat_03_explicit_rollback.log) |
| 04 | 不一致 | `START WITH` の `WITH` で構文エラー。期待した `LEVEL` 1・2・3は取得できなかった。 |
| 05 | 合格 | `SYSDATE` の時刻を明示書式で確認し、`+ 1` は同時刻の翌日。 |
| 06 | 合格 | `NEXTVAL` が 1、2、`CURRVAL` が 2。 |
| 07 | 合格 | `one`、`fallback`、`notnull`。 |
| 08 | 合格 | 一致行とNULL補完された左側の行が各1件。 |
| 09 | 不一致 | `MINUS` 後の `SELECT` で構文エラー。期待した差集合は取得できなかった。 |
| 10 | 合格 | `Alice,Bob,Charlie`。 |
| 11 | 不一致 | `raise_application_error` の手続きが見つからず、期待した `-20001` が伝播しなかった。 |
| 12 | 合格 | `DBMS_OUTPUT.PUT_LINE` を含むブロックが正常終了。 |
| 13 | 合格 | 文字列、精度付き数値、時刻を含むDATEを往復できた。 |

**合計 13件、合格9件、不一致4件、未実施0件。** フェーズ1の表から実出力とOracle公式仕様を参照できる。03の補足確認は同じSQLに `ON_ERROR_STOP=0` を指定して実行した。終了コードが0でもブロック内のエラーは再現し、明示的な `ROLLBACK` 後に行は残らなかった。

#### 性能測定

単位はms。各条件3回の `psql` 経過時間の中央値を用い、比率は IvorySQL ÷ PostgreSQL 19。

| クエリ | IvorySQL 6.0 | PostgreSQL 19 | 比率 |
|---|---:|---:|---:|
| 重いJOIN | 981.817 | 750.252 | 1.309 |
| 大量UPDATE（単純） | 18809.177 | 13286.344 | 1.416 |
| 大量UPDATE（相関） | 13622.900 | 9267.492 | 1.470 |

#### 発見事項

- この構成では3項目すべてで IvorySQL の中央値が長かった。JOINは両環境で給与履歴を並列シーケンシャルスキャンし、並列ハッシュ結合で一時ブロックの読み書きが発生した。
- 初回のDocker APIの権限エラーは再開時に解消した。PostgreSQLのJOIN前の確認用SQLの誤りは最初の測定前に修正した。必須の未実施項目はない。
- 再実行用の [run_all.sh](run_all.sh) は実行ごとに専用のComposeプロジェクトを作り、ログを `results/` のタイムスタンプ付きディレクトリに保存する。実測には個別のDockerコマンドを使用し、スクリプトはBash構文と模擬Dockerコマンドによる制御フローを確認した。

## 発見事項ログ

（不一致、想定外の挙動、ブロッカーを時系列で記録する）

- 2026-12-08T07:57:18+09:00：Docker API の接続権限エラー。[実行ログ](results/20261208T075718+0900_phase0.log)
- 2026-12-08T08:14:22+09:00：Docker API の接続権限エラーが再現。フェーズ0で停止。[再確認ログ](results/20261208T081422+0900_phase0.log)
- Docker API への接続が回復し、フェーズ0を完了。[起動・接続・モード確認](results/20261208T081719+0900_phase0.log)
- フェーズ1で 03（匿名ブロックの自律トランザクション）、04（階層問い合わせ）、09（MINUS）、11（アプリケーションエラーの伝播）が不一致。
- フェーズ3で18回の計測を完了。PostgreSQLのJOIN前の確認用SQLは引用符を修正して再確認した。

## 失敗4件の掘り下げ

- 2026年12月8日、新しい Compose プロジェクトで `./run_failures.sh` を実行し、終了コード0を確認した。IvorySQL 6.0（PostgreSQL 19.0）の TCP 1521 に接続し、Oracleモード、DB `ivorysql`、スキーマ `public` を確認した。 [環境確認ログ](results/20261208T093157+0900_191118_failures_environment.log)、[FAILURES.md](FAILURES.md)
- 再現に使用した `ivorysql/ivorysql:6.0-ubi8` のイメージ digest は `sha256:eede7ca660491c109155b964b92bfb92b2a2ddeac06c3e0e57e6546c1b855bcb`。
- #03 自律トランザクション — 不一致(B、COMMIT制約あり)。匿名ブロックの自律実行は `XX000`。名前付き手続きでも内部 `COMMIT` は `2D000`。内部 `COMMIT` なしでは自律側の1行が残るが、Oracleの挙動とは異なる。 [実測ログ](results/20261208T093157+0900_191118_failures_03_autonomous.log)
- #04 CONNECT BY — A（未対応）。6.0の公開文法に階層問い合わせ句がなく、両句順、`PRIOR` の位置違い、`LEVEL` なしでも `42601`。対照の再帰CTEは深さ1・2・3。[実測ログ](results/20261208T093157+0900_191118_failures_04_connect_by.log)
- #09 MINUS — A（未対応）。6.0の公開文法に集合演算子 `MINUS` がなく、DUAL・実表の全変種で `42601`。`EXCEPT` は成功。[実測ログ](results/20261208T093157+0900_191118_failures_09_minus.log)
- #11 raise_application_error — A（未対応）。Oracleの仕様に沿った名前付き手続きでも `42883`、修飾形は `3F000`。カタログに `DBMS_STANDARD` の仕様・本体が存在しない。[名前付き手続き](results/20261208T093157+0900_191118_failures_11_stored_procedure.log)、[パッケージ一覧](results/20261208T093157+0900_191118_failures_11_packages.log)
