# 0026. デプロイロールが作るロールに permissions boundary を課し、Budget 系のリソースと boundary を自己保護の対象に加える

- **ステータス**: 提案中
- **日付**: 2026-11-27
- **決定者**: 人間（プロジェクトオーナー）。2026-11-27 に、discussion #161 について AskUserQuestion で選択肢 (A)「両方まとめて塞ぐ」を明示選択した（決定1・2）。同日、決定1・2 を受け入れ条件へ落とす起草で生じた5つの論点（`docs/specs/infra-terraform.md` の旧 Q-13〜旧 Q-17）も、AskUserQuestion で明示選択した（決定3）。いずれも main セッション経由で受領。本文の起草は仕様工程

> 決定の中身（下の決定1〜3）は、人間が 2026-11-27 に明示選択したものである。各決定の中で「仕様工程の定め」と書いた細部は人間の決定ではない。受け入れ条件として `docs/specs/infra-terraform.md` が持ち、本 ADR の決定には含めない。決定3 の後にも残る判断（boundary の文の `Resource` の形・`iam:PassRole` の渡し先から `budgets.amazonaws.com` を外すか・`iam:PolicyARN` の条件を入れる前に確かめるか）は、同仕様の Q-18〜Q-20 に未決として起こした。本 ADR はそれらを決めない。この ADR の文面は **AI（仕様工程）が起草した**。AI は ADR を「承認済み」で起票しないため（ADR 0001 運用ルール5）、ステータスは「提案中」とする。
>
> **本 ADR は ADR 0024 を置き換えない。** ADR 0024（承認済み）の決定1〜4 はそのまま保つ。本 ADR は、ADR 0024「残る限界」と決定5 が別の discussion へ切り出した2つの穴（`budgets:*` による凍結の解除と、ほかの `effort-tracker-*` のロールを経由した権限の拡大・凍結の解除）を塞ぐ決定であり、ADR 0024 決定4（自己保護）の対象を広げ、その「人間が別の資格情報で apply する」扱いを同じ形で延長する。ADR 0024 の本文は書き換えない（ADR 0001 運用ルール3）。**ADR 0024 を置き換えず延長として扱うことは、起草側（仕様工程）の判断であり、人間の決定ではない。** 本 ADR の決定2 は、2026-11-11 に人間が決めたこと（自己保護の Deny 文の対象をデプロイロール自身と凍結ポリシーの2つから変えず、Budget Action の実行ロールを加えない。`docs/specs/infra-terraform.md` D-15 の 2026-11-11 追記）の一部を覆す。置き換えでなく延長とするこの扱いでよいかは、本 ADR の承認時に人間が確かめる。ADR 0024 の「残る限界」の記述のうち、本 ADR の決定を構成へ入れた後も残るものと塞がるものの区別は、本 ADR の「影響」と `docs/specs/infra-terraform.md` 12-39・12-41 が持つ。

## コンテキスト

