# BFF/SSR の成果物（OpenNext）と静的アセットの配置 — 仕様

discussion Issue #188「BFF/SSR の成果物（OpenNext）と静的アセットを誰がどう作り載せるか」の仕様である。ADR 0013 が採用した OpenNext（AWS 向け）で、BFF・SSR Lambda に載せる成果物を作る手段と、CloudFront が S3 から配信する静的アセットを S3 へ載せる手段の受け入れ条件を定める。

`docs/specs/infra-terraform.md` D-13 は、Terraform が**成果物のパスを変数で受け取るところまで**を持ち、OpenNext の導入・ビルド設定を別 Issue へ送った。本仕様はその受け皿である。**D-13 の決定（成果物のパスを変数で受ける・Terraform の中でビルドしない）は改めない。**

**版の値・実測値をこの仕様へ書き写さない。** `@opennextjs/aws` と `next` の版の持ち主は `apps/web/package.json` と `apps/web/package-lock.json` であり、README の「バージョンと固定箇所」の表はそれを現況として写す側である（AC-8）。振り分けの境界のパスの持ち主は `infra/terraform` の構成である（`infra-terraform.md` AC-4-2）。本仕様は役割で参照する（D-5 の行に現れるパスは、人間の決定の理由の説明であり、本仕様の要求ではない。要求は AC-4-3 が役割で持つ）。どのルートが事前描画されるかの持ち主はビルドの出力であり、本仕様はルート名を列挙しない（AC-2-6）。

- **状態**: 決定済み。D-1〜D-5 は 2026-12-02 に人間が決定した。起草で生じた論点（旧 Q-1・旧 U-1〜旧 U-6）と D-6 の細部も、2026-12-02 に人間が決定・承認した（D-6〜D-13）。2026-12-03 に、決定から派生した3点も人間が決めた（D-13 の 2026-12-03 追記・D-14・AC-2-6 を保つこと）。いずれも AskUserQuestion の明示選択であり、main セッション経由で受領した。2026-12-03 に、AC-2-6 の前提（静的生成されるページの例示）が事実と合わないことが判り、仕様工程が対象と判定をビルドの出力に従う形へ改めた（「改訂の記録」。人間の決定の趣旨は保つ）。この改訂から生じた2点 —— 改訂後の対象と判定を受け入れるか（D-4 の再決定）、AC-3-12 ① の除外を認めるか —— も、2026-12-03 に人間が AskUserQuestion の明示選択で決めた（main セッション経由で受領）。reviewer 往復3 が指摘した2点 —— AC-2-6-a で版を一致させる手段、AC-3-8 の一部と AC-3-12 ① を入れる工程 —— も、同日に人間が AskUserQuestion の明示選択で決めた（main セッション経由で受領）。**人間の決定を待つ論点は残っていない**（reviewer 往復2・往復3 が人間の判断を要するとした点は、いずれも上の 2026-12-03 の決定で決まった。決定は D-4・AC-2-6-a の決定者の欄と、AC-3-8・AC-3-12 ① が持つ）
- **日付**: 2026-12-02（仕様工程が起草した）。2026-12-03（人間の決定を反映した。reviewer 往復1・往復2・往復3 の指摘を反映した）
- **決定者**: D-1〜D-14 は人間（D-6 は仕様工程の起案を人間が承認したもの）。AC で「**仕様工程の定め**」と印を付けた細部は仕様工程が定めたものであり、人間の決定ではない（覆すのに人間の承認は要らないが、仕様の改訂として扱う）
- **前提 ADR**: 0003（Function URL の IAM 認証）／0013（AWS ネイティブホスティングと OpenNext）／0014（実行ロールで呼ぶ）／0025（Issue と docs の責務分界。正解は `docs/`）。本仕様のために ADR を起こさない（D-10）

---

## スコープ

- `apps/web` への `@opennextjs/aws` の導入と、その版の固定（D-3）
- OpenNext の設定 —— BFF・SSR Lambda に載せる関数の範囲、キャッシュ類の無効化（D-4）、ラッパーと変換器（D-7）
- BFF・SSR Lambda の成果物（zip）を作る make ターゲット `build-lambda-bff-ssr`（D-2）
- 静的アセットを S3 へ載せる make ターゲット `sync-static-assets`（D-5・D-11・D-12）
- 上記の参照先の差し替え（`infra-terraform.md`・`web-app-scaffold.md`。D-1）と、`web-app-scaffold.md` AC-4-6 への例外の明記（D-8）
- README の「バージョンと固定箇所」の表の同期（D-13。実装コミットと同時に行う）

### 非スコープ

- **Terraform の構成の変更**。成果物のパスを変数で受け取る形（`infra-terraform.md` D-13・AC-4-5）と、CloudFront の振り分け（同 AC-4-2）は既にある。本仕様は `infra/terraform` を変えない（D-7 も Terraform を変えない側を選んだ）
- **Lambda の成果物の変化を Terraform が検知する手段**（`source_code_hash` 等）。`infra/terraform` の全 Lambda に共通する件であり、別の task Issue で扱う（D-14）
- **デプロイの実行**（`terraform apply` と、静的アセットの同期を実際に走らせること）。人間の承認事項である（`docs/rules/responsibility.md`）
- **デプロイの手順書の置き場所と中身**。discussion #189（未決）が持つ。本仕様は手順書の置き場所を決めない。手順書が従う順序は D-11 が持つ
- **CI でのデプロイ**。デプロイ用のワークフローを作らない。デプロイロール（`infra-terraform.md` D-15）を広げない（D-5）
- **`build-lambda-bff-ssr` を `make verify`・CI で走らせること**（D-9）
- **画像最適化・revalidation・warmer の関数、ISR・タグによる再検証の基盤**（S3 のキャッシュ・DynamoDB・SQS）。配置しない（D-4）
- **SST の導入**。ADR 0013 は「SST の導入の是非は実装時に別途判断する」とした。本仕様は SST を使わずに D-1〜D-5 を満たす
- **`.devcontainer/` の変更**（allowlist・Dockerfile）。`sync-static-assets` は devcontainer の外で実行する（D-12）。ビルドに変更が要るとわかったら人間の決定が要る（AC-3-11）
- **`docs/rules/` の変更**。`docs/rules/commands.md` の表に本仕様のターゲットを載せない（D-8）

---

## 前提（P）

既に決まっていることの要旨である。本文は出典にあり、ここへ書き写さない。

