# 0026. デプロイロールが作るロールに permissions boundary を課し、Budget 系のリソースと boundary を自己保護の対象に加える

- **ステータス**: 提案中
- **日付**: 2026-11-27
- **決定者**: 人間（プロジェクトオーナー）。2026-11-27 に、discussion #161 について AskUserQuestion で選択肢 (A)「両方まとめて塞ぐ」を明示選択した（オーケストレーター経由で受領）。本文の起草は仕様工程

> 決定の中身（下の決定1・2）は、人間が 2026-11-27 に明示選択したものである。各決定の中で「仕様工程の定め」と書いた細部は人間の決定ではない。受け入れ条件として `docs/specs/infra-terraform.md` が持ち、本 ADR の決定には含めない。決定に含まれない判断（boundary の中身・既存ロールへの適用の段取り・人間が apply する範囲の細部など）は、同仕様の Q-13〜Q-17 に未決として起こした。本 ADR はそれらを決めない。この ADR の文面は **AI（仕様工程）が起草した**。AI は ADR を「承認済み」で起票しないため（ADR 0001 運用ルール5）、ステータスは「提案中」とする。
>
> **本 ADR は ADR 0024 を置き換えない。** ADR 0024（承認済み）の決定1〜4 はそのまま保つ。本 ADR は、ADR 0024「残る限界」と決定5 が別の discussion へ切り出した2つの穴（`budgets:*` による凍結の解除と、ほかの `effort-tracker-*` のロールを経由した権限の拡大・凍結の解除）を塞ぐ決定であり、ADR 0024 決定4（自己保護）の対象を広げ、その「人間が別の資格情報で apply する」扱いを同じ形で延長する。ADR 0024 の本文は書き換えない（ADR 0001 運用ルール3）。ADR 0024 の「残る限界」の記述のうち、本 ADR の決定を構成へ入れた後も残るものと塞がるものの区別は、本 ADR の「影響」と `docs/specs/infra-terraform.md` 12-39・12-41 が持つ。

## コンテキスト

1. **ADR 0024 は2つの穴を別の discussion へ切り出した** — ADR 0024 は、デプロイロールの IAM の権限を Action と Resource の単位で狭め、デプロイロール自身と凍結ポリシーへの書き込みを明示的な Deny で拒んだ（決定1〜4）。そのうえで、(i) デプロイロールが `budgets:*` を持つ限り Budget Action そのものを削除・更新して凍結を外せること（決定5。`docs/specs/infra-terraform.md` 12-39）と、(ii) ほかの `effort-tracker-*` のロールを経由した権限の拡大・持ち出し・凍結の解除（「残る限界」。同 12-41）を塞がず、permissions boundary の要否と並べて別の discussion で扱うとした。その discussion が #161 である
2. **デプロイロールの Deny だけでは `budgets:*` の穴は塞がらない** — デプロイロールの IAM の Allow は `role/effort-tracker-*` に対する `iam:PutRolePolicy` を条件なしで持つ（`infra/terraform/iam_github_oidc.tf` の `DeployIamScoped`）。`iam:PutRolePolicy` は書くポリシーの中身を限らないため、ほかのロール（例えば Lambda の実行ロール）に `budgets:*` を書き、`lambda:*` で差し替えたコードから Budget Action を消せる。デプロイロール自身の `budgets:*` に Deny を掛けても、この経路には掛からない
3. **Budget Action の実行ロールは CI の構成にあり、凍結の付け外しの権限を持つ** — 実行ロール `effort-tracker-budget-action-execution` とそのインラインポリシーは `infra/terraform/budgets.tf` にあり、デプロイロールに対する `iam:AttachRolePolicy`・`iam:DetachRolePolicy` を持つ。permissions boundary はそれを課すすべてのロールに共通の上限である。このロールを CI が作るロールとして boundary の下に置くなら、boundary にこれらの Action を含めざるを得ない。そうすると、boundary の下のほかのロールにも凍結の付け外しを書けることになり、12-41 の経路2（ほかのロールを経由して凍結ポリシーを外す）が残る
4. **確かめたのは構成の記述まで** — 上の2・3 は、構成（`infra/terraform/*.tf`）の記述と、許す Action の組み合わせから導いたものである。permissions boundary の評価のされ方や、`iam:PermissionsBoundary` 条件キーがどの Action に効くかといった AWS の挙動は、開発環境（devcontainer）が外向き通信を制限しているため、AWS の公開文書で確かめていない（`docs/specs/infra-terraform.md` 12-44。12-40 と同じ理由）