1. **ADR 0024 は2つの穴を別の discussion へ切り出した** — ADR 0024 は、デプロイロールの IAM の権限を Action と Resource の単位で狭め、デプロイロール自身と凍結ポリシーへの書き込みを明示的な Deny で拒んだ（決定1〜4）。そのうえで、(i) デプロイロールが `budgets:*` を持つ限り Budget Action そのものを削除・更新して凍結を外せること（決定5。`docs/specs/infra-terraform.md` 12-39）と、(ii) ほかの `effort-tracker-*` のロールを経由した権限の拡大・持ち出し・凍結の解除（「残る限界」。同 12-41）を塞がず、permissions boundary の要否と並べて別の discussion で扱うとした。その discussion が #161 である
2. **デプロイロールの Deny だけでは `budgets:*` の穴は塞がらない** — デプロイロールの IAM の Allow は `role/effort-tracker-*` に対する `iam:PutRolePolicy` を条件なしで持つ（`infra/terraform/iam_github_oidc.tf` の `DeployIamScoped`）。`iam:PutRolePolicy` は書くポリシーの中身を限らないため、ほかのロール（例えば Lambda の実行ロール）に `budgets:*` を書き、`lambda:*` で差し替えたコードから Budget Action を消せる。デプロイロール自身の `budgets:*` に Deny を掛けても、この経路には掛からない
3. **Budget Action の実行ロールは CI の構成にあり、凍結の付け外しの権限を持つ** — 実行ロール `effort-tracker-budget-action-execution` とそのインラインポリシーは `infra/terraform/budgets.tf` にあり、デプロイロールに対する `iam:AttachRolePolicy`・`iam:DetachRolePolicy` を持つ。permissions boundary はそれを課すすべてのロールに共通の上限である。このロールを CI が作るロールとして boundary の下に置くなら、boundary にこれらの Action を含めざるを得ない。そうすると、boundary の下のほかのロールにも凍結の付け外しを書けることになり、12-41 の経路2（ほかのロールを経由して凍結ポリシーを外す）が残る
4. **構成が作らない Budget Action を通じて、実行ロールの権限を使える** — 決定1・2 の後も、デプロイロールは `budgets:*`（`Resource "*"`）で新しい Budget と Budget Action を作れ、`iam:PassRole`（渡し先 `budgets.amazonaws.com`）で実行ロールを渡せる。実行ロールのポリシーは付け外しの対象のポリシーを限っていないため、凍結ポリシーを外す経路と、広い権限のポリシーをデプロイロールへ付ける経路が残る（同 12-41 の経路5・経路6）
5. **確かめたのは構成の記述まで** — 上の2〜4 は、構成（`infra/terraform/*.tf`）の記述と、許す Action の組み合わせから導いたものである。permissions boundary の評価のされ方や、`iam:PermissionsBoundary`・`iam:PolicyARN` 条件キーがどの Action に効くかといった AWS の挙動は、開発環境（devcontainer）が外向き通信を制限しているため、AWS の公開文書で確かめていない（`docs/specs/infra-terraform.md` 12-44。12-40 と同じ理由）

## 決定

### 1. デプロイロールが作る `effort-tracker-*` のロールに、permissions boundary を必須にする

- デプロイロールが作るロールには、permissions boundary を課す。boundary は **`iam:*` と `budgets:*` を含めない上限**とする
- デプロイロールは、boundary を課さないロールを作れないようにする（必須にする）。必須にする仕組み（どの Action をどの条件で許すか）は**仕様工程の定め**であり、受け入れ条件として `docs/specs/infra-terraform.md` AC-7-8 ⑧ が持つ。本 ADR へ書き写さない（ADR 0025）
- boundary が許す範囲は決定3 の①で決めた
- boundary を課すロールの範囲は、決定1・2 の字面から仕様工程が読み取ったものである（同仕様 AC-7-8 ⑧ (i)）。次の2つは boundary を課す対象に入れない。デプロイロール自身は、自己保護の対象であって CI が作るロールではない。Budget Action の実行ロールは、決定2 のとおり人間が apply する

### 2. Budget・Budget Action・Budget Action の実行ロール・boundary ポリシーを自己保護の対象に加え、人間が別の資格情報で apply する

- ADR 0024 決定4 の自己保護の Deny 文の対象（デプロイロール自身と凍結ポリシー）に、**Budget・Budget Action・Budget Action の実行ロール・boundary ポリシー**を加える
- これらを変えるときは、凍結ポリシーと同じく、**人間が別の資格情報で apply する**（ADR 0024 決定4 の先例の延長）。これは「権限を広げる判断は人間の承認事項である」（`docs/specs/infra-terraform.md` 12-10）と整合する
- Deny 文が拒む Action の列挙（Budgets の Action を含む）は**仕様工程の定め**であり、受け入れ条件として同仕様 AC-7-8 ⑨ が持つ
- 対象とする Budget の範囲と、これらのリソースの置き場所は、決定3 の③④で決めた

### 3. 決定1・2 の細部（旧 Q-13〜旧 Q-17）

決定1・2 を受け入れ条件へ落とす起草で、決定の字面からは一意に読み取れない5つの論点が生じた。人間が 2026-11-27 に、次のとおり明示選択した。各項の「理由」は、選択肢を示した際に仕様工程が添えた帰結であり、人間が選択時に述べた理由ではない。

1. **boundary は、boundary を課すロールのポリシーが許す Action の和に限って、ワイルドカードなしで列挙する**（旧 Q-13 = (a)）
   - 理由: 上限がいちばん狭くなり、ほかのロールを経由して持ち出せる権限（12-41 の経路1・経路4）も、その和に限られる
   - 引き受けるもの: ロールに権限を足すたびに boundary の更新が要り、それは人間の apply になる
   - 和として数えた Action の列挙は仕様工程が構成の記述から数えたものであり、同仕様 AC-7-8 ⑧ (ii) が持つ
