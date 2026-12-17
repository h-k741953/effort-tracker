# 本番デプロイの手順書 — 仕様

discussion Issue #189「本番デプロイ手順を docs のどこにどう置くか」の決定を受けた手順書である。本番へデプロイするときに人が行う手順の**順番**と、各手順の**1行の名前**と、各手順の**根拠の条文へのリンク**を持つ。

**条文を書き写さない**（D-3。ADR 0025）。各手順の中身（何を満たせばよいか・満たさないときの扱い）は、リンク先の条文が持つ。本手順書と条文が食い違って読めるときは、条文が正である。

**実値を書かない**（`docs/rules/security.md`）。アカウント ID・URL・ドメイン・バケット名・パラメータ名の実値・ARN を本手順書に書かない。人が使う資格情報の正体（どの主体か）も docs に記録が無いため決めず、「短期の資格情報」とだけ書く。

- **状態**: 決定済み。D-1〜D-6 は 2026-12-08 に人間が #189 で決定した（AskUserQuestion の明示選択。オーケストレーター経由で受領）。D-7・D-8 は仕様工程の定めである。2026-12-08 に人間が、D-7・D-8 を「このままでよい」と承認した（AskUserQuestion の明示選択）
- **日付**: 2026-12-08（仕様工程が起草し、同日の人間の決定を反映した）
- **決定者**: D-1〜D-6 は人間。D-7・D-8 は仕様工程が定め、2026-12-08 に人間が承認した（AskUserQuestion の明示選択で「このままでよい」を選んだ）。手順の番号・1行の名前の字面は仕様工程の定めであり、人間の決定ではない（覆すのに人間の承認は要らないが、仕様の改訂として扱う）
- **前提 ADR**: 0013（ホスティング）／0022（リセット用 Lambda）／0024・0026（デプロイロールの自己保護と、別の資格情報での apply）／0025（Issue と docs の責務分界。正解は `docs/`）。本仕様のために ADR を起こさない

---

## スコープ

- 初回デプロイの手順の順番（「手順 — 初回デプロイ」節）
- 2回目以降のデプロイの手順の順番（「手順 — 2回目以降のデプロイ」節）
- デプロイ後の確認のうち、`docs/` が持つもの（参照で含める。D-5）
- README にデモ URL を載せる時期の順序（D-6）

### 非スコープ

- **デプロイの実行**。人間の承認事項である（`docs/rules/responsibility.md`）。本手順書は順番を定めるだけで、実行を許すものではない
- **各手順の中身の条文**。根拠の仕様が持つ（D-3）。本手順書へ移さない
- **SSM パラメータの値の投入の手順の中身**。`docs/specs/infra-terraform.md`「運用手順 — SSM パラメータの値の投入」節が持つ。同節を広げない（D-1）
- **CI でのデプロイ**。デプロイ用のワークフローを作らない（`docs/specs/bff-ssr-artifact-and-static-assets.md` 非スコープ・D-5）
- **機械検査**。本手順書は人の手順であり、テストを持たない（「限界」節）
- **Issue #55 の未チェックの2項目**。Issue のタスクとして残し、本手順書に入れない（D-5）
- **README の編集そのもの**。本手順書が持つのは、デモ URL を載せる時期の順序だけである（D-6）

---

## 前提（P）

既に決まっていることの要旨である。本文は出典にあり、ここへ書き写さない。

