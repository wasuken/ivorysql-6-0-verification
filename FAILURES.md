# IvorySQL 6.0 互換テスト不一致4件の原因調査

調査日 2026年12月8日。対象は `ivorysql/ivorysql:6.0-ubi8`。全SQLを TCP 1521 のOracle互換モードで実行した。事前の `SELECT version()` は `PostgreSQL 19.0 (IvorySQL 6.0)`、データベースは `ivorysql`、現在のスキーマは `public`。 [環境確認ログ](results/20261208T093157+0900_191118_failures_environment.log)

| # | 分類 | 確認した原因 |
|---|---|---|
| 03 自律トランザクション | **B（実装バグ）** | 匿名ブロックの自律実行は `XX000`。名前付き手続きの内部 `COMMIT` は `2D000`。内部 `COMMIT` なしで自律側の1行が残る挙動はOracleと異なる。 |
| 04 CONNECT BY | **A（未対応）** | 検証した6.0のOracleパーサーには階層問い合わせの句がなく、句順・`PRIOR` の位置・`LEVEL` の有無によらず構文解析で止まる。 |
| 09 MINUS | **A（未対応）** | 6.0のOracleパーサーに集合演算子 `MINUS` の規則がない。同じ入力の `EXCEPT` は成功した。 |
| 11 raise_application_error | **A（未対応）** | `DBMS_STANDARD` の仕様と本体が存在せず、準拠した名前付き手続きでも呼び出し先を解決できない。 |

AとBが重なる場合は、6.0の公開実装と実測を基準にした。内部エラーが発生する箇所はB、パーサー規則や組み込みの実体が存在しないものはAとした。旧版での記載は版を明記した。前回の不一致判定と期待結果はどの件も維持する。

リポジトリのルートで `./run_failures.sh` を実行すると、新しい Compose プロジェクトで IvorySQL を起動し、TCP 1521 で `sql/failures/*.sql` を実行する。環境確認と各SQLの出力は `results/` に新しいタイムスタンプで保存される。 [再現スクリプト](run_failures.sh)

## #03 自律トランザクション — B（実装バグ）

```sql
DECLARE
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    NULL;
END;
/
```

| 比較した形 | 実測 |
|---|---|
| `PRAGMA` のない匿名ブロック | `DO` で正常終了。 |
| `PRAGMA` と `NULL` だけの匿名ブロック | `XX000: cache lookup failed for function 0`。位置は `plisql_exec_autonomous_function`（`pl_autonomous.c:475`）、文脈は `inline_code_block during function entry`。 |
| 名前付き手続きの宣言部に `PRAGMA`、内部 `COMMIT` なし | `CALL` 成功。外側の `ROLLBACK` 後、自律側の `id=2` だけが残った。 |
| 名前付き手続きの宣言部に `PRAGMA`、内部 `COMMIT` あり | `2D000: invalid transaction termination`、文脈に `COMMIT` と `dblink`。外側のロールバック後は0行。 |
| 前回と同じ匿名ブロックの形（外側のINSERTとロールバック、内側のINSERTと `COMMIT`） | 同じ `XX000` がブロック開始時に発生。明示ロールバック後は0行。 |

6.0のリリースノートでは、Oracle互換48項目の一つとして自律トランザクション（#986）を列挙し、「Use `PRAGMA AUTONOMOUS_TRANSACTION` to run a block or routine in an independent transaction.」と記載する。詳細ガイドの利用上の注意は「explicit `COMMIT` or `ROLLBACK` is not supported」とし、正常終了時に独立接続でコミットすると説明する。 [IvorySQL 6.0 リリースノート](https://docs.ivorysql.org/en/ivorysql-doc/v6.0/release_notes)、[6.0 ガイドの利用上の注意](https://docs.ivorysql.org/en/ivorysql-doc/v6.0/ivorysql.pdf#page=143)

