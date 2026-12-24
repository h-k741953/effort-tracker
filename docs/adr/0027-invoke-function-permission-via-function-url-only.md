# 0027. Function URL の呼び出しに lambda:InvokeFunction を、Function URL 経由に限って足す

- **ステータス**: 承認済み
- **日付**: 2026-12-17
- **決定者**: 人間（プロジェクトオーナー）。2026-12-17 に、Issue #214 について、仕様工程が挙げた7つの論点（Q1〜Q7）を AskUserQuestion で明示選択した（オーケストレーター経由で受領）。本文の起草は仕様工程。**2026-12-17、人間は本 ADR を承認した**（AskUserQuestion の明示選択。オーケストレーター経由で受領）

> 決定の中身（下の決定1〜4）は、人間が明示選択したものである。受け入れ条件としての字面（条件キーの書き方・検査の形・限界の記述）は `docs/specs/infra-terraform.md` が持ち（D-30 と、そこから指す各行）、本 ADR へ書き写さない（ADR 0025）。この ADR の文面は **AI（仕様工程）が起草した**。AI は ADR を「承認済み」で起票しないため（ADR 0001 運用ルール5）、ステータスは「提案中」とする。
>
> **2026-12-17 追記**: 人間が本 ADR を承認した（AskUserQuestion の明示選択。オーケストレーター経由で受領）。仕様工程が、ステータスを「提案中」から「承認済み」に改めた。遷移は ADR 0001「ステータスの遷移」（提案中 → 承認済み）に従い、承認したのは人間である。**承認済みとなった以後、本 ADR は書き換えず、追記もしない**（ADR 0001 運用ルール3）。決定が覆るときは新しい ADR を起こす。
>
> **本 ADR は ADR 0003 と ADR 0014 を置き換えず、延長する。** 両 ADR は「承認済み」のまま残し、本文とステータスを変えない（ADR 0001 運用ルール3）。ADR 0003 の決定（Function URL を `AWS_IAM` で保護する）と ADR 0014 の決定（BFF は自身の実行ロールで SigV4 署名し、Function URL を呼ぶ）はどちらも保つ。本 ADR が足すのは、その呼び出しを AWS の側で通すために要る許可である。**ADR 0003 の「未決事項」節にある先例**（決定が覆っていない ADR を廃止扱いにすると「見直した」と誤読される、として廃止扱いにしなかった判断）の趣旨に沿い、本件でも両 ADR を廃止・置換の扱いにしない。

## コンテキスト

1. **AWS の側で、Function URL の呼び出しに要る許可が変わった** — 2025年10月以降に作られた、認証方式が `AWS_IAM` の Lambda Function URL は、呼び出す主体に `lambda:InvokeFunctionUrl` と `lambda:InvokeFunction` の**両方**の許可を要する。この構成の Function URL（BFF・SSR Lambda とドメイン API Lambda）は、どちらも `AWS_IAM` である（ADR 0003・`docs/specs/infra-terraform.md` AC-4-3）
2. **本番で 403 を受けた** — 本番デプロイ（`docs/specs/production-deploy.md`）の途中で、Function URL の呼び出しが 403 で拒まれた。これが発端である。403 の原因が1. であり、本 ADR の決定で解けることは、本番デプロイを再開して apply するまで確かめられない（`docs/specs/infra-terraform.md` 12-50）
3. **既存の決定と条文は `lambda:InvokeFunctionUrl` だけを書いていた** — ADR 0003 の多層防御の表と ADR 0014 の決定は、呼び出しの権限を「`lambda:InvokeFunctionUrl` を当該関数のみに限る」と書いている。`docs/specs/infra-terraform.md` AC-7-1 と `docs/specs/bff-wiring.md` P-3 も同じだった。CloudFront から BFF・SSR Lambda の Function URL への到達を許すリソースベースの許可も、`lambda:InvokeFunctionUrl` の1つだけだった
4. **`lambda:InvokeFunction` は、そのままでは Invoke API で直接呼ぶ権限でもある** — 条件を付けずに足すと、Function URL を通らずに関数を呼ぶ経路を許すことになる。ADR 0014 は「BFF から `InvokeFunction`（Function URL を使わない）で直接呼ぶ」案を、ADR 0003 の判断を覆すとして却下している
5. **確かめたのは構成と条文の記述まで** — 条件キー（`lambda:InvokedViaFunctionUrl`）が想定どおりに評価されること、2つの許可が揃って実際に呼び出しが通ることは、開発環境（devcontainer）からは確かめられない（`docs/specs/infra-terraform.md` 12-50）

## 決定

### 1. 新しい ADR を起こし、ADR 0003・0014 を延長する

- ADR 0003・0014 を「承認済み」のまま残し、置き換えにしない。本文は1文字も変えない
- 呼び出しの経路は Function URL のまま変えない。ADR 0014 が Invoke API で直接呼ぶ案を却下した判断は変わらない

### 2. BFF・SSR Lambda の実行ロールに、Function URL 経由に限った `lambda:InvokeFunction` を足す

- 許すのは、`lambda:InvokeFunctionUrl` と、`lambda:InvokedViaFunctionUrl` を条件にした `lambda:InvokeFunction` の2つとし、どちらもドメイン API の当該関数だけを対象にする
- 条件を持たない `lambda:InvokeFunction` は許さない。`Resource = "*"` を書かない
- `lambda:InvokeFunctionUrl` の文はいまの形のまま残し、`lambda:InvokeFunction` は別の文に置く。条件の演算子と値まで仕様で決める
- 受け入れ条件は `docs/specs/infra-terraform.md` AC-7-1 が持ち、`docs/specs/bff-wiring.md` P-3 はそれを参照する

