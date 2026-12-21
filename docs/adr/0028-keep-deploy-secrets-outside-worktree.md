# 0028. 本番の実値ファイルを作業ツリーの外に置き、検査は実値を出力しない形にする

- **ステータス**: 承認済み
- **日付**: 2026-12-21
- **決定者**: 人間（プロジェクトオーナー）。2026-12-18 に、Issue #218（discussion）について、封じ方（置き場所を変え、検査も硬くして二重に防ぐ）と反映先（新しい ADR を起こし、仕様へ反映する。#218 は docs だけの PR で決着させる）を AskUserQuestion で明示選択した。2026-12-21 に、起草の前の確認（ゲート1）で、オーケストレーターが示した選択肢 (a)〜(h) を明示選択した（Q の番号は起こしていない。(a)〜(h) それぞれの中身と反映先は `docs/specs/infra-terraform.md` D-31 が持つ。`docs/rules/security.md` への反映も (c) に含まれる）。同日、起草の後に、`TF_CLI_ARGS`・`TF_CLI_ARGS_<名前>` も隔離で除くことを明示選択し、仕様工程が定めた検査の形の一部と、AC-3-6 の改め方を「このままでよい」と承認した（`docs/specs/infra-terraform.md` D-31 ⑦〜⑨）。いずれもオーケストレーター経由で受領。本文の起草は仕様工程。**2026-12-21、人間は本 ADR を承認した**（AskUserQuestion の明示選択。main エージェントが受領）

> **2026-12-21 追記**: 人間が本 ADR を承認した（AskUserQuestion の明示選択。main エージェントが受領）。main エージェントが、ステータスを「提案中」から「承認済み」に改めた。遷移は ADR 0001「ステータスの遷移」（提案中 → 承認済み）に従い、承認したのは人間である。**承認済みとなった以後、本 ADR は書き換えず、追記もしない**（ADR 0001 運用ルール3）。決定が覆るときは新しい ADR を起こす。
>
> 決定の中身（下の決定1〜5）は、人間が明示選択したものである。受け入れ条件としての字面（検査の形・手順の番号・限界の記述）は `docs/specs/infra-terraform.md`（D-31・AC-13）と `docs/specs/production-deploy.md`（D-11）が持ち、本 ADR へ書き写さない（ADR 0025）。この ADR の文面は **AI（仕様工程）が起草した**。AI は ADR を「承認済み」で起票しないため（ADR 0001 運用ルール5）、ステータスは「提案中」とする。
>
> **本 ADR は ADR 0016 を置き換えず、延長する。** ADR 0016 は「承認済み」のまま残し、本文とステータスを変えない（ADR 0001 運用ルール3）。ADR 0016 の決定（Cognito によるエンドユーザー認証・Google のクライアントシークレットをコミットしない）は保つ。本 ADR が改めるのは、同 ADR「悪い影響 / トレードオフ」が前提に置いた**値の置き場所**（`terraform.tfvars` は gitignore 済み）であり、その現況は本 ADR が持つ（「影響」節）。ADR 0027 が ADR 0003・0014 を延長した書き方に倣う。

## コンテキスト

1. **検査が、gitignore 済みの実値ファイルの中身を出力した** — 2026-12-18 に、`make verify` のうち3つのターゲット（`lint-tf`・`test-tf`・`scan-secrets`）が、変更の差分と無関係に赤になった。そのうち `lint-tf` の `terraform fmt -check -recursive -diff` は、gitignore 済みの `terraform.tfvars` の中身を出力した（出所: Issue #218 の本文）。検査の出力は、エージェントのセッションとトランスクリプトに残る
2. **`.gitignore` が保証するのは「コミットされない」ことだけである** — 「読まれない」ことも「出力されない」ことも保証しない。検査（`lint-tf`・`test-tf`・`scan-secrets`）とエージェントのセッションは、作業ツリー全体を見る。`terraform test` が構成のディレクトリの `terraform.tfvars`・`*.auto.tfvars` と環境変数 `TF_VAR_*` を読み込むことは実測済みである（`docs/specs/infra-terraform.md` 12-48 ④）
3. **値を与えるファイルの置き場所は未定だった** — `docs/specs/production-deploy.md` P-15 と `docs/specs/infra-terraform.md` AC-3-6（D-29 ⑥）は、置き場所と与え方を「人間が決めるまで未定」としていた。手順書（`docs/specs/production-deploy.md`）の手順は `terraform.tfvars` を前提に書かれていた（I-5-a・K-1・G-2 等）
4. **apply は人がホストで行う** — `terraform apply` は人が devcontainer の外（自分の環境）で行う（`docs/specs/production-deploy.md` P-1）。`.devcontainer/devcontainer.json` がマウントするのは作業ツリーと名前付きのボリュームだけであり、ホストのホームのディレクトリはマウントしていない。したがって、ホストのホームの下に置いたファイルは、devcontainer からも、その中で動くエージェントのセッションからも見えない
5. **local state は TF_DATA_DIR ではなく構成のディレクトリに書かれる** — `infra/bootstrap` は backend を持たない local state で動いている（`docs/specs/infra-terraform.md` AC-2-4）。変数ファイル・backend 設定ファイル・plan ファイル・`.terraform` を外へ移しても、bootstrap の state は作業ツリーに残る

