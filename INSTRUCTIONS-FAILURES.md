# IvorySQL 6.0 失敗4件の原因掘り下げ指示書

## 目的

前回検証で「不一致」となった互換テスト4件について、サマリではなく**原因の切り分け**を行う。
各件について、最終的に以下の3分類のどれかを、根拠つきで確定させること。

- **A: 未対応** — IvorySQL 6.0 の公式ドキュメント／互換リストに載っていない、または載っていても動かない
- **B: 実装バグ** — 内部エラー（cache lookup failed 等）や、ドキュメント記載と矛盾する挙動
- **C: テスト側の問題** — テスト SQL の書き方・前提条件が Oracle の仕様とずれていた

## 共通ルール

- 全テストは Oracle 互換モード（ポート 1521）で実行する。実行前に `SELECT version()` と現在の DB 名・スキーマを記録する。
- **期待結果を書き換えて合格にしない。** 不一致はそのまま記録する。
- 各件とも「最小再現 SQL」を作る。前回のテスト SQL をそのまま再実行するだけでは不十分。
- 切り分けの根拠として、IvorySQL 公式ドキュメント（互換機能リスト、サポートされるパッケージ一覧）を必ず参照し、該当箇所を引用する。
- 実行ログは前回と同じ `results/` ディレクトリに、タイムスタンプつきファイル名で保存する。
- 進捗は STATE.md に新セクション「失敗4件の掘り下げ」を作って更新しながら進める。
- 前提が崩れたら（コンテナが落ちている等）止まって、ブロッカーとして STATE.md に記録する。

## 対象4件

### #03 自律トランザクション

前回結果：匿名ブロックで `cache lookup failed for function 0`。明示ロールバック後の補足実行では0行（期待は自律側の1行）。

掘り下げ手順:
1. PRAGMA の置き場所を変えて3パターン試す:
   - 匿名ブロックの DECLARE 部に `PRAGMA AUTONOMOUS_TRANSACTION;`
   - 独立した FUNCTION / PROCEDURE の宣言部
   - 前回のテストと同一の書き方（再現確認）
2. IvorySQL 6.0 のリリースノート／ドキュメントで自律トランザクションが対応機能として記載されているか確認する（6.0 の互換追加48件に含まれていたはず、という前提を裏取りする）。
3. `cache lookup failed for function 0` が出る条件を特定する。出るなら B（実装バグ）寄りとして、再現最小ケースを確定させる。

### #04 CONNECT BY

前回結果：`START WITH` の `WITH` で構文エラー。LEVEL の 1,2,3 が取得できなかった。

掘り下げ手順:
1. 句の順序を両方試す:
   - `... CONNECT BY PRIOR id = parent_id START WITH parent_id IS NULL`
   - `... START WITH parent_id IS NULL CONNECT BY PRIOR id = parent_id`
2. 自己完結した最小テーブル（3行の親子関係）で試す。前回のテストデータ依存を排除する。
3. `PRIOR` の位置違い（`CONNECT BY id = PRIOR parent_id`）も試す。
4. ドキュメントで CONNECT BY の対応記載と、サポートされる構文の範囲を確認する。
5. どちらか一方の順序だけ通るなら、それ自体を互換の欠落として記録する（Oracle は両順序を受ける）。

### #09 MINUS

前回結果：`MINUS` 直後の `SELECT` で構文エラー。差集合が取得できなかった。

掘り下げ手順:
1. 最小形で試す: `SELECT 1 FROM DUAL MINUS SELECT 1 FROM DUAL;` と、実テーブル同士の MINUS。
2. 前回のテスト SQL の形（ORDER BY の有無、括弧、対象列の型）を1要素ずつ変えて、構文エラーの発生条件を特定する。
3. 同じクエリを `EXCEPT` に置き換えると通るか確認する（パーサが MINUS を受け付けていないのか、特定の形だけ壊れるのかの切り分け）。
4. ドキュメントで MINUS の対応記載を確認する。

### #11 PL/SQL 例外（raise_application_error）

前回結果：`procedure raise_application_error(pg_catalog.int4, unknown) does not exist`。PL/iSQL が `CALL RAISE_APPLICATION_ERROR(...)` に変換した上で実体が見つからなかった。

掘り下げ手順:
1. 実体の所在を調べる:
   ```sql
   SELECT pronamespace::regnamespace AS schema, proname
   FROM pg_proc
   WHERE proname ILIKE '%raise_application%';
   ```
2. スキーマ修飾で呼べるか試す: `DBMS_STANDARD.RAISE_APPLICATION_ERROR(-20001, 'x')` を含むブロック。
3. `pg_namespace` に `sys` 相当のスキーマがあるか、`search_path` に何が入っているか（oracle モードのセッションで）を記録する。
4. DBMS_OUTPUT が通った（#12 合格）ことと対比し、パッケージごとに実体の有無が違うのかを一覧化する。可能なら DBMS_STANDARD 以外の主要パッケージ（DBMS_OUTPUT, DBMS_LOCK, DBMS_SCHEDULER 等）についても実体の有無だけ確認する。
5. ドキュメントのサポートパッケージ一覧に DBMS_STANDARD / raise_application_error が載っているか確認する。

## 成果物

`FAILURES.md` を新規作成し、4件それぞれについて以下を書く:

- 最小再現 SQL と実測エラー（ログファイルへの参照つき）
- 公式ドキュメントの対応記載（引用）
- 結論：A（未対応）／ B（実装バグ）／ C（テスト側）のどれかと、その根拠
- 前回サマリの判定を書き換える必要がある場合は、その修正文案

STATE.md の「失敗4件の掘り下げ」セクションに、各件の結論を1行ずつ記録する。