### 3. CloudFront から BFF・SSR Lambda への許可を2つにする

- BFF・SSR Lambda へのリソースベースの許可を、`lambda:InvokeFunctionUrl` と、Function URL 経由に限った `lambda:InvokeFunction` の2つにする。主体は CloudFront とし、呼び出し元はこの構成のディストリビューションに限る
- 受け入れ条件は `docs/specs/infra-terraform.md` AC-4-12 が持つ

### 4. 検査と限界

- 実行ロールのポリシーの形は既存の検査（10-4-f）を残したうえで、新しい検査（10-4-ah）で、条件の有無と許す Action の集合まで確かめる。リソースベースの許可は新しい検査（10-4-ai）で確かめる
- AWS 上での評価は `terraform test` では確かめず、本番デプロイの再開時に apply して確かめる。確かめたら、限界の記述を現況へ改める（12-50）

決定1〜4 を受け入れ条件へ落とした仕様は `docs/specs/infra-terraform.md`（D-30・AC-4-12・AC-7-1・AC-7-8 ⑧ (ii)・10-4-ah・10-4-ai・12-50）と `docs/specs/bff-wiring.md`（P-3）である。

## 影響

### 良い影響

- **Function URL の呼び出しが、AWS の変更の後も通る形になる**（AWS 上で通ることは未確認＝12-50）
- **足す許可を Function URL 経由に限るため、Invoke API で直接呼ぶ経路を開かない。** ADR 0003 の「到達可能性」の層（Function URL の `AWS_IAM`）と、ADR 0014 の呼び出し経路はそのまま保たれる
- **permissions boundary を変えない。** boundary が許す Action の集合には、Scheduler 用ロールのために `lambda:InvokeFunction` が既に入っている（`docs/specs/infra-terraform.md` AC-7-8 ⑧ (ii)）。足すのは出所の記述だけであり、boundary ポリシーを変える apply（ADR 0026 決定2。人間が別の資格情報で行う）はこの変更からは生じない

### 悪い影響 / トレードオフ

- **呼び出しの許可が2つに分かれ、片方だけが残る形を作りうる。** 片方を消しても、`terraform test` は新しい検査（10-4-ah・10-4-ai）で落ちる。ただし、AWS 上で2つが揃って働くかは検査に現れない
- **条件キーの評価を確かめずに条文化する。** 条件が想定と違って満たされない形では、呼び出しは引き続き 403 で拒まれる。その破れは本番で apply するまで現れない
- **ADR 0003・0014 の字面は `lambda:InvokeFunctionUrl` だけのまま残る。** 現況の許可は本 ADR と `docs/specs/infra-terraform.md` AC-7-1 が持つ。両 ADR を読むときは本 ADR を併せて読む必要がある

### 残る限界

- **条件キーが想定どおりに評価されること、2つの許可が揃って実際に呼び出しが通ることは、`terraform test` では確かめない**（`docs/specs/infra-terraform.md` 12-50）
- **構成に名指しされない許可が足されたことは、検査に現れない**（同 12-50）

## 検討した代替案

表の字面と却下理由は仕様工程が起草した。却下理由は、選択肢を示した際に仕様工程が添えた帰結であり、人間が選択時に述べた理由ではない。人間が 2026-12-17 に選んだのは、決定1〜4 の側である。

| 案 | 却下理由 |
|---|---|
| ADR を起こさず、仕様（AC-7-1）だけを改める | ADR 0003・0014 が書いた「`lambda:InvokeFunctionUrl` を当該関数のみに限る」と現況が食い違ったまま、その理由が ADR に残らない |
| ADR 0003・0014 を置き換える（廃止・置換の扱いにする） | 両 ADR の決定（Function URL を `AWS_IAM` で保護する・実行ロールで Function URL を呼ぶ）は覆っていない。廃止扱いにすると「見直した」と誤読される（ADR 0003 の先例と同じ理由） |
| `lambda:InvokeFunction` を条件なしで足す | Function URL を通らずに Invoke API で直接呼ぶ経路を許す。ADR 0014 が却下した案と同じ経路を開く |
| `lambda:InvokeFunction` を `lambda:InvokeFunctionUrl` と同じ文に入れ、文全体に条件を付ける | 条件が `lambda:InvokeFunctionUrl` にも掛かり、いままで条件なしで許していた側の扱いを変える。文を分ければ、いまの文を変えずに残せる |

## 関連

- ADR 0001: ADR は書き換えず、追記もしない（運用ルール3）／AI は「承認済み」で起票しない（運用ルール5）
- ADR 0003（承認済み）: Function URL の IAM 認証と多層防御。本 ADR は延長であり、置き換えない。「未決事項」節の、廃止扱いにしなかった判断を先例として引く
- ADR 0014（承認済み）: BFF は実行ロールで Function URL を呼ぶ。本 ADR は延長であり、置き換えない。Invoke API で直接呼ぶ案の却下は変わらない
- ADR 0025: Issue と docs のレファレンス型運用（決定の正は本 ADR と仕様にあり、#214 に書き写さない）
- ADR 0026（承認済み）: permissions boundary。boundary の Action の集合は本 ADR で変わらない
- `docs/specs/infra-terraform.md`: D-30・AC-4-12・AC-7-1・AC-7-8 ⑧ (ii)・10-4-ah・10-4-ai・12-50
- `docs/specs/bff-wiring.md`: P-3