| # | 前提（要旨） | 出典 |
|---|---|---|
| P-1 | `terraform apply` と静的アセットの同期は、人が devcontainer の外（自分の環境）で行う。CI でデプロイしない | `bff-ssr-artifact-and-static-assets.md` D-5・D-12、`infra-terraform.md` 非スコープ（本番への apply）・AC-1-5 |
| P-2 | 長期の認証情報（静的なアクセスキー）を使わない | `docs/rules/security.md` |
| P-3 | tfstate のバケットは本体の構成とは別のディレクトリ（`infra/bootstrap`）で、local state で作る。backend の設定ファイルはコミットしない | `infra-terraform.md` D-11・AC-2-4・AC-2-5 |
| P-4 | SSM パラメータの値は、人が Terraform の外で、apply より前に投入する | `infra-terraform.md`「運用手順 — SSM パラメータの値の投入」節・D-12・AC-8-2・AC-8-5 |
| P-5 | plan（apply を含む）の前に、4本の Lambda の成果物がすべて存在していなければならない。変更が1本に限られる場合も4本を先に作る | `infra-terraform.md` AC-4-11 ⑦・D-28 |
| P-6 | 成果物を作る手段は Makefile のターゲットである。ドメイン API・CloudFront 遮断は `infra-terraform.md` AC-9、リセット用は `demo-data-reset.md` AC-12-7、BFF・SSR は `bff-ssr-artifact-and-static-assets.md` AC-3 が持つ。BFF・SSR の zip と静的アセットは同じ1回のビルドから出たものでなければならない | 左の各条文、`bff-ssr-artifact-and-static-assets.md` AC-3-7 |
| P-7 | 静的アセットは `terraform apply`（BFF・SSR Lambda の更新）より先に載せる。順序は機械検査しない | `bff-ssr-artifact-and-static-assets.md` D-11 ②・AC-4-9・AC-7-8 |
| P-8 | 公開ドメインは CloudFront の既定ドメインであり、apply まで確定しない。サインインの戻り先と公開オリジンは、既定値を持たない変数で受け取る | `cognito-auth-infra.md` P-7・AC-5-3（サインインの戻り先を変数で受け取る）・AC-8-9（公開オリジンを変数で受け取る。既定値を持たせないのは同 (i)）、`infra/terraform/cognito.tf` の `cognito_callback_urls`（サインインの戻り先の変数が既定値を持たないのは構成が持つ事実であり、条文は定めていない）、`infra-terraform.md` D-14 |
| P-9 | デプロイロール自身・凍結ポリシー・Budget 系のリソース・boundary ポリシー等に差分がある apply は、CI のデプロイロールからは通らない。人が承認したうえで、デプロイロールとは別の資格情報で apply する | `infra-terraform.md` AC-7-8 ⑩・12-10、ADR 0024 決定4、ADR 0026 決定2 |
| P-10 | 初回デプロイの前に、人が実環境（Neon）で、デモの契約以外の契約の行が無いことと、DDL の型が既存のテーブルと合うことを確かめる。合わなければデプロイを進めず人へ上げる | `demo-data-reset.md` AC-3-6・AC-3-6-a |
| P-11 | 初回デプロイの直後に、人がリセット用 Lambda を手で1回起動し、成功をログで確かめる。起動のために、イベント源・リソースベースのポリシー・Function URL を足さない | `demo-data-reset.md` AC-3-6-b・AC-12-1 |
| P-12 | Scheduler 用ロールの信頼ポリシーの `aws:SourceArn` が、Scheduler が渡す値と一致することは確かめていない。確かめる先は AWS の公開文書である | `demo-data-reset.md` AC-13-16 |
| P-13 | デプロイから初回のリセットが成功するまで、E-8 は 500 を返しうる（事実の限界） | `demo-data-reset.md` AC-13-13 |
| P-14 | 本番デプロイは、`workmonth-implementation-design.md` AC-10-20 ③ の手段が入った後に行う | `demo-data-reset.md` P-17 |
| P-15 | `infra/terraform`・`infra/bootstrap` のどちらも、許すアカウント ID を既定値を持たない変数で受け取る。値を与えずに plan（apply を含む）すると止まり、資格情報のアカウントが与えた値と一致しないときも止まる。値はコミットされるファイルに置かない。値を与えるファイルの置き場所と与え方は未定であり、人間が決めたときは本手順書が持つ | `infra-terraform.md` AC-3-5〜3-7・D-29 |

---

## 決定（D）

| # | 主題 | 決定 | 決定者 |
|---|---|---|---|
| D-1 | 手順書の置き場所 | **`docs/specs/` に本手順書を新しく起こす。** `infra-terraform.md` の「運用手順 — SSM パラメータの値の投入」節は広げない | **人間**（2026-12-08、#189） |
| D-2 | 初回デプロイの apply の回数 | **初回デプロイは apply を2回に分ける。** 1回目は、サインインの戻り先と公開オリジンの変数（`cognito-auth-infra.md` AC-5-3・AC-8-9）に仮の値を与えて apply する（静的アセットのバケット・CloudFront 等ができる）→ 静的アセットを同期する → CloudFront の既定ドメインの実値を与えて2回目の apply をする。理由: CloudFront の既定ドメインは作るまで決まらず（P-8）、2つの変数は既定値を持たない必須の変数であり、静的アセットのバケットは同じ構成が作る。**帰結 —— `bff-ssr-artifact-and-static-assets.md` D-11 ②（静的アセットを apply より先に載せる）は、2回目の apply と2回目以降のデプロイで守られ、初回の1回目の apply だけは守れない例外とする**（1回目の apply より前には、アセットを載せるバケットが無い） | **人間**（2026-12-08、#189） |
| D-3 | 散らばった条文の扱い | **条文を本手順書へ移さず、参照だけにする。** 本手順書は順番・各手順の1行の名前・根拠の仕様へのリンクを持ち、条文を書き写さない（ADR 0025） | **人間**（2026-12-08、#189） |
| D-4 | リセット用 Lambda の手での起動の手段 | **apply と同じく、人が自分の短期の資格情報で、devcontainer の外から AWS CLI（`aws lambda invoke`）で起動する。** 静的なアクセスキーは使わない（`docs/rules/security.md`）。リソースベースのポリシーを足さない（`demo-data-reset.md` AC-12-1・AC-3-6-b ④） | **人間**（2026-12-08、#189） |
| D-5 | デプロイ後の確認 | **`docs/` が持つ確認（`demo-data-reset.md` AC-3-6-b・AC-13-16）を参照で含める。** AC-13-16 は AWS の公開文書で確かめるものであるため、apply の前後どちらでもよい確認として置く。**Issue #55 の未チェックの2項目は Issue のタスクとして残し、本手順書に入れない** | **人間**（2026-12-08、#189） |
| D-6 | README にデモ URL を載せる時期 | **リセット用 Lambda の手での起動が成功したことをログで確かめるまで、README にデモ URL を載せない**（順序で防ぐ）。直接アクセスが残る限界は `demo-data-reset.md` AC-13-13 が既に記録している | **人間**（2026-12-08、#189） |
| D-7 | 初回デプロイの直後の起動の時点 | D-2 により初回デプロイは2回の apply からなるため、`demo-data-reset.md` AC-3-6-b の「初回デプロイの直後」を、**2回目の apply の直後**と読む（初回デプロイが終わる時点） | 仕様工程の定め |
| D-8 | 初回の2回の apply の間の成果物 | 2回目の apply には、1回目と同じビルドの成果物を使う。**別のビルドの成果物を使うときは、2回目の apply の前にそのビルドの静的アセットを載せ直す**（P-6 の「同じ1回のビルド」と P-7 の順序からの帰結であり、新しい要求ではない） | 仕様工程の定め |