| # | 前提（要旨） | 出典 |
|---|---|---|
| P-1 | Next.js を Lambda + CloudFront + S3 の形へパッケージするアダプタは OpenNext（AWS 向け）とする | ADR 0013「アダプタは OpenNext を採る」 |
| P-2 | BFF・SSR Lambda は Node のマネージドランタイムで動く。成果物のパスは Terraform が変数で受け取り、Terraform の中でビルドしない | `infra-terraform.md` D-13・D-16・AC-4-5・AC-4-7 |
| P-3 | BFF・SSR Lambda のハンドラの指定と、成果物を受け取る変数は `infra/terraform` の構成が持つ。本仕様が作る zip は、その指定で起動できる形でなければならない（AC-3-5） | `infra/terraform` の BFF・SSR Lambda の定義（`infra-terraform.md` AC-4-5） |
| P-4 | CloudFront は、静的アセットを S3 オリジンへ、それ以外（SSR・Route Handler）を BFF・SSR Lambda の Function URL へ振り分ける。振り分けの境界のパスは構成側が持つ。BFF・SSR Lambda の Function URL は IAM 認証で、CloudFront から OAC の SigV4 署名で呼ばれる。Function URL は呼び出しモードを指定していない（既定のバッファリング） | `infra-terraform.md` AC-4-2・AC-4-3、`infra/terraform` の BFF・SSR Lambda の Function URL の定義 |
| P-5 | 静的アセット用のバケットは CloudFront の OAC からだけ読める。バケット名は構成が自動の接尾辞で作り、実値を `docs/` に書かない | `infra-terraform.md` AC-4-1・AC-2-5・`docs/rules/security.md` |
| P-6 | GitHub OIDC のデプロイロールの権限は限定列挙である。広げるのは人間の承認事項である | `infra-terraform.md` D-15・AC-7-8 |
| P-7 | Lambda の成果物は `lambda-artifacts/` の下に置き、コミットしない。Go の3本の成果物は Makefile の `build-lambda-*` ターゲットが作る（クロスコンパイル → 古い zip を消す → `python3 -m zipfile -c` で zip を作る）。`make test-scripts`（`make test` の経路）の fixture `test-makefile-lambda-package.sh` は、Makefile のレシピの内容からドメイン API 側と CloudFront 遮断 Lambda 側のターゲットを検出し、その**2本**を実際に呼んで zip の中身を検査する（検出の条件は同 fixture が持つ）。**`build-lambda-demo-data-reset` を呼ぶ fixture は無い**。zip CLI は devcontainer に無い | `Makefile` の「Lambda 成果物のビルド + zip 化」節と `test-scripts` ターゲット・`.github/scripts/test-makefile-lambda-package.sh`・`.gitignore`・`infra-terraform.md` AC-9-3〜9-5・AC-9-9 |
| P-8 | `apps/web` の依存は `package.json` と `package-lock.json` が確定させる。`package-lock.json` はコミットし、CI は `npm ci` を使う | `web-app-scaffold.md` AC-2-3 |
| P-9 | `make lint-web` / `make test-web` は、clone 直後に `npm ci` を行っただけの状態から、`next build` を先に走らせずに成功する | `web-app-scaffold.md` AC-6-1 |
| P-10 | gitleaks の除外は `apps/web/.next/` に限り、許可値は人間の決定で1つに固定されている。除外を黙って足さず、停止して人間へ上げる | `web-app-scaffold.md` AC-8-3・AC-11・AC-12 |
| P-11 | devcontainer 内で npm の取得が成立するかは、`web-app-scaffold.md` の時点で未実測とされた。成立しない場合に allowlist や Dockerfile を変えて解決しない | `web-app-scaffold.md` P-3 |
| P-12 | `make verify` は AWS の認証情報なしで完走する。`plan` / `apply` を CI の通常経路に入れない | `infra-terraform.md` AC-1-5・`docs/rules/commands.md` |
| P-13 | devcontainer には `aws` CLI が入っておらず、`init-firewall.sh` の allowlist に AWS のエンドポイントは無い | `.devcontainer/Dockerfile`・`.devcontainer/init-firewall.sh` |

---

## 決定（D）

| # | 主題 | 決定 | 決定者 |
|---|---|---|---|
| D-1 | 仕様の置き場所 | **`docs/specs/` に本仕様を新しく起こす。** `infra-terraform.md` の非スコープ（OpenNext の導入… 別 Issue が持つ）と参考文献、`web-app-scaffold.md` の非スコープと AC-9 の表（「Terraform の Issue」）を、本仕様を指すよう参照先を差し替える。**`infra-terraform.md` D-13 の決定内容は改めない** | **人間**（2026-12-02） |
| D-2 | ビルドの入口 | **`make build-lambda-bff-ssr` を足す。** 既存の Go 用の `build-lambda-*` 3本と同じ形にする | **人間**（2026-12-02） |
| D-3 | OpenNext の版 | **`@opennextjs/aws` を `apps/web` の devDependency とし、版を厳密に固定する（範囲指定子を使わない）。`package-lock.json` で確定させる。** 版の値の持ち主は `package.json` / `package-lock.json` であり、本仕様に版の値を書き写さない | **人間**（2026-12-02） |
| D-4 | Lambda の構成 | **サーバー関数だけを1本の BFF・SSR Lambda に載せる。** incrementalCache・tagCache・queue は dummy（またはそれに相当する無効化）にする。**画像最適化・revalidation・warmer などの関数は配置しない。** ビルドが事前描画した出力（静的生成）がこの構成で正しく返るかは確かめていない（OpenNext の設定検査は、インクリメンタルキャッシュを無効にすると「ISR and SSG will not work」と警告する）。したがって、**実装工程の最初にビルドして、事前描画された出力が正しく返ることを確かめ、返らなければ実装を進めず人間へ上げる**（AC-2-6。2026-12-03 に人間が、この確認を落とさないことを改めて確かめた）。（2026-12-03 仕様工程の改訂: 本行は起草時に静的生成されるページの例としてヘルプを挙げていたが、事実と合わないため例示を除き、確かめる対象をビルドの出力に従う形へ改めた。決定の内容は変えていない。経緯は「改訂の記録」）。**2026-12-03 人間の再決定**: 改訂後の対象と判定（AC-2-6 の細部）を、そのまま受け入れる。判定するのは AC-2-6-c の (i) HTML のページと (ii) HTML 以外に限り、(iii) Next.js の内部のルートは判定の対象外のままとする。改訂の時点の目録では判定の対象が (ii) だけで、(i) が無かったこと（「改訂の記録」）を承知のうえでの決定である。目録に (i) のページが加わったら、その変更の実装工程で確かめ直す（AC-2-6-i）。退けた選択肢: (b) (iii) のうちエラーのときに返る内部のルートを、エラーを起こす要求で確かめる対象に入れる | **人間**（2026-12-02。確認を保つことは 2026-12-03。改訂後の対象と判定を受け入れることは 2026-12-03 の再決定） |
| D-5 | 静的アセットの配置 | **人が make ターゲットで `aws s3 sync` を実行する**（人が自分の資格情報で行う。`terraform apply` と同じ手）。**CI 化しない。デプロイロール（`infra-terraform.md` D-15）を広げない。CloudFront のキャッシュの無効化はしない**（S3 へ振り分けるのは `/_next/static/*` だけで、名前にハッシュが付くため）。**手順書の置き場所は #189（discussion、未決）が決める**。本仕様では決めない | **人間**（2026-12-02） |
| D-6 | 成果物の置き場所と make ターゲットの細部 | zip を `lambda-artifacts/bff-ssr/server-function.zip` に出す（AC-3-3）。静的アセットを載せるターゲットの名前を `sync-static-assets` とし、バケット名を make の変数 `STATIC_ASSETS_BUCKET` で受ける（AC-4-1・AC-4-2）。`build-lambda-bff-ssr` は `npm ci` / `npm install` を走らせない（AC-3-4） | 仕様工程が起案し、**人間**が 2026-12-02 に承認 |
| D-7 | ラッパーと変換器（旧 Q-1 = (b)） | **既定と同じ組み合わせ —— ラッパー `aws-lambda`（ストリーミングしない）と変換器 `aws-apigw-v2` —— を OpenNext の設定に明示する**（AC-2-4）。**Terraform は変えない** —— BFF・SSR Lambda の Function URL は呼び出しモードを指定しておらず（P-4）、バッファする既定と合う。帰結として、`@opennextjs/aws` の版を上げて既定が変わっても、組み合わせは設定の差分なしには変わらない。退けた選択肢: (a) 既定に任せ、設定に書かない（版を上げたときに、設定の差分なしに挙動が変わりうる）／(c) ストリーミングのラッパーにし、Function URL の呼び出しモードをストリーミングにする（`infra/terraform` の変更を伴い、CloudFront の OAC・timeout＝`infra-terraform.md` AC-4-10 との組み合わせを確かめる必要がある） | **人間**（2026-12-02） |
| D-8 | `web-app-scaffold.md` AC-4-6 との関係（旧 U-1 = (b)） | **`web-app-scaffold.md` AC-4-6 を改め、`build-lambda-bff-ssr` と `sync-static-assets` の2つを、理由つきの例外として明記する**（AC-5-4）。要求を緩める方向の改訂であり、人間が承認した。**例外はこの2つに限る。** **`docs/rules/commands.md` の表には載せない**（AC-4-6 が表を増やさないとした理由＝毎回読まれるトークンを増やさない、を保つ）。**`verify`・`test`・`lint` の依存関係も変えない**（D-9）。退けた選択肢: (a) AC-4-6 は #9 の検査ターゲットについての定めであり、成果物のビルドとデプロイのターゲットは対象の外と読む旨を注記する／(c) AC-4-6 を保ち、D-2・D-5 の make ターゲットを見直す | **人間**（2026-12-02） |
| D-9 | `make verify`・CI との関係（旧 U-2 = (a)） | **`build-lambda-bff-ssr` を `make verify`・CI に入れない。** `verify`・`test`・`lint` の依存に入れず、ビルドを実際に走らせる fixture も、Makefile のレシピの形を読む fixture も、`make test` の経路と CI に置かない。AC-3 の検査は、実装工程と、デプロイの前に人が `make build-lambda-bff-ssr` を走らせて確かめるに留める（AC-3-14）。**帰結として、CI はビルドの破損に気づけない**（AC-7-6）。`verify`・`test`・`lint` の依存に入れない点は Go の `build-lambda-*` 3本と同じ扱いである。（**仕様工程の注記**: Go の3本のうち2本は `make test-scripts` の fixture が実際に呼んで中身を検査しているが、`build-lambda-demo-data-reset` を呼ぶ fixture は無い＝P-7。本ターゲットは後者と同じく、`make test` の経路に検査を持たない）退けた選択肢: (b) Makefile のレシピの形だけを読む軽い fixture を `make test-scripts` に入れ、ビルドそのものは走らせない／(c) ビルドを実際に走らせる fixture を `make test` の経路に入れる（CI の時間が延びる） | **人間**（2026-12-02） |
| D-10 | ADR を起こすか（旧 U-3 = (a)） | **ADR を起こさない。** D-4（サーバー関数だけを載せ、キャッシュ類を無効にする）と D-5（静的アセットを人が手で載せ、CI 化しない）は、ADR 0013 が OpenNext を採ると決めたことの内側の構成の決定であり、本仕様の D が持つ（`infra-terraform.md` の D 表と同じ扱い）。**D-4 の帰結として ISR・SSG が使えない制約を限界に明記する**（AC-7-7）。退けた選択肢: (b) ADR を起こし、D-4・D-5 とその代替案を記録する | **人間**（2026-12-02） |
| D-11 | 静的アセットを載せる細部（旧 U-4） | ①**古いオブジェクトを消さない** —— `aws s3 sync` に `--delete` を付けない。前の版のページを開いたままのブラウザが古いアセットを取得できる。帰結として、オブジェクトは版を重ねるたびに増え続ける（AC-7-9）。退けた選択肢: 消す（バケットが最新の版だけになる。デプロイの直後に古いページから要求されたアセットが見つからなくなる）。②**`terraform apply`（BFF・SSR Lambda の更新）より先に、静的アセットを載せる** —— 新しいページが参照するアセットが先にある。手順書（#189）はこの順序に従う。退けた選択肢: 後に載せる／決めずに #189 に委ねる。③**`Cache-Control` を付けない** —— ブラウザのキャッシュは既定の扱いとする。退けた選択肢: ハッシュ付きの名前であることを前提に、長い期間の不変のキャッシュを指示する | **人間**（2026-12-02） |
| D-12 | 静的アセットを載せる実行環境（旧 U-5 = (a)） | **`sync-static-assets` は、`terraform apply` と同じく、人が devcontainer の外（自分の環境）で実行する。** `.devcontainer/Dockerfile` と `init-firewall.sh` を変えない（P-13）。手順書は #189 が持つ。退けた選択肢: (b) devcontainer に `aws` CLI を入れ、allowlist に AWS のエンドポイントを足す | **人間**（2026-12-02） |
| D-13 | README の「バージョンと固定箇所」の表（旧 U-6 = (a)） | **README の表に `@opennextjs/aws` の行を足す。依存を入れる実装コミットで同時に行う**（`web-app-scaffold.md` AC-7 と同じく、構成が変わっていない時点で docs を書き換えると docs が虚偽になるため）。固定箇所は `apps/web/package.json` / `apps/web/package-lock.json` とする（AC-8）。退けた選択肢: (b) 足さない。**2026-12-03 追記 — 人間の決定**: README の Next.js の行の版が、`apps/web/package.json` の現況と食い違っている。これは事実の記述の食い違いであり、現況へ改める対象である（`docs/rules/development-process.md`）。**`@opennextjs/aws` の行を足す同じ実装コミットで、Next.js の行も現況へ改める**（AC-8-3）。`docs:` コミットでは README を編集しない | **人間**（2026-12-02。Next.js の行は 2026-12-03） |
| D-14 | 成果物の変化を Terraform が検知する手段（2026-12-03） | `infra/terraform` の全 Lambda が、成果物の変化を検知する手段（`source_code_hash` 等）を持たない件は、**本仕様（#188）の範囲に含めず、別の task Issue で扱う**（起票は main セッションが行う）。本仕様は限界として参照するに留める（AC-7-3） | **人間**（2026-12-03） |