## 決定

### 1. 本番の実値ファイルを作業ツリーの外に置き、オプションと環境変数で渡す

- 変数ファイル・backend 設定ファイル・plan ファイル・`.terraform`（TF_DATA_DIR）を、作業ツリーの外に置く。渡し方は `-var-file`・`-backend-config`・`TF_DATA_DIR` とする
- 置き場所は、ホストのホームの設定ディレクトリ（例: `$XDG_CONFIG_HOME/effort-tracker/`）の下とし、`terraform/` と `bootstrap/` を構成ごとに分ける（分けないと TF_DATA_DIR が混ざる）
- 変数ファイルは、Terraform が自動で読み込まない名前（例: `prod.tfvars`）にする。誤って構成のディレクトリへ戻しても読み込まれない
- `infra/bootstrap` に `backend "local"` を部分設定で置き、state の置き場所を `-backend-config` で外から渡す。local state であることは変えない
- 手元の既存のファイルは一度限りの移行で外へ移す。`.terraform` は移さず、外の TF_DATA_DIR で初期化をやり直す
- ファイルごとの置き場所・渡し方・移行の手順は `docs/specs/production-deploy.md`（D-11 と、そこから指す節）が持つ

### 2. 検査は実値を出力しない形にする

- `lint-tf` の `terraform fmt` から `-diff` を外す
- `lint-tf`・`test-tf` を隔離して動かす。一時の TF_DATA_DIR を使い、`TF_VAR_*`・`TF_CLI_ARGS`・`TF_CLI_ARGS_<名前>` を除いた環境で terraform を呼び（`TF_CLI_ARGS` 系は 2026-12-21 の起草の後に人間が決めた。環境変数を経由して `-var-file`・`-var` 等のオプションが足される経路を塞ぐ）、構成のディレクトリに Terraform が自動で読み込む変数ファイルがあれば、中身を出さずに失敗する
- 隔離は、偽の `terraform` を PATH に差し込む fixture で検査し、`make test-scripts` に合流させる。make ターゲットを増やさない
- 受け入れ条件は `docs/specs/infra-terraform.md`（D-31・AC-13）が持つ

### 3. `scan-secrets` は変えない

- `gitleaks dir .` が無視ファイルも走査することを、作業ツリーへ置き間違えたときの検出器として残す。`--redact` により値は出力されない

### 4. `.gitignore` の登録は残す

- `terraform.tfvars`・`*.tfbackend` 等の登録は、置き間違えたときの第二の防御として残す（`docs/specs/infra-terraform.md` AC-2-5）

### 5. 実装は別の task Issue で行う

- #218 は docs だけの PR で決着させる。Makefile・`infra/`・fixture の変更は、別の task Issue が仕様 → テスト → 実装の順で行う

## 影響

### 良い影響

- **実値ファイルが、検査とエージェントのセッションの見る範囲から外れる。** 作業ツリーに置かなければ、検査がどう書かれていても中身を読む経路が無い
- **置き間違えても、検査は中身を出さない。** 自動で読み込まれる名前で構成のディレクトリへ置けば、`lint-tf`・`test-tf` は中身を出さずに失敗する。`scan-secrets` は無視ファイルも走査する
- **手元と CI の結果が分かれる原因の1つが消える。** 構成のディレクトリの直下の自動で読み込まれる変数ファイルと、隔離が除く環境変数（`TF_VAR_*`・`TF_CLI_ARGS`・`TF_CLI_ARGS_<名前>`）が `terraform test` に届かなくなり、**これらの経路については**結果が分かれなくなる（`docs/specs/infra-terraform.md` AC-3-9・12-48 ④。隔離が実装された後に限る）。**テストのディレクトリの変数ファイルと、隔離が除く環境変数のほかの経路については確かめていない**（同 12-53 ④・12-52 ②）。結果が分かれることが無くなるとは言い切らない
- **置き場所が決まり、`docs/specs/production-deploy.md` P-15 の「未定」が解ける**

### 悪い影響 / トレードオフ