2. **デプロイロールに `iam:PutRolePermissionsBoundary` を許さない。boundary の最初の付与も、以後の付け替えも、人間の apply で行う**（旧 Q-14 = (a)）
   - 理由: ADR 0024 決定1 の IAM の Action の列挙を広げず、CI が boundary を付け替える経路を作らない
   - 引き受けるもの: provider がロールの作成時に `iam:PutRolePermissionsBoundary` を別に呼ぶなら（未確認）、CI は新しいロールを作れず `AccessDenied` で落ちる
3. **Budget Action を持つ Budget（予測）と、通知だけを持つ Budget（実績）の2つとも、自己保護の対象にする**（旧 Q-15 = (b)）
   - 理由: 実績の閾値の通知と、それを受ける CloudFront の従量遮断回路の起動も、CI から外せなくする
     - 注記（起草側。選択肢を示した後のレビューで足した。上の理由の字句は選択時のまま残す）: CI から外せなくなるのは、**Budget の側の通知の設定の書き換えに限る**。通知を受ける SNS のトピック・購読と遮断 Lambda の側は、デプロイロールが `sns:Unsubscribe`・`sns:SetTopicAttributes`・`sns:DeleteTopic` と `lambda:*` を持つため、引き続き CI から止めうる（`docs/specs/infra-terraform.md` 12-39・12-41 末尾。「残る限界」の3つ目）
   - 引き受けるもの: どちらの Budget の閾値・通知を改めるときも、人間の apply になる
4. **人間が apply するリソースを、CI と同じ構成（`infra/terraform`）・同じ state に置いたまま、Deny 文で守る**（旧 Q-16 = (a)）
   - 理由: 凍結ポリシーと同じ形であり、state の移し替えも、構成の間の参照の組み立て直しも要らない
   - 引き受けるもの: これらに差分がある apply は CI からは落ち、人間が別の資格情報で構成全体を apply する。差分は依存先の変化からも生じうる
5. **デプロイロールで、Budget Action の実行ロールの ARN に対する `iam:PassRole` を Deny し、加えて、実行ロールのポリシーに、付け外しの対象を凍結ポリシーに限る `iam:PolicyARN` の条件を足す**（旧 Q-17 = (c)）
   - 理由: 決定2 により Budget Action は人間が apply するため、CI が実行ロールを渡す必要は無い。2つの手当てを重ねることで、片方の前提が成り立たなかったときにも、広い権限のポリシーを付ける経路（経路6）にはもう片方が掛かる
   - 引き受けるもの: 条件キーが効くことは確かめていない（12-44）。条件の変更も、実行ロールを変える apply として人間が行う
   - Deny を置く文の形と、条件の演算子・条件を付ける文の分け方は仕様工程の定めであり、同仕様 AC-7-8 ⑨ (iii) と AC-5-3 が持つ

決定1〜3 を受け入れ条件に落とした仕様は `docs/specs/infra-terraform.md`（D-15 の 2026-11-27 追記①〜⑦・AC-5-3 の 2026-11-27 追記・AC-7-8 ⑧〜⑩・10-4-o (5) (iv) の改めと (13)〜(17)・10-4-u の 2026-11-27 追記・10-4-ad・10-4-ae・12-10・12-39・12-41・12-44・12-45・Q-18〜Q-20）である。

## 影響

### 良い影響

- **ほかのロールを経由して IAM と Budgets を操作する経路を、boundary で上から限る。** boundary の下のロールは、インラインポリシーに何を書かれても、boundary が列挙した Action のほかを実効の権限として持たない。`iam:` と `budgets:` の Action はその列挙に入らない（boundary の評価がそのとおりに働くことは未確認＝12-44）。12-41 の経路2（ほかのロールに凍結ポリシーの付け外しを書く）と、ほかのロールに `budgets:*` を書いて Budget Action を消す経路が、この上限に掛かる。経路1・経路4 で持ち出せる Action も、boundary の列挙に限られる
- **Budget Action の実行ロールを書き換えて凍結を掛からなくする経路を塞ぐ。** 実行ロールへの書き込み（インラインポリシーの削除・信頼ポリシーの書き換え・ロールの削除など）を Deny 文で拒むため、12-41 の経路3 に掛かる
- **デプロイロール自身が Budget と Budget Action を消す・書き換える経路を塞ぐ。** 12-39 の `budgets:*` の穴のうち、構成が作る2つの Budget と Budget Action への書き込みに掛かる
- **構成が作らない Budget Action を通じて実行ロールの権限を使う経路に、2つの手当てを掛ける。** 実行ロールを渡せないことで、12-41 の経路5・経路6 に掛かる。付け外しの対象を凍結ポリシーに限ることで、経路6 にもう1つ掛かる（いずれも前提は未確認＝12-44）
- **boundary そのものを書き換えて上限を外す経路を塞ぐ。** boundary ポリシーも Deny 文の対象に入り、boundary の付け替えも CI に許さない
- **ロールを増やさない。** ADR 0024 決定4・D-15 の「ロールは1つのまま」を保つ