### D-4 で使えなくなるもの

D-4 は、`apps/web` が次の機能に頼っていないことを前提にする。次の機能を使う変更を `apps/web` に入れるときは、D-4 の見直しが要る。見直しは人間の承認事項である（AC-2-5）。限界としての記述は AC-7-7 が持つ。

- `next/image` の画像最適化（画像最適化の関数を配置しないため）
- ISR、`revalidate` による再検証、タグ・パスを指定したオンデマンドの再検証（incrementalCache・tagCache・queue と revalidation の関数を無効にするため）

ビルドが事前描画した出力をそのまま返すこと（SSG の配信）は、ここに挙げない。この構成で使えるかは決まっておらず、AC-2-6 が実装工程の最初に確かめる（**仕様工程の定め**。D-10 の「ISR・SSG が使えない」の読み方は AC-7-7 が持つ）。AC-2-6 が判定するのは目録の (i)・(ii) のルートだけであり、目録に (i) のページが無い間は、事前描画された HTML のページが返るかは確かめられない。この状態を受け入れることは、2026-12-03 に人間が再決定した（D-4。限界は AC-7-7 (d)）。

### 改訂の記録（2026-12-03。D-4・AC-2-6・AC-3-8・AC-3-12・AC-7-7）

**特定時点（2026-12-03）の記録であり、現況を述べるものではない。** どのルートが事前描画されるかの現況の持ち主はビルドの出力（事前描画の目録）であり、本節はそれを現況として持たない。`next` の版の現況の持ち主は `apps/web/package.json` / `apps/web/package-lock.json` である。

- 2026-12-02 の起草では、D-4 と AC-2-6 がヘルプを静的生成されるページの例に挙げ、AC-2-6 は「少なくともヘルプを含む」ルートを対象とし、ページの HTML が返ることで判定するとしていた
- 2026-12-03、reviewer 往復1（C-1）の指摘を受けてオーケストレーターが `apps/web` で `next build` を実行したところ、ヘルプを含むすべてのページが動的な描画と示され、事前描画の目録に載るルートは、Next.js の内部のルート1件と HTML 以外のルート1件だけであった（利用者が URL で開くページは無かった）。出所: 同日のオーケストレーターの実測（ビルドの出力のルートの表と `prerender-manifest.json`）。実測の内容（ルート名を含む）は Issue #188 のコメント（https://github.com/h-k741953/effort-tracker/issues/188#issuecomment-7368038637 ）に残っており、本節はそれを書き写さない。**この実測は、`package.json`・`package-lock.json` が固定する `next` の版でのビルドではない** —— ビルドに使われた `next` は、その時点で `apps/web/node_modules` に入っていた版であり、固定された版と異なっていた（同コメント）。固定した版でどのルートが事前描画されるかは、AC-2-6 が実装工程で確かめる（AC-2-6-a）。原因は、ルートの layout がリクエストごとの値（cookie）を読むことと見られる。layout が `cookies()` を呼ぶことは、仕様工程が `apps/web/src/app/layout.tsx` を読んで確かめた
- これを受け、仕様工程が AC-2-6 の対象と判定を、固定のルート名ではなくビルドの出力が持つ現況に従い、ルートの種類ごとに定める形へ改めた。対象が1件も無い場合の扱いも定めた。**人間の決定の趣旨 —— キャッシュ類を無効にした構成で、事前描画された出力が正しく返るかを実装工程の最初に確かめ、返らなければ止まる —— は改めていない**
- 2026-12-03、reviewer 往復2 が、上の改訂で唯一の事前描画の HTML が (iii) として判定から外れ、判定の対象が HTML 以外の1件だけになること、および AC-3-12 ① を人間の承認なしに定めたことを指摘した。同日、人間が AskUserQuestion の明示選択で次を決めた（main セッション経由で受領）。① 改訂後の対象と判定をそのまま受け入れる（D-4 の 2026-12-03 の再決定）。② AC-3-12 ① の除外を承認する（AC-3-12 ①）
- 2026-12-03、reviewer 往復3 が、AC-2-6-a の「一致させてからビルドする」に手段と停止条件が無いこと、および前半へ移した AC-3-12 ① に Red の手順が無く、出力先を `.gitignore` で無視する AC-3-8 が後半にあって順序が食い違うことを指摘した。同日、人間が AskUserQuestion の明示選択で次を決めた（main セッション経由で受領）。① 版を一致させる手段は `cd apps/web && npm ci` とし、`package.json`・`package-lock.json` を書き換えず、取得に失敗したら P-11 に従って停止する（AC-2-6-a）。② AC-3-8 のうち OpenNext のビルドの出力先を無視する部分と AC-3-12 ① を、前半の tester → implementer の範囲へ移す（AC-2-6-a・AC-3-8・AC-3-12 ①）