- **作業ツリーに置けば、検査が赤になる。** 中身は出ないが、`make verify` が通らない。外へ移すまで解けない
- **手順の遵守そのものは機械検査しない。** 事前ガードが拾うのは、自動で読み込まれる名前の変数ファイルだけである。それ以外の名前の変数ファイル・plan ファイル・`.terraform` を作業ツリーに置いたことは、`scan-secrets` が中身を秘密として検出しない限り現れない
- **apply の手順が長くなる。** `TF_DATA_DIR`・`-var-file`・`-backend-config` を毎回付ける。付け忘れると、backend の未初期化や必須の変数の欠落で止まる側に倒れる。ただし、対話で値を求められうる（`docs/specs/production-deploy.md` の限界）
- **隔離の効き目の一部は、実装工程で実測するまで確かめていない。** 一時の TF_DATA_DIR のもとで、焼き込んだ provider のミラーと lock が効くこと、`backend "local"` の部分設定を置いた後も検査が backend の設定を要さずに通ること、bootstrap の state を外へ移す手段は、未確認である（`docs/specs/infra-terraform.md` 12 節・`docs/specs/production-deploy.md` の限界）

### ADR 0016 との関係

- **ADR 0016「悪い影響 / トレードオフ」の「`terraform.tfvars` は gitignore 済み」は、置き場所の前提として古くなる。** Google のクライアントシークレットをコミットしないという決定は変わらない。値を与えるファイルは作業ツリーの外に置く。**置き場所の現況は本 ADR が持つ。** ADR 0016 を読むときは本 ADR を併せて読む
- ADR 0016 の本文は書き換えない（ADR 0001 運用ルール3）。決定は覆っていないため、廃止・置換の扱いにしない（ADR 0027 が ADR 0003・0014 を延長した扱いと同じ）

### 残る限界

- **隔離が除く環境変数（`TF_VAR_*`・`TF_CLI_ARGS`・`TF_CLI_ARGS_<名前>`）のほかに、値やオプションを terraform へ渡す環境変数があるかは確かめていない。** 隔離の検査は偽の `terraform` で行うため、本物の terraform の振る舞いは確かめない（`docs/specs/infra-terraform.md` 12 節）
- **devcontainer の外で人が実値を扱う作業（apply 等）の出力は、本 ADR の対象外である**

## 検討した代替案

表の字面と却下理由は仕様工程の整理である。人間が選択時に述べた理由ではない。人間が 2026-12-18 と 2026-12-21 に選んだのは、決定1〜5 の側である。

| 案 | 却下理由 |
|---|---|
| 検査だけを硬くする（置き場所は作業ツリーのまま） | 検査以外の読み手（エージェントのセッション）からは見えたままになる。`.gitignore` は読まれないことを保証しない |
| 置き場所だけを変える（検査は変えない） | 誤って作業ツリーへ戻したとき、`lint-tf` の `-diff` が再び中身を出力する。防御が手順の遵守1つに留まる |
| `scan-secrets` の `gitleaks dir` の走査から無視ファイルを外す | 作業ツリーに置き間違えた実値を検出する手段が減る。検査の弱体化に当たる（ADR 0010 §A） |
| 検査の前に実値ファイルを退避する運用で済ませる | 人の手順頼みであり、退避を忘れた回に漏れる。2026-12-18 の事象を防げない |
| SSM Parameter Store・Secrets Manager へ移し、変数ファイルをやめる | ADR 0016 と `docs/specs/cognito-auth-infra.md` の入力経路（Terraform の変数で受け取る）が大きく変わる。将来の検討とする |

## 関連

- ADR 0001: ADR は書き換えず、追記もしない（運用ルール3）／AI は「承認済み」で起票しない（運用ルール5）
- ADR 0010 §A: 検査の弱体化は人間の承認事項（`scan-secrets` の走査対象を狭めない根拠）
- ADR 0016（承認済み）: Cognito によるエンドユーザー認証。本 ADR は延長であり、置き換えない。「悪い影響 / トレードオフ」の置き場所の前提の現況を本 ADR が持つ
- ADR 0025: Issue と docs のレファレンス型運用（決定の正は本 ADR と仕様にあり、#218 に書き写さない）
- ADR 0027（承認済み）: 既存の ADR を置き換えずに延長する書き方の先例
- `docs/specs/infra-terraform.md`: D-31・AC-1-2・AC-2-4・AC-2-5・AC-3-6・AC-3-9・AC-13・11-37・11-38・12-48 ④・12-51〜12-53・12-55
- `docs/specs/production-deploy.md`: D-11・「手元の実値ファイルの置き場所」節・「手順 — 手元の実値ファイルの移行（一度限り）」節・L-6〜L-8
- `docs/harness/verification-loop.md`: 「検査は実値を出力しない — 手元の実値ファイル（ADR 0028）」節
- `docs/rules/security.md`: 機密ファイルの扱い
- `docs/specs/cognito-auth-infra.md`（AC-4-2・AC-8-7・11-12）・`docs/specs/bff-auth-termination.md`: 値の入力経路
- Issue #218: 本 ADR の決定の議論
