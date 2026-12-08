# IvorySQL 6.0 検証プロジェクト 指示書

## 目的

IvorySQL 6.0（PostgreSQL 19ベース）の以下2点を、Docker環境で実測検証する。

1. **Oracle互換性**：本物のOracle製品は入手できないため、Oracle公式ドキュメントに記載された仕様を「期待結果」とし、IvorySQLのOracle互換モードでの実挙動が一致するかを確認する。
2. **性能**：重いJOINと大量UPDATEを実行し、上流のPostgreSQL 19（素の状態）をベースラインとして比較する。

## 環境

- IvorySQL公式Dockerイメージ `ivorysql/ivorysql:6.0-ubi8` を使用する。
- `initdb -m oracle` で初期化されたクラスタにはリスナーが2つある想定：
  - ポート5432 = PostgreSQL互換モード
  - ポート1521 = Oracle互換モード
- **ただし想定を鵜呑みにしないこと。** フェーズ0で両ポートに接続し、`SHOW ivorysql.compatible_mode` の結果を実測してSTATE.mdに記録すること。Oracle互換テストは、Oracle互換モードであることが確認できたポートに対してのみ実施する。
- ベースライン用に `postgres:19` のコンテナも併せて立てる。
- 環境変数・パスワードは検証用のダミーでよい。本番データは扱わない。

## ディレクトリ構成（この形で作ること）

```
ivorysql-check/
  INSTRUCTIONS.md      （本書）
  STATE.md             （状態管理ファイル）
  PROMPT.md            （Codexへのプロンプト）
  docker-compose.yml
  sql/
    compat/            （互換テストSQL。番号_prefixで実行順を明示）
    data/              （スキーマ作成・データ生成）
    perf/              （性能測定クエリ）
  run_all.sh           （全テストを実行し results/ に出力を保存するスクリプト）
  results/             （実行結果の出力先。タイムスタンプ付き）
```

## 厳守事項

- **期待結果を書き換えて合格にしないこと。** 互換テストの結果が期待と異なったら、それは「発見事項」である。テストや期待値を修正して一致したことにせず、不一致のまま実出力を記録する。
- **測定値は実測をそのまま記録する。** 推測や概算で埋めない。実行できなかった項目は「未実施」と理由を記録する。
- **前提が崩れたら止まる。** コンテナが起動しない、モードが想定と違う、想定外のエラーで進めない等の場合、そのフェーズで作業を止め、STATE.mdにブロッカーとして記録して報告する。仕様を勝手に変えて進めない。
- 各フェーズ終了ごとにSTATE.mdを更新する。

## フェーズ0：環境構築とモード確認

1. `docker-compose.yml` を作成し、IvorySQLとPostgreSQL 19を起動する。
2. 両コンテナの起動を確認する。
3. IvorySQLの両ポート（5432 / 1521）に接続し、それぞれ `SHOW ivorysql.compatible_mode` と `SELECT version()` を実行し、結果をSTATE.mdに記録する。
4. 以後のフェーズで使う「Oracle互換モードのポート」を確定し、STATE.mdに明記する。

## フェーズ1：Oracle互換テスト

各テストは `sql/compat/` に番号付きSQLファイルとして作成し、Oracle互換モードのポートに対して `psql` で実行する。期待結果はOracle公式ドキュメントの仕様に基づく。実行出力（標準出力＋標準エラー）を `results/` に保存し、合否と実出力をSTATE.mdに記録する。