### 全体の流れ（参考）

```mermaid
flowchart LR
  subgraph build["make build-lambda-bff-ssr（AC-3）"]
    A["OpenNext のビルド<br/>（apps/web。next build を含む）"] --> B["サーバー関数の出力"]
    A --> C["静的アセットの出力"]
    B --> D["lambda-artifacts/bff-ssr/server-function.zip"]
  end
  C -->|"① make sync-static-assets（人・devcontainer の外。AC-4）"| G["静的アセット用 S3"]
  D -->|"② 変数でパスを渡す（infra-terraform.md D-13）"| E["terraform apply（人）"]
  E --> F["BFF・SSR Lambda"]
  H["CloudFront"] -->|"静的アセットのパス（構成が持つ）"| G
  H -->|"それ以外"| F
```

①→② の順序は D-11 ②が持つ。順序は機械検査しない（AC-7-8）。

---

## 受け入れ条件（AC）

| AC | 主題 | 主に効く工程 |
|---|---|---|
| AC-1 | `@opennextjs/aws` の導入と版の固定（D-3） | tester・implementer |
| AC-2 | OpenNext の設定と、事前描画された出力の確認（D-4・D-7） | implementer・reviewer |
| AC-3 | `make build-lambda-bff-ssr`（D-2・D-6・D-9） | tester・implementer |
| AC-4 | 静的アセットを S3 へ載せる make ターゲット（D-5・D-6・D-11・D-12） | tester・implementer・reviewer |
| AC-5 | 参照先の差し替えと AC-4-6 の例外（D-1・D-8） | reviewer |
| AC-6 | 作ってはならないもの | reviewer |
| AC-7 | 機械検査の範囲と限界 | tester・reviewer |
| AC-8 | README の同期（D-13） | implementer・reviewer |

### AC-1. `@opennextjs/aws` の導入と版の固定（D-3）

| # | 条件 | 期待 |
|---|---|---|
| 1-1 | 置き場所 | `apps/web/package.json` の **`devDependencies`** に `@opennextjs/aws` がある。`dependencies` には無い |
| 1-2 | 版の指定の形 | `devDependencies` の `@opennextjs/aws` の値は、**厳密な版**（`メジャー.マイナー.パッチ` の3つの数、またはそれにプレリリースの接尾辞が付いた形）である。`^`・`~`・`>`・`<`・`=` で始まる指定、`*`・`x` を含む指定、空白や `||` で範囲を表す指定、`latest` などのタグ、URL・パスの指定は不合格とする |
| 1-3 | lock での確定 | `apps/web/package-lock.json` に `@opennextjs/aws` が記録され、その版は 1-2 の値と一致する。lock は `npm install` で生成し、手で編集しない |
| 1-4 | peer の依存を満たすこと | 生成物の無い作業ツリーで `cd apps/web && npm ci` が、`--legacy-peer-deps`・`--force` を付けずに成功する。`next` の版が `@opennextjs/aws` の peerDependencies を満たさないときは、これらのフラグや `overrides` で通さず、停止して人間へ上げる |
| 1-5 | 版の値を書き写さない | 版の値を本仕様・Makefile・`docs/` に書かない（README の表は現況を写す側であり、AC-8 が持つ）。版を上げるときは `package.json` と `package-lock.json` を同じコミットで直し、README の表も同じコミットで現況へ改める（AC-8-4） |
| 1-6 | 直接依存を増やさない | 本仕様のために `apps/web/package.json` へ足す直接依存は `@opennextjs/aws` の1つだけとする。ほかの直接依存を足す必要が生じたら、停止して人間へ上げる（`web-app-scaffold.md` AC-8-4 の趣旨） |
| 1-7 | 既存のハーネスを壊さないこと | 1-1〜1-3 を入れた後も、clone 直後に `npm ci` を行っただけの状態から `make lint-web` と `make test-web` が成功する。`build-lambda-bff-ssr` を先に走らせる必要があってはならない（P-9） |

### AC-2. OpenNext の設定と、事前描画された出力の確認（D-4・D-7）

| # | 条件 | 期待 |
|---|---|---|
| 2-1 | 設定の置き場所 | OpenNext の設定ファイルを `apps/web` の直下に置く（ファイル名は OpenNext の規約に従う）。リポジトリの直下に置かない（`web-app-scaffold.md` AC-1-1 の趣旨） |
| 2-2 | キャッシュ類の無効化 | 既定の関数（サーバー関数）の設定で、**incrementalCache・tagCache・queue の3つをいずれも dummy にする**。OpenNext が dummy を提供しないものがあれば、それに相当する無効化を使う。その場合は使った手段と理由を本仕様の D に追記する（`docs:` コミット）。3つのどれかを既定（S3・DynamoDB・SQS を使う実装）のまま残さない |
| 2-3 | 外部の基盤に頼らないこと | BFF・SSR Lambda が、キャッシュ・タグ・キューのための S3 バケット・DynamoDB テーブル・SQS キューを要さない。帰結として、BFF・SSR Lambda の実行ロールの権限と環境変数を、本仕様のために足さない（`infra/terraform` を変えない。非スコープ） |
| 2-4 | ラッパーと変換器（D-7） | 既定の関数（サーバー関数）の設定の上書き（override）に、**ラッパー `aws-lambda` と変換器 `aws-apigw-v2` を、いずれも明示的に書く**。どちらかを省略して既定に任せる形は不合格とする（既定と同じ値であっても書く。D-7 の趣旨は、版を上げても組み合わせが設定の差分なしに変わらないことである）。ストリーミングのラッパー（`aws-lambda-streaming` 等）を使わない。`infra/terraform` の Function URL の呼び出しモードを変えない |
| 2-5 | D-4 の前提を崩さないこと | 「D-4 で使えなくなるもの」に挙げた機能を `apps/web` に入れる変更は、D-4 の見直しを伴う。見直しは人間の承認事項であり、実装工程が関数やキャッシュを足して通さない |
| 2-6 | 事前描画された出力の確認（D-4 の人間の決定。2026-12-03 に保つことを再確認。同日に対象と判定を改め＝「改訂の記録」、改めた対象と判定を人間が受け入れた＝D-4 の再決定） | **人間の決定**: キャッシュ類を無効にした構成（2-2）で、ビルドが事前描画した出力が正しく返るかを、**実装工程の最初に**確かめる。返らなければ実装を進めず、停止して人間へ上げる。この確認を省かない・後回しにしない。細部は下の「AC-2-6 の細部」が持つ（各行に決定者を示す） |

#### AC-2-6 の細部

「事前描画された」ルートとは、ビルドの出力が持つ事前描画の目録（現況では Next.js が出力する `prerender-manifest.json` の `routes`）に載るルートをいう。**目録が現況の持ち主であり、本仕様はルート名を列挙しない。** 動的な描画と示されたルートは対象にしない。