### 悪い影響 / トレードオフ

- **人間が別の資格情報で apply する範囲が広がる。** 2つの Budget・Budget Action・実行ロール・boundary ポリシーのいずれかを変えるたび、また boundary の下のロールに権限を足すたび（boundary の列挙も改めるため）に、その手順が要る。Budgets の閾値（`docs/rules/cost-guardrails.md`）を改めるときも当たる
- **本決定を構成へ入れる最初の apply も、人間が行う。** デプロイロール自身のポリシーと、新しく自己保護の対象に入るリソースを変え、既存のロールへ boundary を付ける apply だからである。boundary を付けるまで、CI は既存のロールのインラインポリシーを書き換えられない
- **AWS の挙動を確かめずに条文化する。** `iam:PermissionsBoundary`・`iam:PolicyARN` 条件キーが効く Action、boundary を付けてロールを作るときに要る Action、Budgets の Action が評価される Resource の形、Budget Action に実行ロールを指定するときに `iam:PassRole` が評価されるかは、公開文書で確かめていない（12-44）。条件キーが効かない Action では条件が満たされず、許可が働かない側に倒れる（`AccessDenied`）と仕様工程は見ているが、これも確かめていない
- **実行ロールの `iam:PolicyARN` の条件は、想定と違えば凍結そのものを止めうる。** 許可が働かない側に倒れることは、実行ロールでは凍結の付け外しが拒まれることを意味する。その破れは CI の `AccessDenied` ではなく、閾値に達したときに凍結が掛からない形で現れ、発火を検査しない（12-3）ためどの検査にも現れない（12-44 ⑥。入れる前に確かめるかは同仕様 Q-20）

### 残る限界

- **構成が作らない Budget・Budget Action を使う経路は、未確認の前提に依って残りうる。** デプロイロールは引き続き `budgets:*`（`Resource "*"`）を持ち、新しい Budget と Budget Action を作れる。凍結ポリシーを外す経路（12-41 の経路5）に掛かるのは `iam:PassRole` の Deny だけであり、Budget Action に実行ロールを指定するときに `iam:PassRole` が評価されないなら残る。広い権限のポリシーを付ける経路（経路6）は、2つの手当ての前提がともに成り立たないときに限って残る（構成の記述から導いたものであり、AWS の挙動では確かめていない）
- **boundary が許す範囲の内側での権限の拡大・持ち出しは残る。** 12-41 の経路1・経路4 は、boundary の列挙の内側で残る。列挙した Action をどのリソースに対して持たせうるかは、boundary の文の `Resource` の形による（Q-18）
- **CloudFront の従量遮断回路（SNS・遮断 Lambda）を無効にする経路は、本決定の対象の外である。** デプロイロールは `lambda:*` と SNS の購読の操作を持つ。凍結（Budget Actions）の側を塞ぐ本決定は、遮断回路の側に掛からない（12-41）
- **構成どおりに適用されていること・boundary と Deny 文と条件が実際に効くことは検査しない**（`docs/specs/infra-terraform.md` 12-1 と同型）。`terraform test` は、構成に書かれていない新しいロールが boundary を欠くことも、名指していないインラインポリシーが boundary の外の Action を持つことも検出しない（12-45）

## 検討した代替案

却下理由は、2026-11-27 に人間が選んだときの根拠である。表の字面は仕様工程が起草した。決定3 の各項で退けた選択肢は、その帰結とともに `docs/specs/infra-terraform.md` D-15 の 2026-11-27 追記③〜⑦が持つ（同じ記述を2か所に置かない）。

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
- `docs/specs/infra-terraform.md`: D-15 の 2026-11-27 追記①〜⑦・AC-5-3・AC-7-8 ⑧〜⑩・10-4-o・10-4-u・10-4-ad・10-4-ae・12-10・12-39・12-41・12-44・12-45・Q-18〜Q-20