| # | テスト | 期待結果（Oracle仕様） |
|---|---|---|
| 01 | 空文字列とNULL：`SELECT CASE WHEN '' IS NULL THEN 'IS_NULL' ELSE 'NOT_NULL' END FROM DUAL;` および `SELECT LENGTH('') FROM DUAL;` | `IS_NULL` が返る。`LENGTH('')` はNULL。※PostgreSQLでは `''` はNULLではない。これが一致すれば「構文だけの互換」ではない証拠になる最重要テスト |
| 02 | ROWNUMの評価順序：値 (30,10,50,20,40) を投入した表に `SELECT val FROM t WHERE ROWNUM <= 3 ORDER BY val DESC;` | ROWNUMはORDER BYより前に付く。最初にフェッチされた3行（通常は投入順の 30,10,50）を降順ソートした `50,30,10` が返る。真の上位3件 `50,40,30` が返ったらOracle意味論ではない |
| 03 | 自律トランザクション：`BEGIN;` で外側トランザクションを開始し通常INSERT → `PRAGMA AUTONOMOUS_TRANSACTION` 付きPL/SQLブロックで別行をINSERTしてCOMMIT → 外側を `ROLLBACK;` → 表を確認 | 自律トランザクションで入れた行だけが残る。※psqlはデフォルトでオートコミットのため、必ず明示的に `BEGIN;` / `ROLLBACK;` で囲むこと |
| 04 | CONNECT BY階層問い合わせ：3階層の上司-部下ツリーを作り `START WITH mgr_id IS NULL CONNECT BY PRIOR emp_id = mgr_id` で `LEVEL` を取得 | LEVELが1,2,3と正しく付く |
| 05 | DUAL表とSYSDATE：`SELECT SYSDATE FROM DUAL;` と `SELECT SYSDATE + 1 FROM DUAL;` | エラーなく返る。DATE型に時刻が含まれ、+1で翌日になる |
| 06 | シーケンス：`CREATE SEQUENCE` 後、`SELECT seq.NEXTVAL FROM DUAL;` を2回と `CURRVAL` | NEXTVALが1,2と進み、CURRVALが2を返す |
| 07 | DECODE / NVL / NVL2：`SELECT DECODE(1,1,'one','other'), NVL(NULL,'fallback'), NVL2('x','notnull','null') FROM DUAL;` | `one`、`fallback`、`notnull` が返る |
| 08 | (+) 外部結合：旧Oracle構文 `WHERE a.id = b.a_id(+)` | エラーなく、外部結合として正しい結果が返る |
| 09 | MINUS：2つのSELECTを `MINUS` で接続 | EXCEPT相当の差集合が返る |
| 10 | LISTAGG：`SELECT LISTAGG(name, ',') WITHIN GROUP (ORDER BY name) FROM ...;` | 順序付きで連結された文字列が返る |
| 11 | PL/SQL例外：ユーザー定義例外と `RAISE_APPLICATION_ERROR(-20001, ...)` を含むブロック | エラーコード -20001 が呼び出し側に伝播する |
| 12 | DBMS_OUTPUT：`DBMS_OUTPUT.PUT_LINE('hello')` を含むブロック | エラーなく実行できること（出力の表示はクライアント依存のため、表示の有無は合否に含めない） |
| 13 | Oracle型：`VARCHAR2`、`NUMBER(10,2)`、`DATE` の列を持つ表の作成と投入・取得 | エラーなく往復できる |

余裕があれば追加してよいテスト：`TO_CHAR` / `TO_DATE` の書式モデル、`TRUNC(SYSDATE)`、`CONNECT BY` の `SYS_CONNECT_BY_PATH`。

## フェーズ2：テストデータ生成

性能測定用のスキーマを `sql/data/` に作る。

- `departments`：100行
- `employees`：1,000,000行（dept_id、hire_date、name等を持つ）
- `salaries`：3,000,000行（emp_id、amount、from_date。1従業員に複数行）

生成方法：再現性を優先し、決定的な方法を使う。IvorySQL側はPostgreSQLモードのポート経由で `generate_series` を使う方法でよい（両ポートは同一クラスタ・同一データを共有する想定。フェーズ0で共有が確認できなければ、その旨を記録し、Oracle側で生成できる方法に切り替える）。ベースラインのPostgreSQL 19にも同一件数・同一分布で生成する。

生成後、両環境で件数を `SELECT COUNT(*)` で確認し、STATE.mdに記録する。

## フェーズ3：性能測定

各クエリは `sql/perf/` に置き、`psql` の `\timing` と `EXPLAIN (ANALYZE, BUFFERS)` の出力を `results/` に保存する。各測定は3回実行し、3回分すべてを記録する（最速だけを拾わない）。

IvorySQL側はOracle互換モードのポートでOracle構文、ベースライン側はPostgreSQL構文で、意味的に等しいクエリを実行する。

1. **重いJOIN**：employees ⋈ salaries ⋈ departments の3表結合＋部署別集計（`GROUP BY` ＋ `SUM` / `AVG` / `COUNT`）。約300万行側を走査する形にする。
2. **大量UPDATE（単純）**：salaries の大半（例：80%）を対象に `amount = amount * 1.1` を実行し、所要時間を測る。
3. **大量UPDATE（相関）**：employees の列を salaries 側の集計結果で更新する、相関サブクエリ付きUPDATE。

測定時の注意：1回目の実行はキャッシュが冷えた状態、2回目以降は温まった状態である点に留意し、その旨を結果に添える。チューニング（インデックス追加、パラメータ変更）をする場合は、変更内容をSTATE.mdに記録し、変更前後の両方を測る。

## フェーズ4：サマリ

STATE.mdの最終サマリ節に以下を書く。

- 互換テストの合否一覧（テスト番号、結果、期待との差異の要約）
- 性能測定の要約（クエリ別にIvorySQLとPostgreSQL 19の中央値、比率）
- 発見事項（不一致、想定外の挙動、未実施項目とその理由）

## 完了の定義

- フェーズ0〜4がすべてSTATE.mdに記録されている（未実施・ブロックは理由付きで可）。
- `results/` に全テスト・全測定の実出力が保存されている。
- STATE.mdの最終サマリが書かれている。