| # | 条件 | 期待 | 決定者 |
|---|---|---|---|
| 2-6-a | 時期 | 実装工程を前半と後半に分ける。**前半**: AC-1 と AC-2-1〜2-4（AC-8 は AC-1 と同じ実装コミットに入る＝8-1）を、tester が Red を確かめ、implementer が Green にする。その直後に、本確認を行う。**後半**: AC-3 と AC-4 の tester → implementer（下で前半に含める AC-3-8 の一部と AC-3-12 ① を除く）。**本確認が合格（または 2-6-f の「対象なし」）で終わるまで、後半の tester に着手しない。** 前半の時点では `build-lambda-bff-ssr` がまだ無いため、ビルドは OpenNext のビルドを `apps/web` で直接行う（AC-3 のターゲットと同じ設定・同じ版で行う）。「同じ版」は、`apps/web/package-lock.json` が固定する `next` と `@opennextjs/aws` の版をいう。ビルドの前に、`apps/web/node_modules` に入っている両者の版が固定された版と一致することを確かめ、PR に記す。一致しなければ、`cd apps/web && npm ci` で一致させてからビルドする（「改訂の記録」の実測は、固定された版でのビルドではなかった）。これは前半で実装工程が手で行う手順であり、`build-lambda-bff-ssr` の振る舞いではない（ターゲットは `npm ci` を実行しない＝AC-3-4）。`package.json`・`package-lock.json` を書き換えない。取得に失敗したら、P-11 に従い、停止して人間へ上げる。AC-3-8 のうち OpenNext のビルドの出力先を `.gitignore` で無視する部分と、AC-3-12 ① の除外は、前半の範囲に含め、tester が Red を確かめ、implementer が Green にする。いずれも前半で最初にビルドを走らせる**前に**入れる（後半の AC-3 を待たない）。ビルドの出力が作業ツリーに残った状態で、前半の `make lint-web`・`make test-web` が出力を検査の対象に取らないようにするためである | 「実装工程の最初に」「省かない・後回しにしない」は人間。版を一致させる手段（`npm ci`）・`package.json`・`package-lock.json` を書き換えないこと・取得の失敗で停止することは人間（2026-12-03）。AC-3-8 の出力先の無視と AC-3-12 ① の除外を前半の tester → implementer の範囲に入れ、最初のビルドの前に入れることは人間（2026-12-03）。前半と後半の切り分けと、版の一致を確かめることは**仕様工程の定め** |
| 2-6-b | 対象 | 目録に載るルートを**すべて**対象にし、それぞれを 2-6-c の種類に分ける。目録の場所と読み方は実装工程が選び、PR に記す。種類を決められないルートがあれば、推測で分けず、停止して人間へ上げる | **仕様工程の定め** |
| 2-6-c | 種類 | (i) **HTML のページ** —— ビルドの出力がそのルートについて HTML を事前描画したもの。(ii) **HTML 以外** —— 画像・テキストなどの、ビルドの出力が HTML 以外の本文を事前描画したもの。(iii) **Next.js の内部のルート** —— 名前が `/_` で始まり、利用者が URL で直接要求する経路を持たないもの。(iii) に当たるルートは、本文が HTML であっても (iii) に分ける。種類の手がかりは、目録がそのルートについて持つ見出し（`Content-Type` 等）と、ビルドの出力のファイルである | **仕様工程の定め** |
| 2-6-d | 呼び方 | サーバー関数の出力（zip の中身になるディレクトリ。3-5）のハンドラを、BFF・SSR Lambda が受け取るのと同じ形のイベント（Function URL の要求の形。D-7 の変換器 `aws-apigw-v2` が受け取る、API Gateway v2 のペイロードの形）で、ローカルに呼ぶ。呼ぶ手段は実装工程が選ぶ。新しい依存を足さない（1-6）。BFF・SSR Lambda の環境変数が要るときは**ダミー値**を与えてよい（実値・資格情報を使わない＝`docs/rules/security.md`）。**AWS（ドメイン API の Function URL を含む）へ通信しない。** 確認に AWS への通信が要るとわかったら、停止して人間へ上げる | **仕様工程の定め** |
| 2-6-e | 判定 | (i) HTML のページ: **状態コード 200**、`Content-Type` が HTML、本文が、そのページに固有の文言（ビルドが出力した事前描画の HTML から実装工程が選ぶ。全ページに共通する layout の文言は使わない）を含む。(ii) HTML 以外: **状態コード 200**、`Content-Type` がビルドの出力の示すものと一致し、本文（応答が base64 で符号化されていれば復号したもの）が、ビルドの出力のそのルートの本文と**バイト単位で一致**する。(iii) Next.js の内部のルート: 直接の要求での判定の対象にしない。対象にしなかったルートと理由を PR に記す（帰結は AC-7-7） | 判定の形は**仕様工程の定め**。判定の対象を (i)・(ii) に限り、(iii) を対象外のままとすることは人間（2026-12-03 の D-4 の再決定） |
| 2-6-f | 対象が無いとき | 目録を読んだ結果、(i)・(ii) に当たるルートが1件も無いときは、そのことと、読んだ目録の中身（(iii) に分けたルートを含む）を PR に記し、本確認を終えてよい。**目録が見つからない・読めないときは「対象なし」と扱わず**、停止して人間へ上げる | **仕様工程の定め** |
| 2-6-g | 不合格のとき | **(i)・(ii) の1つでも 2-6-e を満たさなければ、実装を進めず、停止して人間へ上げる。** ページを動的な描画へ切り替える、キャッシュを有効にする、ルートを対象から外す（2-6-c の定義に当たらないのに (iii) へ分けることを含む。(iii) を判定の対象外とするのは、2-6-c の定義に当たるルートに限る）、などの回避で通さない | 停止すること・回避しないことは人間（D-4）。回避の列挙は**仕様工程の定め** |
| 2-6-h | 記録 | 確かめた結果（対象のルート・種類・合否・(iii) に分けたもの）は実装 PR に残し、本仕様に書き写さない（実測を仕様の条文に埋め込まない） | **仕様工程の定め** |
| 2-6-i | 確かめ直し | 後の変更で、目録に (i) または (ii) のルートが新たに加わるとき（例: ページが動的な描画から事前描画へ変わる）は、その変更の実装工程で本確認をやり直す。機械は加わったことに気づけない（AC-7-7） | 起案は**仕様工程の定め**。(i) のページが加わったら確かめ直すことは、2026-12-03 に人間が D-4 の再決定の条件とした |

### AC-3. `make build-lambda-bff-ssr`（D-2・D-6・D-9）