---

## 手順 — 初回デプロイ

「場所・資格情報」の列の「外・短期」は、人が devcontainer の外で、自分の短期の資格情報で行うことを指す（P-1・P-2）。初回の apply は、デプロイロール自身と自己保護の対象のリソースを作る apply であり、P-9 の扱いに当たる。

```mermaid
flowchart TD
  Z["I-0 前提が満たされていることを確かめる"] --> A
  A["I-1〜I-2 デプロイ前の確認（Neon）"] --> B["I-3 state バケットを作る"]
  B --> C["I-4 SSM に値を投入する"]
  C --> D["I-5 4本の成果物を作る"]
  D --> E["I-6 1回目の apply（仮の値）"]
  E --> F["I-7 静的アセットを同期する"]
  F --> G["I-8 2回目の apply（既定ドメインの実値）"]
  G --> H["I-9 リセット用 Lambda を手で1回起動し、ログで確かめる"]
  H --> I["I-10 README にデモ URL を載せる"]
```

図は順番のある手順（I-0〜I-10）だけを描く。I-C は順番を問わない手順であるため図に含めない（表の最終行）。

| # | 手順（1行の名前） | 根拠 | 場所・資格情報 |
|---|---|---|---|
| I-0 | 前提が満たされていることを確かめる（AC-10-20 ③ の手段が入っている） | `demo-data-reset.md` P-17 | — |
| I-1 | デモの契約以外の契約の行が無いことを確かめる | `demo-data-reset.md` AC-3-6 | 人（Neon） |
| I-2 | DDL の型が既存のテーブルと合うことを確かめる | `demo-data-reset.md` AC-3-6-a | 人（Neon） |
| I-3 | tfstate のバケットを `infra/bootstrap` で作り、本体の backend の設定を与えて初期化する | `infra-terraform.md` D-11・AC-2-4・AC-2-5・AC-3-5〜3-7 | 外・短期 |
| I-4 | SSM パラメータに接続文字列の値を投入する | `infra-terraform.md`「運用手順 — SSM パラメータの値の投入」節 | 外・短期 |
| I-5 | 4本の Lambda の成果物を作る（`build-lambda-*` の4つ） | `infra-terraform.md` AC-4-11 ⑦・AC-9、`demo-data-reset.md` AC-12-7、`bff-ssr-artifact-and-static-assets.md` AC-3 | 人（ターゲットは devcontainer の中で成功する＝`bff-ssr-artifact-and-static-assets.md` AC-3-11） |
| I-6 | 1回目の apply をする（サインインの戻り先と公開オリジンに仮の値を与える） | D-2、`cognito-auth-infra.md` AC-5-3・AC-8-9、`infra-terraform.md` AC-7-8 ⑩・12-10・AC-3-5〜3-7 | 外・短期（デプロイロールとは別の資格情報） |
| I-7 | I-5 と同じビルドの静的アセットを、I-6 が作ったバケットへ載せる（`sync-static-assets`） | `bff-ssr-artifact-and-static-assets.md` AC-4・D-11・D-12 | 外・短期 |
| I-8 | 2回目の apply をする（CloudFront の既定ドメインの実値を与える） | D-2・D-8、`cognito-auth-infra.md` P-7・AC-5-3・AC-8-9、`bff-ssr-artifact-and-static-assets.md` D-11 ②、`infra-terraform.md` AC-3-5〜3-7 | 外・短期（I-6 と同じ扱い） |
| I-9 | リセット用 Lambda を手で1回起動し、成功をログで確かめる | `demo-data-reset.md` AC-3-6-b・AC-12-1、D-4・D-7 | 外・短期 |
| I-10 | README にデモ URL を載せる（I-9 の成功を確かめた後に限る） | D-6、`demo-data-reset.md` AC-13-13 | — |
| I-C | （apply の前後どちらでもよい）Scheduler 用ロールの `aws:SourceArn` の値を AWS の公開文書で確かめる | `demo-data-reset.md` AC-13-16、D-5 | 人（公開文書） |