Oracleでは、自律トランザクションを未完了のままブロックから戻ると `ORA-06519` が発生し、未完了のトランザクションは暗黙にロールバックされる。IvorySQLで内部 `COMMIT` なしの名前付き手続きから戻った後に自律側の1行が残るのは、Oracleと異なる挙動である。 [Oracleのエラー解説（OCI-06519）](https://docs.oracle.com/en/error-help/db/oci-06519)、[ORA-06519](https://docs.oracle.com/en/error-help/db/ora-06519/)

Issue #2365 の報告者は、master で匿名ブロック側の2つの関数OIDがともに0となり、通常の関数呼び出しと誤判定されて `pg_proc` のOID 0を参照することが `XX000` の原因だと診断した。また、`dblink` が設定用の `SET` と `CALL` を一括送信するため、接続先の暗黙のトランザクションブロック内で内部 `COMMIT` が拒否され、`2D000` が発生するとしている。本検証では 6.0 で両方のエラーを再現した。修正PR #2366 は2026年12月8日確認時点で Open（未マージ）。 [報告者の診断](https://github.com/IvorySQL/IvorySQL/issues/2365)、[修正PR](https://github.com/IvorySQL/IvorySQL/pull/2366)、[再現SQL](sql/failures/03_autonomous.sql)、[実測ログ](results/20261208T093157+0900_191118_failures_03_autonomous.log)

## #04 CONNECT BY — A（未対応）

```sql
CREATE TEMP TABLE failure04_tree (id integer, parent_id integer);
INSERT INTO failure04_tree VALUES (1, NULL), (2, 1), (3, 2);

SELECT id, LEVEL FROM failure04_tree
START WITH parent_id IS NULL CONNECT BY PRIOR id = parent_id;
```

| 比較した形 | 実測 |
|---|---|
| `CONNECT BY … START WITH …` | `42601`、エラー位置は `BY`。 |
| `START WITH … CONNECT BY …` | `42601`、エラー位置は `WITH`。 |
| `CONNECT BY id = PRIOR parent_id` | `42601`、位置は `BY`。この式では親行側の列が変わる。 |
| `CONNECT BY parent_id = PRIOR id` | 元と同じ子方向の条件も `42601`。位置は `BY`。 |
| `LEVEL` を除外、または `CONNECT BY` のみ | それぞれ `WITH`、`BY` で `42601`。 |
| 同じ3行を再帰CTEでたどる対照 | `(1,1)`、`(2,2)`、`(3,3)`。 |

IvorySQL公式の4.5 Developer Guide「Hierarchy Search」は「`CONNECT BY [ NOCYCLE ] [PRIOR] condition`」で始まる形と「`START WITH condition CONNECT BY`」で始まる形を掲載している。Oracle 19cの構文図も両方の句順を許す。6.0のリリースノートには当該構文の記載を確認できず、公開タグのOracleパーサーの `simple_select` に対応する句がない。診断は両順序とも `ora_scanner_yyerror` であり、データや階層の深さを評価する段階まで到達しない。6.0の検証対象ビルドでは階層問い合わせ構文が未対応と判断した。 [IvorySQL 4.5 Developer Guide](https://docs.ivorysql.org/en/ivorysql-doc/v4.5/v4.5/8)、[IvorySQL 6.0 リリースノート](https://docs.ivorysql.org/en/ivorysql-doc/v6.0/release_notes)、[6.0 のOracle SQL文法](https://raw.githubusercontent.com/IvorySQL/IvorySQL/IvorySQL_6.0/src/backend/oracle_parser/ora_gram.y)、[Oracleの構文図](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/img_text/hierarchical_query_clause.html)、[再現SQL](sql/failures/04_connect_by.sql)、[実測ログ](results/20261208T093157+0900_191118_failures_04_connect_by.log)

## #09 MINUS — A（未対応）

```sql
SELECT 1 FROM DUAL MINUS SELECT 1 FROM DUAL;
```

Oracle仕様では上の差集合は0行。実測は右側の `SELECT` で `42601`。実表の整数列でも、元の `ORDER BY` 付き、`ORDER BY` だけ削除、`VARCHAR2` 列に変更の各ケースで右側の `SELECT` がエラーになった。両オペランドを括弧で囲む形では `MINUS` 自体で `42601`。対照の `EXCEPT` は `DUAL` で0行、実表で整数 `1,3`、文字列 `a,c` を返した。 [Oracle 19c SQLリファレンス](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/The-UNION-ALL-INTERSECT-MINUS-Operators.html)、[再現SQL](sql/failures/09_minus.sql)、[実測ログ](results/20261208T093157+0900_191118_failures_09_minus.log)

IvorySQL公式の5.0ガイド「Minus Operator」は「`select_statement MINUS [ ALL | DISTINCT ] select_statement;`」を掲載している。6.0のリリースノートでは集合演算子 `MINUS` の記載を確認できなかった。公開タグの `simple_select` で定義される集合演算子は `UNION`、`INTERSECT`、`EXCEPT` であり、`MINUS` を受理する規則がない。並べ替え、括弧、列型にかかわらず6.0のパーサーで未対応と判断した。 [IvorySQL 5.0 ガイド](https://docs.ivorysql.org/en/ivorysql-doc/v5.0/ivorysql.pdf#page=176)、[IvorySQL 6.0 リリースノート](https://docs.ivorysql.org/en/ivorysql-doc/v6.0/release_notes)、[6.0 のOracle SQL文法](https://github.com/IvorySQL/IvorySQL/blob/IvorySQL_6.0/src/backend/oracle_parser/ora_gram.y#L14885-L14896)

### #04・#09 の旧版タグ確認

公開タグ `IvorySQL_4.5` と `IvorySQL_5.0` のソースアーカイブから `src/backend/oracle_parser/` を取り出し、各タグのソースルートで次のコマンドを実行した。検索結果と `ora_gram.y` の `simple_select` 規則を照合した。 [4.5 ソースアーカイブ](https://codeload.github.com/IvorySQL/IvorySQL/tar.gz/refs/tags/IvorySQL_4.5)、[5.0 ソースアーカイブ](https://codeload.github.com/IvorySQL/IvorySQL/tar.gz/refs/tags/IvorySQL_5.0)

```sh
rg -in 'connect[[:space:]_]+by|start[[:space:]_]+with|\b(connect|prior|nocycle|minus)\b|^simple_select:|select_clause (union|intersect|except)' src/backend/oracle_parser
sed -n '/^simple_select:/,/^[[:space:]]*;/p' src/backend/oracle_parser/ora_gram.y
```

- #04は両タグとも、階層問い合わせの `CONNECT BY`・`START WITH` を受理する規則を検索範囲内で確認できなかった。`PRIOR` はカーソル操作、`NOCYCLE` はシーケンスの規則に現れた。
- #09は両タグとも、`simple_select` に `UNION`、`INTERSECT`、`EXCEPT` の規則があり、集合演算子 `MINUS` の規則は検索範囲内で確認できなかった。`minus` の一致箇所はコメントだった。

## #11 raise_application_error — A（未対応）

```sql
BEGIN
    RAISE_APPLICATION_ERROR(-20001, 'x');
END;
/
```

最小の匿名ブロックで、PL/iSQLが変換した `CALL` は `42883: procedure raise_application_error(pg_catalog.int4, unknown) does not exist`。同じ呼び出しを `DBMS_STANDARD.` で修飾すると `3F000: schema "dbms_standard" does not exist`、`SYS.DBMS_STANDARD.` では `0A000`（クロスデータベース参照と解釈）だった。名前付き例外を `RAISE` して例外ハンドラーで捕捉する対照は正常終了した。 [再現SQL](sql/failures/11_raise_application_error.sql)、[実測ログ](results/20261208T093157+0900_191118_failures_11_raise_application_error.log)

Oracle 19cの公式記載上、`DBMS_STANDARD` に定義される同手続きの呼び出し元はストアド・サブプログラムまたはメソッドに限定されている。匿名ブロックから直接呼び出した場合の挙動はOracle実機では未確認。IvorySQLで `PRAGMA EXCEPTION_INIT(user_error, -20001)` を宣言した名前付き手続きから呼び出した結果、無修飾呼び出しは `42883`、パッケージ修飾の呼び出しは `3F000` となった。 [Oracle 19c PL/SQLリファレンス](https://docs.oracle.com/en/database/oracle/oracle-database/19/lnpls/raising-exceptions-explicitly.html)、[名前付き手続きのSQL](sql/failures/11_stored_procedure.sql)、[実測ログ](results/20261208T093157+0900_191118_failures_11_stored_procedure.log)

`SHOW search_path` は `"$user", public`、`current_schemas(true)` は `{sys,pg_catalog,public}`。`ivorysql_ora` 1.1 は `sys` にあり、`pg_proc` の `%raise_application%` は0件だった。以下は `pg_package` と `pg_package_body` の実測結果。 [カタログ照会SQL](sql/failures/11_packages.sql)、[実測ログ](results/20261208T093157+0900_191118_failures_11_packages.log)

| パッケージ | スキーマ | 仕様 | 本体 |
|---|---|---|---|
| `DBMS_STANDARD` | — | なし | なし |
| `DBMS_OUTPUT` | `sys` | あり | あり |
| `DBMS_LOCK` | `sys` | あり | あり |
| `DBMS_SCHEDULER` | `sys` | あり | あり |

IvorySQL 6.0の公式発表はパッケージ機能として「`DBMS_SCHEDULER`」「`DBMS_LOCK`」「`DBMS_OUTPUT`」を掲載する。`DBMS_STANDARD` と `RAISE_APPLICATION_ERROR` の対応記載は、同発表と6.0のリリースノートで確認できなかった。`SYS.DBMS_OUTPUT.PUT_LINE('hello')` は同一環境で正常終了した。Oracle仕様に沿った呼び出しでも手続きの解決に失敗し、カタログにも実体がないため、主因をA（未対応）とした。 [IvorySQL 6.0公式発表](https://ivorysql.org/news/ivorysql-v6-0-released)、[IvorySQL 6.0リリースノート](https://docs.ivorysql.org/en/ivorysql-doc/v6.0/release_notes)

## 前回サマリの修正文案

前回の13件中9件合格・4件不一致という集計に変更はない。理由欄を更新する場合の文案は以下のとおり。 [前回サマリ](SUMMARY.md)

| # | 理由欄の修正文案 |
|---|---|
| 03 | 不一致(B、COMMIT制約あり)。匿名ブロックの自律実行は `XX000`。名前付き手続きでも内部 `COMMIT` は `2D000`。内部 `COMMIT` なしでは自律側の1行が残るが、Oracleの挙動とは異なる。 |
| 04 | 不一致（A）。6.0では両方の句順が構文エラー。対照の再帰CTEでは3階層を取得した。 |
| 09 | 不一致（A）。6.0は `MINUS` を構文として受理しない。同じ入力の対照 `EXCEPT` は成功した。 |
| 11 | 不一致（A）。Oracle仕様に沿う名前付き手続きからでも `RAISE_APPLICATION_ERROR` を解決できず、`DBMS_STANDARD` はカタログに存在しない。 |