| # | 条件 | 期待 |
|---|---|---|
| 3-1 | ターゲットの存在と説明 | `Makefile` に `.PHONY` のターゲット `build-lambda-bff-ssr` があり、`## ` の説明を持つ。`make help` の出力にこの名前と説明が出る |
| 3-2 | 引数なしで実行できること | `make build-lambda-bff-ssr` を引数なしで実行できる（`infra-terraform.md` AC-9-5 と同型） |
| 3-3 | 既存の3本と同じ形（D-2） | ① 最初に `==> build-lambda-bff-ssr` を出す。② 成果物のディレクトリを `$(LAMBDA_ARTIFACT_DIR)` の下に `bff-ssr` として作り、zip を `$(LAMBDA_ARTIFACT_DIR)/bff-ssr/server-function.zip` に出す（D-6）。パスは既存の3本と同じく Makefile の変数で持つ。③ zip を作る前に古い zip を消す。④ zip は `python3 -m zipfile -c` で作る（zip CLI を前提にしない＝P-7）。⑤ 最後に `  -> ` に続けて zip のパスを出す。⑥ Makefile の「Lambda 成果物のビルド + zip 化」節に置き、節の冒頭のコメントが本仕様を参照する |
| 3-4 | 依存の取得をしない | ターゲットは `npm ci`・`npm install`・`npm update` を実行しない（`package-lock.json` を書き換えない。D-6）。`apps/web/node_modules` が無いときは、何が無く、先に `npm ci` が要ることをログに出して非 0 で終わる。黙って成功しない |
| 3-5 | zip の中身 — 起動できる形 | zip は、OpenNext が出力する**サーバー関数のディレクトリの中身**を、ディレクトリの接頭辞を付けずに直下へ置いたものである。zip の直下に、BFF・SSR Lambda のハンドラの指定（P-3）が指すモジュールがあり、そのモジュールが指定の名前の関数を公開する。検査は2つに分ける（**仕様工程の定め**）。① zip のエントリの一覧を読み、直下にそのモジュールがあること、エントリの名前がビルドの出力先のディレクトリ名・`./`・`/` のいずれでも始まらないことを見る。② 関数の公開はエントリの一覧では確かめられないため、zip を一時ディレクトリへ展開し、ハンドラの指定が指すモジュールを Node で読み込み、指定の名前の関数があることを見る（関数は呼ばない。読み込みに環境変数が要るときの扱いは 2-6-d と同じ） |
| 3-6 | zip の中身 — サーバー関数だけ（D-4） | zip に入るのはサーバー関数の出力だけである。OpenNext が出力するほかの関数（画像最適化・revalidation・warmer など）、静的アセット、キャッシュの出力を含めない。検査は、zip の**ファイルの**エントリの集合が、サーバー関数のディレクトリの下のファイルの集合と一致することを見る。`python3 -m zipfile -c` はディレクトリのエントリ（名前が `/` で終わるもの）も入れるため、ディレクトリのエントリは比較から除く。ディレクトリのエントリがあること自体は不合格にしない（**仕様工程の定め**） |
| 3-7 | 静的アセットの出力 | 同じ1回の実行で、OpenNext が静的アセットを出力する。AC-4 はこの出力を読む。zip と静的アセットは**同じ1回のビルド**から出たものでなければならない（ビルドを分けると、ページが参照するハッシュ付きの名前と S3 の中身が食い違う） |
| 3-8 | コミットしないこと | `lambda-artifacts/` の下の生成物と、OpenNext のビルドの出力先は、いずれも `.gitignore` で無視される。検査は `git check-ignore` で実測する（パターンの文字列の一致で見ない）。OpenNext のビルドの出力先を無視する部分は、AC-2-6 の前半で入れる（AC-2-6-a。人間が 2026-12-03 に決定） |
| 3-9 | Terraform との受け渡し | zip のパスを `infra/terraform` の BFF・SSR Lambda の成果物の変数に与えて使う（`infra-terraform.md` D-13）。Terraform の中でビルドしない（同 AC-4-5）。本仕様のために `infra/terraform` を変えない |
| 3-10 | 大きさ | zip は、Terraform が成果物を直接アップロードする経路の Lambda の上限と、展開後の大きさの上限（アップロードの経路に関係なく掛かる）の両方（いずれも AWS のクォータ）に収まる。収まらないときは、停止して人間へ上げる。S3 を経由したアップロードへ切り替える、依存を手で削る、などで通さない（Terraform の変更と依存の判断を伴うため） |
| 3-11 | devcontainer で走ること | ターゲットは devcontainer の中で成功する。ビルドが devcontainer の allowlist に無い宛先への通信を要して失敗するときは、allowlist や `.devcontainer/Dockerfile` を変えて解決せず、停止して人間へ上げる（P-11） |
| 3-12 | ビルド後の検査の結果を変えないこと | `make build-lambda-bff-ssr` を実行した後の作業ツリーでも、`make lint-web`・`make test-web`・`make scan-secrets` の合否が実行前と変わらない。① lint と型検査がビルドの出力を検査の対象に取るときは、除外を足してよい（**人間**が 2026-12-03 に AskUserQuestion の明示選択で承認。main セッション経由で受領。reviewer 往復2 が、検査の除外は人間の承認を要すると指摘したことによる）。除外は、OpenNext のビルドの出力先のディレクトリ（`.gitignore` で無視されるもの＝3-8）を、既存の除外（`.next` など Next.js の生成物）と同じ形で足すことに限る。ソースを除外の範囲に含めない。既存の除外を広げない。ルールを無効にしない。これ以外の形の除外が要るときは、停止して人間へ上げる。**除外を入れる時期**: AC-2-6 の前半で、tester が Red を確かめ、implementer が Green にする順で入れ、OpenNext のビルドを最初に走らせる前に終える（AC-2-6-a。後半の AC-3 を待たない。人間が 2026-12-03 に決定）。退けた選択肢: 除外を認めず、ビルドの出力が検査の対象に入るときは停止して人間へ上げる。② **`make scan-secrets` が落ちるときは、`.gitleaks.toml` を変えず、停止して人間へ上げる**（P-10。許可値は人間の決定で固定されている） |
| 3-13 | 既存の fixture を壊さないこと | `make test-scripts` が引き続き成功する（Go の `build-lambda-*` を Makefile の内容から検出する fixture が、新しいターゲットを Go のターゲットとして拾わない） |
| 3-14 | `make verify`・CI に入れないこと（D-9） | ① `build-lambda-bff-ssr` を `verify`・`test`・`lint` とその下のどのターゲットの依存にも入れない。`verify`・`test`・`lint` の前提ターゲットの並びは、本仕様の実装の前後で変わらない（`make -n` 等で読む）。② `.github/workflows/` のどのワークフローも `build-lambda-bff-ssr` を呼ばない。③ AC-3 を検査するスクリプトを書くときは、単体で実行するもの（例: `bash .github/scripts/<名前>.sh`）とし、Makefile のどのターゲットからも、`.github/workflows/` のどのワークフローからも呼ばない（**仕様工程の定め**。D-9 が退けた (b)・(c) の形にしないため）。tester はそのスクリプトを直接実行して Red を確かめ、implementer とデプロイの前の人は同じスクリプトで Green を確かめる。④ 上の①〜③の帰結は AC-7-6 が持つ |

### AC-4. 静的アセットを S3 へ載せる make ターゲット（D-5・D-6・D-11・D-12）

| # | 条件 | 期待 |
|---|---|---|
| 4-1 | ターゲットの存在と説明 | `Makefile` に `.PHONY` のターゲット `sync-static-assets` があり、`## ` の説明を持つ。説明は、人が自分の資格情報で、devcontainer の外で実行するものであることを示す（D-6・D-12） |
| 4-2 | バケット名の受け取り | バケット名を make の変数 `STATIC_ASSETS_BUCKET` で受ける（D-6）。空のとき・与えられないときは、`aws` を呼ぶ前に、何が足りないかをログに出して非 0 で終わる。バケット名の実値を Makefile・`docs/`・コミットに書かない（P-5） |
| 4-3 | 載せる対象とキー | AC-3-7 の静的アセットの出力のうち、CloudFront が S3 へ振り分けるパスの下に当たるものだけを載せる。S3 のオブジェクトのキーは、ブラウザが要求するパスから先頭の `/` を除いたものに一致させる（振り分けのパスの持ち主は構成側＝P-4）。静的アセットの出力が無いときは、先に `build-lambda-bff-ssr` が要ることをログに出して非 0 で終わる。ビルドを暗黙に走らせない |
| 4-4 | 手段 | 載せる手段は `aws s3 sync` とする（D-5）。`aws cloudfront create-invalidation` を呼ばない（D-5） |
| 4-5 | 資格情報 | ターゲットは資格情報を持たない。アクセスキー・プロファイル名・ロールの ARN を Makefile に書かず、既定値も置かない。実行する人の環境の資格情報で呼ばれる（`docs/rules/security.md`） |
| 4-6 | CI に入れないこと（D-5） | `.github/workflows/` のどのワークフローも、`sync-static-assets` と `aws s3` を呼ばない。**本仕様のためにデプロイロールのポリシー（`infra-terraform.md` D-15・AC-7-8）を変えない。** デプロイロールは既に S3 への書き込みと CloudFront の無効化を許しており、CI 化しないことの歯止めがワークフローの不在だけであること（限界）は AC-7-10 が持つ |
| 4-7 | `make verify` に入れないこと | `sync-static-assets` を `verify`・`test`・`lint` とその下のどのターゲットの依存にも入れない（P-12。AWS を呼ぶため）。AC-4 を検査するスクリプトの扱いは AC-3-14 ③と同じとする（**仕様工程の定め**） |
| 4-8 | 消さないこと・キャッシュの指示を付けないこと（D-11 ①③） | レシピの `aws s3 sync` に **`--delete` を付けない**。**`--cache-control` を付けない**（`Cache-Control` を指示しない）。検査はレシピの字面を読む |
| 4-9 | 順序と手順書（D-11 ②・D-5） | 静的アセットを `terraform apply` より先に載せる順序は D-11 ②が持つ。ターゲットは `terraform` を呼ばず、Terraform を呼ぶどのターゲットも `sync-static-assets` を呼ばない（順序を make で結び付けない）。手順書の置き場所と中身は #189 が持ち（D-5）、その手順書は D-11 ②の順序に従う。本仕様は手順書を持たない |
| 4-10 | `aws` CLI が無いとき（D-12 の帰結） | 実行環境に `aws` コマンドが無いときは、`aws` CLI が要ること・このターゲットは devcontainer の外で人が実行するものであることをログに出して非 0 で終わる。黙って成功しない（ここまで**仕様工程の定め**）。`.devcontainer/` を変えて `aws` CLI を入れない（D-12。人間の決定） |
| 4-11 | 前提の検査の順序（**仕様工程の定め**） | 前提の検査は、4-2（`STATIC_ASSETS_BUCKET`）→ 4-3（静的アセットの出力）→ 4-10（`aws` コマンド）の順に行い、最初に満たされなかったものだけをログに出して非 0 で終わる。いずれの検査も、`aws` を呼ぶ前に行う。帰結として、devcontainer の中（`aws` が無い）でも 4-2・4-3 の失敗は検査できる |