- I-1・I-2・I-9 で条文が「人へ上げる」とする結果になったときは、次の手順へ進まない（扱いは各条文が持つ）
- I-C は AC-13-16 の限界を改めるものではない。一致しないと分かったときの扱い（条件を緩めない・値を改める判断は人間の承認事項）は同行が持つ

---

## 手順 — 2回目以降のデプロイ

| # | 手順（1行の名前） | 根拠 | 場所・資格情報 |
|---|---|---|---|
| N-1 | 4本の Lambda の成果物を作る（変更が1本に限られる場合も4本） | `infra-terraform.md` AC-4-11 ⑦・12-46 ③、`bff-ssr-artifact-and-static-assets.md` AC-3 | 人（I-5 と同じ） |
| N-2 | N-1 と同じビルドの静的アセットを載せる（apply より先） | `bff-ssr-artifact-and-static-assets.md` D-11 ②・AC-4・AC-3-7 | 外・短期 |
| N-3 | apply をする | `infra-terraform.md` AC-1-5・AC-3-5〜3-7 | 外・短期。差分が P-9 の対象に及ぶときはデプロイロールとは別の資格情報（`infra-terraform.md` AC-7-8 ⑩・12-10） |

- 接続文字列の値を差し替えるときは、apply と別に、`infra-terraform.md`「運用手順 — SSM パラメータの値の投入」節の経路で行う
- I-0〜I-4・I-6〜I-10・I-C は初回に限る手順であり、2回目以降は行わない（リセット用 Lambda の手での起動は初回デプロイの直後に限る＝`demo-data-reset.md` AC-12-1）

---

## 限界 — 本手順書が担保しないこと

| # | 内容 |
|---|---|
| L-1 | **手順の順番は機械検査しない。** 本手順書は人の手順であり、テストを持たない。担保は本手順書と、それに従う人の手に留まる（`bff-ssr-artifact-and-static-assets.md` AC-7-8・`demo-data-reset.md` AC-13-14 と同型） |
| L-2 | **初回の1回目の apply（I-6）から静的アセットの同期（I-7）までの間、BFF・SSR Lambda が返すページが参照する静的アセットが S3 に無い**（D-2 の帰結。`bff-ssr-artifact-and-static-assets.md` D-11 ②を守れない例外）。この間は公開オリジンも仮の値であり、デモ URL を README に載せていない（D-6） |
| L-3 | **初回の1回目の apply（I-6）から2回目の apply（I-8）までの間、サインインの戻り先と公開オリジンは仮の値である。** この間、サインインは正しく戻らない |
| L-4 | **README に載せる前でも、CloudFront の既定ドメインへの直接のアクセスは止められない。** D-6 は順序で防ぐだけである。デプロイから初回のリセットが成功するまでの限界は `demo-data-reset.md` AC-13-13 が記録している |
| L-5 | **本手順書の参照先の条文番号・節名が改められても、機械は気づかない。** 参照先を改める変更では、本手順書の参照を同じ変更で確かめる |

---

## 関連

- `docs/specs/infra-terraform.md` — D-11・AC-2-4・AC-2-5（state バケット）、「運用手順 — SSM パラメータの値の投入」節、AC-1-5、AC-4-11 ⑦・D-28、AC-7-8 ⑩・12-10、12-46
- `docs/specs/bff-ssr-artifact-and-static-assets.md` — D-5・D-11・D-12、AC-3、AC-4（AC-4-9）、AC-7-8
- `docs/specs/demo-data-reset.md` — P-17、AC-3-6・AC-3-6-a・AC-3-6-b、AC-12-1・AC-12-7、AC-13-13・AC-13-16
- `docs/specs/cognito-auth-infra.md` — P-7・AC-5-3・AC-8-9
- ADR 0024（決定4）・ADR 0026（決定2）— 別の資格情報での apply
- Issue #189 — 本手順書の決定の議論