## 決定

### 1. デプロイロールが作る `effort-tracker-*` のロールに、permissions boundary を必須にする

- デプロイロールが作るロールには、permissions boundary を課す。boundary は **`iam:*` と `budgets:*` を含めない上限**とする
- デプロイロールは、boundary を課さないロールを作れないようにする（必須にする）。必須にする仕組み（どの Action をどの条件で許すか）は**仕様工程の定め**であり、受け入れ条件として `docs/specs/infra-terraform.md` AC-7-8 ⑧ が持つ。本 ADR へ書き写さない（ADR 0025）
- **boundary が許す範囲（`iam:*` と `budgets:*` を含めないこと以外に何を許すか）は、本決定に含まない**（同仕様 Q-13）
- boundary を課すロールの範囲は、決定1・2 の字面から仕様工程が読み取ったものである（同仕様 AC-7-8 ⑧ (i)）。次の2つは boundary を課す対象に入れない。デプロイロール自身は、自己保護の対象であって CI が作るロールではない。Budget Action の実行ロールは、決定2 のとおり人間が apply する

### 2. Budget・Budget Action・Budget Action の実行ロール・boundary ポリシーを自己保護の対象に加え、人間が別の資格情報で apply する

- ADR 0024 決定4 の自己保護の Deny 文の対象（デプロイロール自身と凍結ポリシー）に、**Budget・Budget Action・Budget Action の実行ロール・boundary ポリシー**を加える
- これらを変えるときは、凍結ポリシーと同じく、**人間が別の資格情報で apply する**（ADR 0024 決定4 の先例の延長）。これは「権限を広げる判断は人間の承認事項である」（`docs/specs/infra-terraform.md` 12-10）と整合する
- Deny 文が拒む Action の列挙（Budgets の Action を含む）は**仕様工程の定め**であり、受け入れ条件として同仕様 AC-7-8 ⑨ が持つ
- 対象とする Budget の範囲（Budget Action を持つ Budget に限るか、通知だけを持つ Budget も含めるか）と、人間が apply するリソースを CI と同じ構成に置き続けるか（state の扱い）は、本決定に含まない（同仕様 Q-15・Q-16）

決定を受け入れ条件に落とした仕様は `docs/specs/infra-terraform.md`（D-15 の 2026-11-27 追記・AC-5-3 の 2026-11-27 追記・AC-7-8 ⑧〜⑩・10-4-o (5) (iv) の改めと (13)〜(16)・10-4-ad・10-4-ae・12-10・12-39・12-41・12-44・12-45・Q-13〜Q-17）である。

## 影響

### 良い影響

- **ほかのロールを経由して IAM と Budgets を操作する経路を、boundary で上から限る。** boundary の下のロールは、インラインポリシーに何を書かれても `iam:` と `budgets:` の Action を実効の権限として持たない（boundary の評価がそのとおりに働くことは未確認＝12-44）。12-41 の経路2（ほかのロールに凍結ポリシーの付け外しを書く）と、ほかのロールに `budgets:*` を書いて Budget Action を消す経路が、この上限に掛かる
- **Budget Action の実行ロールを書き換えて凍結を掛からなくする経路を塞ぐ。** 実行ロールへの書き込み（インラインポリシーの削除・信頼ポリシーの書き換え・ロールの削除など）を Deny 文で拒むため、12-41 の経路3 に掛かる
- **デプロイロール自身が Budget と Budget Action を消す・書き換える経路を塞ぐ。** 12-39 の `budgets:*` の穴のうち、構成が作る Budget と Budget Action への書き込みに掛かる
- **boundary そのものを書き換えて上限を外す経路を塞ぐ。** boundary ポリシーも Deny 文の対象に入る
- **ロールを増やさない。** ADR 0024 決定4・D-15 の「ロールは1つのまま」を保つ

### 悪い影響 / トレードオフ