### AC-5. 参照先の差し替えと AC-4-6 の例外（D-1・D-8）

| # | 条件 | 期待 |
|---|---|---|
| 5-1 | `infra-terraform.md` | 非スコープの「OpenNext の導入・ビルド / デプロイ設定」の行と、参考文献の `web-app-scaffold.md` の行が、本仕様を指す |
| 5-2 | `web-app-scaffold.md` | 非スコープの「OpenNext の導入・ビルド / デプロイ設定」の行と、AC-9 の表の同じ行が、「Terraform の Issue」ではなく本仕様を指す |
| 5-3 | D-13 を改めないこと | `infra-terraform.md` D-13 の行の字面を変えない |
| 5-4 | `web-app-scaffold.md` AC-4-6 の例外（D-8） | `web-app-scaffold.md` AC-4-6 に、`build-lambda-bff-ssr` と `sync-static-assets` の2つが例外であること、その理由、例外がこの2つに限ること、`docs/rules/commands.md` の表に載せないこと、`verify`・`test`・`lint` の依存関係を変えないことが書かれ、本仕様を参照する。同仕様の「人間が確定した決定」の表に、2026-12-02 の決定の行がある。**AC-4-6 の元の要求（ほかの web 向けの make ターゲットを増やさない）は緩めない** |
| 5-5 | `docs/rules/` を変えないこと | `docs/rules/commands.md` を含め、`docs/rules/` を本仕様のために変えない |

### AC-6. 作ってはならないもの

| # | 内容 |
|---|---|
| 6-1 | デプロイ用の GitHub Actions のワークフロー（D-5） |
| 6-2 | 本仕様のためのデプロイロールのポリシーの変更（D-5・`infra-terraform.md` D-15。帰結は AC-7-10） |
| 6-3 | CloudFront のキャッシュの無効化を行う手段（D-5） |
| 6-4 | 画像最適化・revalidation・warmer の Lambda と、キャッシュ・タグ・キューのための S3 バケット・DynamoDB テーブル・SQS キュー（D-4） |
| 6-5 | Terraform の中でのビルド（`null_resource`・`local-exec`・`archive_file`。`infra-terraform.md` AC-4-5） |
| 6-6 | SST の導入 |
| 6-7 | `.devcontainer/` と `.gitleaks.toml` の変更（AC-3-11・AC-3-12・D-12） |
| 6-8 | 本仕様のための ADR（D-10） |
| 6-9 | `build-lambda-bff-ssr`・`sync-static-assets` を `make verify`・CI から呼ぶ経路（D-9・D-5） |

### AC-7. 機械検査の範囲と限界

| # | 内容 |
|---|---|
| 7-1 | **zip が Lambda の上で、CloudFront の OAC の署名つきの要求を受けて動くことは、デプロイするまで確かめられない。** AC-2-6 のローカルの呼び出しは、イベントの形を模したものであり、実際の Function URL・CloudFront を経た要求と同じとは限らない |
| 7-2 | **`sync-static-assets` が正しいバケット・正しいキーへ載せたことは、機械検査しない**（AWS を要するため。P-12）。検査できるのは、Makefile のレシピの形と、前提が欠けたときに失敗すること（AC-4-2・4-3・4-10・4-11）までである |
| 7-3 | **zip を差し替えたときに `terraform apply` が関数のコードを更新するかは、本仕様の外にある。** `infra/terraform` の全 Lambda は、成果物の変化を検知する手段（`source_code_hash` 等）を持たない。この件は別の task Issue で扱う（D-14）。本仕様は Terraform を変えない |
| 7-4 | **`apps/web/public/` に置いたファイルは配信されない。** CloudFront が S3 へ振り分けるのは静的アセットのパスの下だけであり（P-4）、D-4 の構成のサーバー関数が `public/` のファイルを返すかは確かめていない。`public/` にファイルを置く変更は、振り分けか D-4 の見直しを伴う |
| 7-5 | **版の厳密な固定（AC-1-2）は、検査を書けば機械検査できるが、版の値が妥当かは検査しない。** `package-lock.json` を更新したときに依存が何に入れ替わったかを意味的に評価しない（`web-app-scaffold.md` AC-10-3 と同型） |
| 7-6 | **CI はビルドの破損に気づけない**（D-9）。`build-lambda-bff-ssr` も、AC-3 を検査するスクリプトも、`make verify`・CI から呼ばれない（AC-3-14）。`apps/web` の変更や `@opennextjs/aws`・`next` の版の更新で OpenNext のビルドや zip の形が壊れても、`make verify` と CI は緑のままである。壊れたことに気づくのは、人が `make build-lambda-bff-ssr` と検査のスクリプトを走らせたとき（実装工程・デプロイの前）である。**この限界は本ターゲットに固有ではない。** Go の `build-lambda-*` のうち2本は `make test-scripts` の fixture が実際に呼んでいるが、`build-lambda-demo-data-reset` を呼ぶ fixture は無く、そのターゲットが作る zip の形の破損に気づく検査が `make verify`・CI に無い点で同じである（P-7） |
| 7-7 | **ISR と再検証は使えない。事前描画された出力が返ることは、AC-2-6 が実装工程の最初に1回確かめるだけである**（D-4・D-10）。D-10 の「ISR・SSG が使えない」は、次の2つを分けて読む（**仕様工程の定め**）。① **再生成** —— ISR、`revalidate`・タグ・パスによる再検証（事前描画の出力をあとから作り直すこと）。D-4 がインクリメンタルキャッシュ・タグキャッシュ・キューを無効にし、revalidation の関数を配置しないため、**使えない（確定）**。これらの機能を使う変更は D-4 の見直しを伴う（AC-2-5）。② **事前描画された出力の配信**（SSG のページ・ルートを、ビルドの出力のとおりに返すこと）。OpenNext の設定検査はこの構成に「ISR and SSG will not work」と警告するが、**使えないとは決まっておらず、保証もされない**。返るかは AC-2-6 が確かめ、返らなければ停止する（AC-2-6-g）。②について残る限界: (a) `make verify`・CI は AC-2-6 を繰り返さない（7-6）。後の変更や版の更新で返らなくなっても、機械検査では気づけない。(b) 目録に (i)・(ii) のルートが新たに加わっても、機械は気づけない。担保は AC-2-6-i の規律に留まる。(c) AC-2-6-e (iii) の Next.js の内部のルートは、直接の要求で判定しない。それらが本来の経路（例: エラーのとき）で正しく返るかは、デプロイするまで確かめられない（7-1）。(d) 目録に HTML のページが無い間は、事前描画された HTML のページが返るかは確かめられていない。(c)・(d) の限界を残したまま進めることは、2026-12-03 に人間が受け入れた（D-4 の再決定）。(d) が解けるのは、目録に (i) のページが加わり、AC-2-6-i の確かめ直しが行われたときである |
| 7-8 | **静的アセットを `terraform apply` より先に載せる順序（D-11 ②）は機械検査しない。** make のターゲットは順序を結び付けず（AC-4-9）、担保は手順書（#189）と、それに従う人の手に留まる。順序を誤ると、デプロイの直後に新しいページが参照するアセットが S3 に無い時間が生じうる |
| 7-9 | **S3 のオブジェクトは版を重ねるたびに増え続ける**（D-11 ①。`--delete` を付けないため）。古いオブジェクトを消す手段を本仕様は持たない |
| 7-10 | **技術的には、CI のデプロイロールでも静的アセットのバケットへの書き込みと CloudFront の無効化ができる。D-5（CI 化しない・無効化しない）の歯止めは、それを行うワークフローが無いこと（AC-4-6・AC-6-1・AC-6-3）だけである。** デプロイロールのポリシー（持ち主は `infra-terraform.md` D-15・AC-7-8 と `infra/terraform/iam_github_oidc.tf`）は S3 と CloudFront をサービス単位で許しており、本仕様はそれを変えない（AC-4-6・AC-6-2）。ワークフローを足す変更は、権限の面では止まらない。担保は AC-4-6 の検査と差分レビューに留まる |
| 7-11 | **`sync-static-assets` が載せるパス（Makefile が持つ）と、CloudFront が S3 へ振り分けるパス（`infra/terraform` の構成が持つ。P-4）が食い違っても、機械検査では気づけない。** 本仕様は両者を突き合わせる検査を持たない。どちらかを変える変更では、他方を同じ変更で確かめる。担保は差分レビューに留まる。食い違うと、載せたアセットが配信されない、または配信されるべきアセットが S3 に無い |

### AC-8. README の同期（D-13）

**構成が変わっていない時点で README を書き換えると README が虚偽になる**（`web-app-scaffold.md` AC-7 と同じ扱い）。本仕様の `docs:` コミットでは README を編集しない。

| # | 条件 | 期待 |
|---|---|---|
| 8-1 | 同期の時期 | 8-2・8-3 の変更は、`apps/web/package.json` に `@opennextjs/aws` を足す**実装コミットと同じコミット**で行う。それより前のコミット（`docs:`・`test:`）で README の表を変えない |
| 8-2 | `@opennextjs/aws` の行 | README の「バージョンと固定箇所」の表に `@opennextjs/aws` の行が1つある。バージョンの列は、同じコミットの `apps/web/package.json` の `devDependencies` の `@opennextjs/aws` の値と一致する。固定箇所の列は `apps/web/package.json` / `apps/web/package-lock.json` である（既存の Next.js の行と同じ形） |
| 8-3 | Next.js の行（D-13 の 2026-12-03 追記） | 同じコミットで、README の表の Next.js の行のバージョンの列を、そのコミットの `apps/web/package.json` の `next` の指定（範囲指定であれば `package-lock.json` が確定させた実体を併記する。既存の TypeScript の行と同じ形）に一致させる。固定箇所の列は変えない |
| 8-4 | 以後の同期 | `@opennextjs/aws` または `next` の版を上げるコミットは、README の表の該当行を同じコミットで現況へ改める（AC-1-5） |
| 8-5 | 版の値を本仕様へ写さない | 8-2・8-3 の版の値を本仕様と `docs/` に書かない。突き合わせの正は `package.json` / `package-lock.json` である |

---

## 論点と選択肢の記録（旧 Q-1・旧 U-1〜旧 U-6）

起草時に人間の決定を待つとした論点である。**すべて 2026-12-02 に人間が AskUserQuestion の明示選択で、仕様工程の推奨案で決めた**（main セッション経由で受領）。決定の本文と退けた選択肢は D-7〜D-13 が持つ。ここには論点の問いの要旨だけを残す。

| 旧番号 | 問い（要旨） | 選ばれた選択肢 | 決定の本文 |
|---|---|---|---|
| 旧 Q-1 | Function URL から呼ばれる BFF・SSR Lambda の、OpenNext のラッパーと変換器をどうするか（D-1〜D-5 に含まれない技術選定） | (b) 既定と同じ組み合わせを設定に明示する | D-7 |
| 旧 U-1 | `web-app-scaffold.md` AC-4-6（web 向けの make ターゲットを増やさない）と、D-2・D-5 の make ターゲットの関係 | (b) AC-4-6 を改め、2つを例外として足す | D-8 |
| 旧 U-2 | `build-lambda-bff-ssr` を `make verify` に組み込むか | (a) 入れない | D-9 |
| 旧 U-3 | D-4・D-5 について ADR を起こすか | (a) 起こさない | D-10 |
| 旧 U-4 | 静的アセットを載せる細部（古いオブジェクトを消すか・`terraform apply` との順序・`Cache-Control`） | 消さない・先に載せる・付けない | D-11 |
| 旧 U-5 | `sync-static-assets` の実行環境 | (a) 人が devcontainer の外で実行する | D-12 |
| 旧 U-6 | README の「バージョンと固定箇所」の表に `@opennextjs/aws` の行を足すか | (a) 足す（実装コミットと同時） | D-13 |

起草の後、2026-12-03 に生じた論点（D-13 の追記・D-14・AC-2-6 を保つこと、reviewer 往復2 の2点＝改訂後の AC-2-6 の対象と判定を受け入れるか・AC-3-12 ① の除外を認めるか、reviewer 往復3 の2点＝AC-2-6-a で版を一致させる手段・AC-3-8 の一部と AC-3-12 ① を入れる工程）も、同日に人間が AskUserQuestion の明示選択で決めた。決定の本文は D-4・D-13・D-14・AC-2-6-a・AC-3-8・AC-3-12 ① が持つ。

**人間の決定を待つ論点は残っていない。** 実装工程で新たな判断（AC-1-4・1-6・2-2・2-6-a・2-6-b・2-6-d・2-6-f・2-6-g・3-10・3-11・3-12 ①②の停止条件を含む）が生じたら、推測で埋めず停止して人間へ上げる。

---

## 参考文献

- `docs/adr/0013-aws-native-hosting-over-vercel.md`: OpenNext（AWS 向け）の採用、SST の導入の判断を実装時に委ねたこと（P-1・非スコープ）
- `docs/adr/0003-lambda-function-url-iam-auth.md` / `docs/adr/0014-execution-role-over-vercel-oidc.md`: Function URL の IAM 認証と OAC の署名（P-4・D-7）
- `docs/adr/0025-reference-model-with-infra-in-exclusion-axis.md`: 正解は `docs/` にあり、Issue に仕様を書き写さない
- `docs/specs/infra-terraform.md`: 成果物のパスを変数で受け取ること・Terraform の中でビルドしないこと（D-13・AC-4-5）、Node のランタイム（D-16・AC-4-7）、CloudFront の振り分けと S3 の保護（AC-4-1〜4-3）、デプロイロールの限定列挙（D-15・AC-7-8）、Go の成果物の Makefile ターゲット（AC-9-3〜9-5・AC-9-9）、timeout（AC-4-10）
- `docs/specs/web-app-scaffold.md`: `package-lock.json` のコミット（AC-2-3）、clone 直後の決定性（AC-6-1）、README の同期を実装コミットと同時に行うこと（AC-7）、依存の最小化（AC-8-4）、gitleaks の除外の固定（AC-8-3・AC-11・AC-12）、make ターゲットを増やさないことと本仕様の例外（AC-4-6。D-8）、npm の取得が devcontainer で成立するかが未実測であること（P-3）
- `docs/rules/cost-guardrails.md`: BFF・SSR Lambda の予約同時実行数（本仕様は変えない）
- `docs/rules/security.md`: 長期の認証情報を置かない・実値を書かない（AC-4-2・AC-4-5）
- `docs/rules/commands.md`: `make verify` の中身（AC-3-14・AC-4-7）。本仕様のターゲットを表に載せない（D-8）
- `.github/scripts/test-makefile-lambda-package.sh`: Go の `build-lambda-*` のうち、ドメイン API 側と CloudFront 遮断 Lambda 側の2本を `make test-scripts` で実際に呼ぶ fixture（P-7・D-9・AC-7-6）
- `infra/terraform/iam_github_oidc.tf`: デプロイロールのポリシー（AC-7-10）
- `apps/web/src/app/layout.tsx`: ルートの layout（「改訂の記録」）