- **人間が別の資格情報で apply する範囲が広がる。** Budget・Budget Action・実行ロール・boundary ポリシーのいずれかを変えるたびに、その手順が要る。Budgets の閾値（`docs/rules/cost-guardrails.md`）を改めるときも当たりうる（範囲は Q-15）
- **本決定を構成へ入れる最初の apply も、人間が行う。** デプロイロール自身のポリシーと、新しく自己保護の対象に入るリソースを変える apply だからである。既存のロールへ boundary を付ける段取りは未決である（Q-14）
- **boundary を課したロールに権限を足すとき、boundary の側も広げる必要が出うる。** boundary の中身の決め方による（Q-13）。boundary を広げる apply は、boundary ポリシーが自己保護の対象であるため人間が行う
- **AWS の挙動を確かめずに条文化する。** `iam:PermissionsBoundary` 条件キーが効く Action、boundary を付けてロールを作るときに要る Action、Budgets の Action が評価される Resource の形は、公開文書で確かめていない（12-44）。条件キーが効かない Action では条件が満たされず、許可が働かない側に倒れる（`AccessDenied`）と仕様工程は見ているが、これも確かめていない

### 残る限界

- **構成が作らない Budget・Budget Action を使う経路は、本決定では塞がらない。** デプロイロールは引き続き `budgets:*`（`Resource "*"`）を持つため、新しい Budget と Budget Action を作れる。Budget Action の実行ロールを渡せる限り（`iam:PassRole` と `budgets.amazonaws.com`）、その Budget Action を通じて実行ロールの権限（デプロイロールへのポリシーの付け外し）を使える経路が残る（`docs/specs/infra-terraform.md` 12-41 の経路5・経路6。構成の記述から導いたものであり、AWS の挙動では確かめていない）。塞ぐかどうかは Q-17 で人間が決める
- **boundary が許す範囲の内側での権限の拡大・持ち出しは残る。** 12-41 の経路1・経路4 は、boundary の上限の内側で残る。どこまで残るかは boundary の中身（Q-13）による
- **CloudFront の従量遮断回路（SNS・遮断 Lambda）を無効にする経路は、本決定の対象の外である。** デプロイロールは `lambda:*` と SNS の購読の操作を持つ。凍結（Budget Actions）の側を塞ぐ本決定は、遮断回路の側に掛からない（12-41）
- **構成どおりに適用されていること・boundary と Deny 文が実際に効くことは検査しない**（`docs/specs/infra-terraform.md` 12-1 と同型）。`terraform test` は、構成に書かれていない新しいロールが boundary を欠くことも検出しない（12-45）

## 検討した代替案

却下理由は、2026-11-27 に人間が選んだときの根拠である。表の字面は仕様工程が起草した。

| 案 | 却下理由 |
|---|---|
| (B) 塞がず、限界として受け入れる | 12-39・12-41 のとおり、凍結（コストガードレール）が無効になりうる状態が残る。デモ URL を公開する前提で、ガードレールは機能要件と同格に置いている（`CLAUDE.md`） |
| (C) デプロイロールの `budgets:*` にだけ Deny を掛ける | ほかのロールに `iam:PutRolePolicy` で `budgets:*` を書き、その下の Lambda から Budget Action を消す経路が残る（コンテキスト2）。IAM の側の経路（12-41 の経路2・経路3）にも掛からない |
| (D) permissions boundary だけを課す | Budget Action の実行ロールを CI の管理下（boundary の下）に残すと、boundary に凍結の付け外しの Action を含めざるを得ず、12-41 の経路2 が残る（コンテキスト3）。デプロイロール自身が Budget と Budget Action を書き換える経路（12-39）にも掛からない |

## 関連

- ADR 0001: ADR は書き換えず、追記もしない／運用ルール5（AI は「承認済み」で起票しない）
- ADR 0013: AWS ネイティブのホスティングとコストガードレール（Budget Actions による凍結）
- ADR 0024（承認済み）: デプロイロールの IAM の権限を狭め、自身と凍結ポリシーへの書き込みを拒む。本 ADR はその決定4 を延長し、決定5 と「残る限界」が切り出した穴を扱う。置き換えない
- ADR 0025: Issue と docs のレファレンス型運用（決定の正は本 ADR と仕様にあり、#161 に書き写さない）
- `docs/specs/infra-terraform.md`: D-15 の 2026-11-27 追記・AC-5-3・AC-7-8 ⑧〜⑩・10-4-o・10-4-ad・10-4-ae・12-10・12-39・12-41・12-44・12-45・Q-13〜Q-17
