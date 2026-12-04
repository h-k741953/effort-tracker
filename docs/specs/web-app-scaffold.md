# apps/web のスキャフォールドとハーネスの SKIP 解消

Issue #9 の仕様。**`apps/web` を最小構成で立ち上げ、`make lint-web` / `make test-web` が「SKIP」ではなく実際に走る状態にする。**

**画面は作らない。** 画面/UI の受け入れ条件は `docs/specs/work-month-screen-ui.md` ほかに既にあり、本仕様はそれらの実装を含まない。本仕様が定めるのは**足場（scaffold）とハーネスの有効化**の受け入れ条件である。

## 人間が確定した決定

**以下は人間の決定であり、AI の仮置きではない。実装・レビュー工程で再検討しない。** 詳細は各項へ。

| 決定日 | 論点 | 決定 | 本文 |
|---|---|---|---|
| 2026-08-14 | レート制限のパラメータ | **案1** — `src/lib/rate-limit.ts` を本 Issue から**外す**。a〜e は最初の Route Handler を作る Issue でセットで決める | U-1 / AC-8-5 / AC-9 |
| 2026-08-14 | コンポーネントの配置先 | **承認** — `apps/web/src/components/`。`ui_kits/` は採らない。本 Issue では位置を決めるだけでコンポーネントは作らない | AC-1-5 |
| 2026-08-14 | 対象が無い場合の扱い | **承認** — `test-web` / `lint-web` は対象が無ければ SKIP ではなく**失敗**。`lint-tf`（infra）の SKIP は据え置く | AC-4-2 / AC-4-5 |
| 2026-08-17 | Vitest テストの Red を誰が確認したか（AC-3-4 の逸脱の扱い） | **案(a)** — reviewer が実測したミューテーションの Red 証跡を記録して閉じる。**コード・履歴には触れない（`test:` / `feat:` への分割と force-push は行わない）。** AC-3-4 の本文は緩めない | AC-3-7 |
| 2026-08-17 | `apps/web/.next` の生成物で `make scan-secrets` が落ちる件（AC-8-3 の停止条件が作動） | **承認** — `.gitleaks.toml` を新設し、allowlist を **`apps/web/.next/` のパスに限定**して導入する。**`[extend] useDefault = true` を必ず入れる。** ビルド成果物一般・ワイルドカードへ広げない。**`gitleaks git .`（履歴側）は無変更** | AC-11 |
| 2026-08-18 | `paths` の値を書き換えるだけで除外を広げられる件（C-3。AC-12 初版が値の**型**しか縛っていなかった） | **案(a)** — **`paths` の許可値を既定形の文字列 `^apps/web/\.next/` に完全一致で固定する。** 「`\|` を禁じる」等の**禁止パターンの列挙で塞がない**（同型の委譲の3度目になる）。許可する文字列を1つに固定する側で書く | AC-12-2-d / 12-2-d-1 |
| 2026-08-18 | **重複キー行**（同じキーを2行書く形）が構造検査を素通りする件（Info-3。「ちょうど1つ」が**何を数えるか**を決めていなかった） | **承認** — **「ちょうど1つ」を「キーの出現回数がちょうど1」と定義する**（0 も 2 以上も違反）。対象は `paths` と `useDefault` の**両方**。重複の**形を列挙して禁じない**。合否は**構造検査の単体呼び出しで測り**、TOML のパースエラーを捕捉の根拠にしない | AC-12-2-i / 12-3-u〜3-z / 12-5-d |
| 2026-10-14 | 画面の言語をどう示すか（Issue #116） | **決定** — 画面の文言は日本語なので、ルートレイアウトの `<html>` 要素で **`lang="ja"`** と示す。**これ以外の判断（文言の言語の検査、部分的な言語指定、多言語化）は本決定に含まない** | AC-13 |
| 2026-10-15 | AC-13 の対象「`RootLayout` が返す `<html>`」が「返す」と「本体の中にある」の2通りに読める件（PR #118 I-1） | **案A** — **「返す」に寄せる。** `RootLayout` の中の入れ子の関数だけが `<html>` を返し、`RootLayout` 自身は `<html>` を返さない形を**不合格**にする。合格の書き方（`"ja"` / `'ja'` / `{"ja"}`）・spread 禁止・`ja-JP` 不合格・AC-13 の置き場所は変えない | AC-13-1-a / 13-3-ab〜3-ai / 13-L7 |
| 2026-10-15 | AC-13-1-a (i)（変数・他の要素/フラグメントの子・条件式・論理式を経た形を「返す」とみなさない）は、案A の字面より一歩厳しい側の派生ではないか（PR #118 往復2 I-2） | **保つ** — 1-a (i) を緩めない。(i) は AI の派生ではなく人間の決定として扱う | AC-13-1-a (i) / 13-3-ad / 3-ae |
| 2026-10-15 | 判定の残る抜け — クラスの static ブロック内の `return` と、`as` / `satisfies` / `!` を経て返す形の扱い（static ブロックは PR #118 往復3 I-1、`as` / `satisfies` / `!` は PR #118 往復2 I-1 の指摘） | **static ブロック: 判定を変えず、限界として 13-L8 に書く**（実ファイルでは `make lint-web` が落とす）。**`as` / `satisfies` / `!`: 1-a (i) の「返す」に当たらない形として不合格にし、期待値表に 3-aj を足す** | AC-13-1-a (i) / 13-2-b / 13-3-aj / 13-L8 |
| 2026-10-16 | `bff-wiring.md` D 節「9-4 の検知への対処」（Issue #54）が除外すると決めた `lambda-client.test.ts` の 2-j の期待値の Signature を、除外を `.next` に限る AC-11・許可集合を固定する AC-12 とどう両立させるか | **人間の明示選択** — **案(B)**: 決定を AC-11-11 の1か所にまとめ、11-3・11-5 からは「11-11 を除く」と参照させる。形は AC-12-2-k が完全一致で固定し、限界は 12-L8 が持つ。許可集合に足すのは `generic-api-key` のルール側 allowlist の1件だけで、**それ以外の記述は今までどおり不合格**。**採らなかった案**: (A) 11-3・11-3 (e)・11-5 にそれぞれ注記する／(C) AC-11 の現行条文に合う形を探す／2-j を外す・差し替える／ソース中の `gitleaks:allow` | AC-11-11 / AC-12-2-k / 12-L8 |
| 2026-12-02 | AC-4-6（web 向けの make ターゲットを増やさない）と、`docs/specs/bff-ssr-artifact-and-static-assets.md`（#188）が足す2つの make ターゲットの関係 | **人間の明示選択** — **AC-4-6 を改め、`build-lambda-bff-ssr` と `sync-static-assets` の2つを理由つきの例外として明記する**（要求を緩める方向の改訂を人間が承認した）。例外はこの2つに限る。`docs/rules/commands.md` の表に載せない。`verify` / `test` / `lint` の依存関係は変えない。**採らなかった案**: (a) AC-4-6 は本 Issue の検査ターゲットについての定めであり、2つは対象の外と読む旨を注記する／(c) AC-4-6 を保ち、#188 の make ターゲットを見直す | AC-4-6（決定の本文は同仕様 D-8） |
| 2026-12-04 | OpenNext のビルドの出力先 `apps/web/.open-next/` が作業ツリーに残ると `make scan-secrets` が落ちる件（`docs/specs/bff-ssr-artifact-and-static-assets.md`（#188・#192）AC-3-12 ② の停止条件が作動。検知はすべて `.open-next` の下） | **人間の明示選択** — **`.gitleaks.toml` の除外に `^apps/web/\.open-next/` を、既存の `^apps/web/\.next/` と同じ形で足す。** 除外の拡張はこの1つに限る。限界（ビルドに埋め込まれた本物の秘密も見逃す）は `.next` と同じ。**採らなかった案**: 除外せず、ビルドの出力を消してから流す／今は決めない | AC-11-12 / AC-12-2-d-1 / 12-3 の追加ベクタ（2026-12-04）/ 11-L7（決定の本文は同仕様 D-16） |

## なぜ仕様を起こすか

Issue #9 の本文は「この Issue は `docs/specs/` に対応する仕様を持たない」と述べるが、**その記述は Issue 側の申告であって、仕様の要否の決定ではない**（ADR 0004: 正解は常に `docs/`）。本仕様を起こすのは次の理由による。

1. **`apps/` を変更する。** SDD は「`docs/specs/` に仕様書がない機能は実装しない」と定め、例外は PR の `no-spec` ラベル（`docs/rules/development-process.md`）。本 Issue は `apps/web` の新設に加え、**Makefile・CI・`docs/harness/verification-loop.md`・README を同時に書き換える**。受け入れ条件が無いと、何をもって完了かをテストに落とせない
2. **ハーネス側の仕様には前例がある。** `docs/specs/skills.md` / `orchestrator-entry-hook.md` / `issue-command.md` / `devcontainer-go-module-policy.md` / `security-rules.md` / `notation-rules.md` はいずれも画面ではなくハーネス・インフラの仕様である。SDD は画面に限定されていない
3. **ADR 0007 §5 が「設定は #9 の範囲とする」と明示的に委譲している**（Vitest）。委譲された決定の置き場所が要る
4. **SKIP を外すことはハーネスの検査対象を変える操作である。** 「対象が無いとき SKIP するのか失敗するのか」は verification-loop の中核の論点であり、記録なしに変えない

---

## スコープ

- `apps/web` の最小スキャフォールド（Next.js App Router + TypeScript + Tailwind CSS）
- `package.json` の scripts 契約（Makefile が呼ぶもの）
- テスト基盤 Vitest の導入（ADR 0007 §5 が本 Issue へ委譲したもの）
- ハーネスの SKIP 解消（Makefile / `ci.yml` / `docs/harness/verification-loop.md` / README）
- **レート制限（U-1）の扱いの固定** — 2026-08-14 に人間が**案1**（本 Issue から外す）を決定。本 Issue が持つのは「外した」ことと「次にどこで決めるか」の記録だけであり、レート制限の実装は含まない
- **ルートレイアウトの `<html>` が示す画面の言語（Issue #116）** — 2026-10-14 の人間の決定により `lang="ja"` とする（AC-13）。足場が描く `<html>` 要素の属性1つに限り、画面の文言は扱わない

### 非スコープ

- **`src/lib/lambda-client.ts`（SigV4 署名）** — 呼び出す Lambda が存在してから（ADR 0003 / 0014）
- **エンドユーザー認証の実装**（Cognito トークンの BFF 終端・検証）— ADR 0016、認証基盤の Terraform の後
- **画面・コンポーネントの実装** — `docs/specs/*-ui.md` は揃っているが本 Issue では着手しない
- **OpenNext の導入・ビルド / デプロイ設定** — ADR 0013、`docs/specs/bff-ssr-artifact-and-static-assets.md`（#188）
- **Claude Design / DesignSync の同期運用** — ADR 0015。本仕様が決めるのは配置先だけ（AC-1-5）
- **`src/lib/rate-limit.ts`（Route Handler のレート制限）** — 2026-08-14 の決定（U-1 / 案1）により本 Issue から外した。**スタブ・TODO・既定値の仮置きも置かない**（AC-8-5）
- **Route Handler（`src/app/api/**`）の実装** — 本 Issue では着手しない。着手条件はレート制限のパラメータ（U-1 の a〜e）がセットで決まっていることであり、**2026-08-14 時点では未決だった。現況（2026-09-01）: Issue #52 で人間がセットで決定し、値は `docs/specs/bff-auth-termination.md` AC-11 が持つ**（AC-9）。**本 Issue の非スコープであることは変わらない**
- **Node.js の版の変更** — 24 に固定済み（P-2）
- **`.devcontainer/` の変更**（allowlist / Dockerfile）— `docs/specs/devcontainer-go-module-policy.md` の非スコープであり、必要になったら人間の決定が要る（P-3）

---

## 前提（P）

### P-1. ハーネスの現況（実測 2026-08-14）

| 場所 | 現況 |
|---|---|
| `Makefile` `test-web` / `lint-web` | `apps/web/package.json` が無ければ `SKIP: ...（Next.js 未スキャフォールド）` を出して素通りする |
| `Makefile` `lint-web` の実体 | `cd apps/web && npm run lint && npx tsc --noEmit` |
| `Makefile` `test-web` の実体 | `cd apps/web && npm test` |
| `.github/workflows/ci.yml` `web` ジョブ | `name: Web (lint / test)`。`apps/web/package.json` があれば `npm ci`、無ければ SKIP を echo する分岐を持つ |
| `docs/harness/verification-loop.md` | 「未スキャフォールドのレイヤーは『SKIP』を明示する」節が `apps/web` と `infra/terraform` を挙げ、`test-web` の SKIP 出力を例示している |
| `README.md` | 「Web（`apps/web`）| 未スキャフォールド」（現況表）、「Next.js / TypeScript | 未定」（版の表）、SKIP の例示に `test-web` を使用 |

**`lint-web` / `test-web` が呼ぶコマンドは Makefile 側が既に確定している。** 本仕様はこの呼び出しを変えず、`apps/web` 側をそれに合わせる（AC-2）。

### P-2. Node.js の版は 24 で固定済み

`.devcontainer/Dockerfile`（`FROM node:24`）と `.github/workflows/ci.yml`（`node-version: 24`）の2箇所で固定され、README の「バージョンと固定箇所」表に載っている。**片方だけ上げると「ローカルで通るが CI で落ちる」が起きる**（`docs/rules/commands.md`）。本仕様は版を変えない。

### P-3. devcontainer 内で npm の依存取得が成立するかは未実測

`.devcontainer/init-firewall.sh` は `registry.npmjs.org` を allowlist に持つが、**追加されるのは起動時に `dig` が返した A レコードだけ**である。この方式は Go モジュールで実際に破綻しており（`docs/specs/devcontainer-go-module-policy.md` P-2）、同仕様 AC-10-6 は npm 等の Go 以外のエコシステムを対象外と定めており、実行時取得をめぐる同種の問題が npm 側で起きても当該検査は検出しない。

- **npm の取得が devcontainer 内で成立するかは、本仕様の時点で未実測である**（Go と違い `registry.npmjs.org` は複数 A レコードを返しうるため、同じ結論になるとは限らない）
- **成立しなかった場合、allowlist や `.devcontainer/Dockerfile` を変更して解決してはならない。** それは `devcontainer-go-module-policy.md` の非スコープであり、**人間の決定**が要る（同 AC-2）。実装工程は停止して人間へ上げる

### P-4. `.gitignore` は Node/Next.js 節を既に持つ

`node_modules/` `.next/` `out/` `build/` `dist/` `*.tsbuildinfo` `next-env.d.ts` `coverage/` などが登録済み。**`package-lock.json` は無視されていない**（コミットできる）。**`next-env.d.ts` は無視されている**ため、clone 直後の作業ツリーには存在しない（AC-6-2 の前提）。

### P-5. ADR 0007 の Go 向け制約は Web に自動適用されない

ADR 0007 の §1〜§4（testify を採らない / go-cmp のみ許す / モックライブラリを入れない / `check-domain-deps` の強化）は **Go のテストと `services/api/internal/domain` を対象**にした決定である。Web に及ぶのは §5「`apps/web` のテストは Vitest とする。導入はスキャフォールド（#9）の時点で行う。本 ADR は選定のみを決め、設定は #9 の範囲とする」のみ。

**`make check-domain-deps` は Web を検査しない。** Web 側の依存規律に相当する機械検査は存在せず、本仕様でも作らない（AC-10-2 に限界として固定する）。

### P-6. デプロイ形態は OpenNext（ADR 0013）

本 Issue はアダプタを導入しないが、**OpenNext と非互換になる構成を採らない**。具体的には静的エクスポート（`output: 'export'`）を採らない。Route Handler / SSR がサーバー実行を要することは ADR 0013 が「素の S3 + CloudFront」を却下した理由そのものである。

---

## 受け入れ条件（AC）

| AC | 主題 | 主に効く工程 |
|---|---|---|
| AC-1 | スキャフォールドの構成と配置 | implementer・reviewer |
| AC-2 | `package.json` の scripts 契約（Makefile が呼ぶ） | tester・implementer |
| AC-3 | テスト基盤は Vitest。0件で緑にしない | tester・implementer |
| AC-4 | Makefile — SKIP を外し、対象が無ければ失敗させる | tester・implementer |
| AC-5 | CI の `web` ジョブが実際に検査していること | implementer・reviewer |
| AC-6 | clone 直後から決定的に走ること | tester・implementer |
| AC-7 | docs / README の同期（実装コミットと同時） | implementer・reviewer |
| AC-8 | セキュリティ・コスト・依存の最小化 | implementer・reviewer |
| AC-9 | 本 Issue で実装しないものの固定 | reviewer |
| AC-10 | 限界 — 緑が意味しないこと | reviewer |
| AC-11 | **決定済み（2026-08-17。2026-10-16 に例外1件を追加。2026-12-04 に `apps/web/.open-next/` を追加）**: gitleaks の allowlist を `apps/web/.next/` に限定して導入する。**`.next` の外の除外は AC-11-11 の1件と AC-11-12 の1件（`apps/web/.open-next/`）だけを例外とする** | tester・implementer・reviewer |
| AC-12 | `.gitleaks.toml` の**構造をホワイトリスト型で機械検査する**（AC-11 の検査が素通りさせる弱体化を捕捉する） | tester・implementer・reviewer |
| AC-13 | **決定済み（2026-10-14 / Issue #116）**: ルートレイアウトの `<html>` は `lang="ja"` で画面の言語を示す | tester・implementer・reviewer |
| U-1 | **決定済み（2026-08-14 / 案1）**: レート制限は本 Issue から外す。パラメータ a〜e は次 Issue の入力として残す。**引き継ぎは完了した（2026-09-01 / Issue #52）** —— **a〜e の決定値の正解は `docs/specs/bff-auth-termination.md` AC-11 が持つ** | 次 Issue の specifier（引き継ぎ済み） |

### AC-1. スキャフォールドの構成と配置

| # | 要求 |
|---|---|
| 1-1 | アプリの実体を **`apps/web`** に置く（Makefile の `WEB_DIR` と一致させる）。**リポジトリ直下に `package.json` / npm workspaces を作らない。** Makefile は `cd apps/web && npm ...` を呼ぶ（P-1）ため、ルートに寄せるとハーネスの前提が変わる |
| 1-2 | **App Router**（`apps/web/src/app/`）を使う。Pages Router（`pages/`）を併設しない。ADR 0013 / 0016 / 各 UI 仕様が App Router と Route Handler を前提にしている |
| 1-3 | **TypeScript**。`tsconfig.json` の `strict` を `true` にする。`npx tsc --noEmit`（`lint-web` が呼ぶ）で型エラーが赤くなること |
| 1-4 | **Tailwind CSS** を導入し、少なくとも1つのページ（`/`）で実際に適用されていること。ページの中身は最小でよい（画面仕様の実装を始めない。AC-9） |
| 1-5 | **ローカル成果物（コンポーネント）の配置先は `apps/web/src/components/`。2026-08-14 に人間が承認した決定であり、AI の仮置きではない。** ADR 0015 が「`apps/web` スキャフォールド時に別途確定する」として委譲した先が本仕様のこの項であり、**これをもって当該委譲は解消する**（以後 ADR 0015 の「未確定」は本項を指す）。リポジトリ直下の `ui_kits/` は**採らない**（Next の同一デプロイに収める。ADR 0013。`docs/rules/architecture.md` が名指しする `apps/web/src/lib/` と同じ階層規則に揃える）。**本 Issue で決めるのはディレクトリの位置だけで、コンポーネントは作らない**（AC-9） |
| 1-6 | **`apps/web/src/lib/` を用意する。** `lambda-client.ts` の置き場所として `docs/rules/architecture.md` と ADR 0003 / 0014 がパスを名指ししている。**`lambda-client.ts` 自体は本 Issue で作らない**（AC-9） |
| 1-7 | **`apps/web/.gitignore` を新設しない。** ルートの `.gitignore` が Node/Next 節を持つ（P-4）。スキャフォールドツールが生成した場合は削除する（二重管理を作らない） |
| 1-8 | スキャフォールドツールが生成する定型ファイルのうち、**内容が事実に反するものを残さない。** とくに生成 README の「Deploy on Vercel」導線は ADR 0013（Vercel から離脱）と矛盾するため削除するか、AWS ネイティブである旨に置き換える |
| 1-9 | `next.config` で **`output: 'export'`（静的エクスポート）を採らない**（P-6） |

### AC-2. `package.json` の scripts 契約

**Makefile 側のコマンドを変えずに通ること**が要件である（P-1）。

| # | 要求 |
|---|---|
| 2-1 | `apps/web/package.json` の `scripts` に **`lint`** と **`test`** が存在する。`make lint-web` は `npm run lint && npx tsc --noEmit` を、`make test-web` は `npm test` を呼ぶ |
| 2-2 | いずれも **watch せず、非対話で終了する。** 成功で終了コード 0、失敗で非 0 を返す。Vitest の既定（`vitest`）は watch モードで CI がハングするため **`vitest run`** を使う |
| 2-3 | **`package-lock.json` をコミットする。** CI の `web` ジョブは `npm ci` を使う（P-1）ため、lockfile が無いとジョブが落ちる |
| 2-4 | scripts 名を変える場合は **`Makefile` と `.github/workflows/ci.yml` を同時に直す。** 片方だけ変えない（ハーネスの前提が壊れる） |
| 2-5 | `lint` の実体（ESLint 等）は実装工程が選んでよいが、**`--fix` を既定にしない**（検査が自動修正で緑になると、何が違反だったか記録に残らない） |

### AC-3. テスト基盤は Vitest

| # | 要求 |
|---|---|
| 3-1 | テストランナーは **Vitest**（ADR 0007 §5）。Jest を入れない |
| 3-2 | **テストが0件のとき緑にしない。** `passWithNoTests` を有効にしない。0件で成功する設定は、`check-domain-deps` の「検査対象が無い場合は失敗させる」と同じ理由で偽の Green にあたる |
| 3-3 | **意味のあるテストを最低1件置く。** `expect(true).toBe(true)` のような、対象が壊れても落ちないテストを置かない（`docs/harness/verification-loop.md`「Red を踏んでいないテストは、対象が壊れても落ちない可能性を排除できていない」） |
| 3-4 | そのテストが **Red を踏めること**を tester 工程が確認する。実装（またはテスト対象の値）を壊すと落ちることを実測する |
| 3-5 | **アサーション / モックのライブラリを追加しない。** Vitest 標準の `expect` を使う。ADR 0007 の Go 向け制約は Web に自動適用されない（P-5）が、**「入れる」判断も本仕様の範囲外**であり、必要になった Issue で判断する。本 Issue はコンポーネントを作らないため `@testing-library/*` も要らない。**現況: 「必要になった Issue」はコンポーネントを初めて作るデザインシステムの Issue であり、そこで人間が 2026-09-16 に DOM 検証ライブラリの追加を決定した（決定の本文・理由・代替案は `docs/adr/0020-dom-testing-library-for-web-tests.md`。同 ADR は ADR 0007 を置換せず補完する。Issue #53 に効く受け入れ条件は `docs/specs/design-system.md` D-1。追加は同 ADR が挙げた3点に限り、アサーション / モックのライブラリは引き続き追加しない）。その決定は当該 Issue の範囲にのみ及び、本 Issue における追加禁止は緩めない** |
| 3-6 | テスト設定（`vitest.config.ts` 等）は `apps/web` 配下に置く。リポジトリ直下へ出さない |
| 3-7 | **3-4 の例外 — テストランナー自体を導入する Issue に限る。** ランナーが未導入の時点では意味のある Red を踏めないため、tester 工程による確認に代えて、**implementer 以外（reviewer）が独立にミューテーション実測を行い、その証跡を本仕様に記録する**。**「tester が確認できない」は「誰も確認しなくてよい」を意味しない。** 適用条件と本 Issue での実測結果は「AC-3-7」節（下記）に記す |

#### AC-3-7. Red の確認の主体 — 2026-08-17 の決定（案(a)）

**AC-3-4 の本文は変更しない。** 通常の Issue では引き続き「そのテストが Red を踏めることを **tester 工程が**確認する」が有効である。本項が定めるのは、テストランナー自体を導入する Issue に限った例外と、その場合に Red を担保する代替手段である。

| 項目 | 内容 |
|---|---|
| 決定日 | 2026-08-17 |
| 決定者 | 人間（AI の仮置きではない） |
| 採った案 | **案(a)** — reviewer が実測した Red 証跡を記録して閉じる。**コード・履歴には触れない。force-push しない** |
| 採らなかった案 | 案(b) — 履歴を `test:` / `feat:` へ分割し直す（force-push を要する） |
| 記録先 | **本仕様**（PR コメント・Issue コメントで終わらせない。ADR 0004） |

##### 何が起きたか（逸脱の事実。無かったことにしない）

| 項目 | 実測 |
|---|---|
| 対象 | 本 Issue の唯一の Vitest テスト `apps/web/src/next.config.test.ts` |
| 実際の混入先 | **`feat:` コミット `15dc5e6`**（`test:` コミットではない） |
| `test:` コミット `944e231` の中身 | シェル fixture 2本のみ（`.github/scripts/test-makefile-web.sh` / `.github/scripts/test-apps-web-contract.sh`） |
| 帰結 | **AC-3-4 が要求する「tester 工程が Red を確認する」が満たされていない。** `docs/rules/commit-convention.md`「仕様 → テスト → 実装の順序が履歴に残る」に対する逸脱でもある |

##### なぜ構造的なのか（怠慢ではない）

tester 工程の時点では **Vitest 自体が未導入**であり、テストランナーが存在しない。ランナー不在の状態で得られる失敗は「ランナーが無い」型のエラーであって、**「対象が壊れているから落ちた」ことを示さない**（AC-3-3 が排除しようとしている偽の Red と同型）。意味のある Red を踏めるのは、ランナーとテスト対象（`apps/web/next.config.ts`）が揃った実装工程以降である。したがってこの逸脱は、**テストランナー自体を導入する Issue に固有の構造**による。

##### 何をもって Red を担保したか（reviewer が独立に実測。計2回）

| 往復 | 実測者 | 操作 | 結果 |
|---|---|---|---|
| 往復1 | **reviewer**（implementer ではない） | `apps/web/next.config.ts` に **`output: "export"` を注入**するミューテーション（AC-1-9 / P-6 が禁じる構成へ壊す） | `next.config.test.ts` が **AssertionError で FAIL（rc=1）**。実測後に復元し、ワークツリーがクリーンであることを確認 |
| 往復2 | **reviewer** | 同じミューテーションを**再実測（2回目）**。加えて、テストを `src/app/` から `src/` へ移動した（W-3 対応）後も検出力が落ちていないことを、テストを退避して2系統で実測 | ミューテーションは同じく FAIL。退避時は**契約テスト exit 1** / **`make test-web` exit 2** の2系統で Red |

再現手順は上表のとおり（変異内容・失敗の型・終了コードを含む）。**「ランナーが無い」型の失敗ではなく AssertionError であること**が、この実測が Red の担保になる根拠である。

##### 例外の適用条件（これを満たさない Issue へ広げない）

| # | 条件 |
|---|---|
| a | その Issue が**テストランナー自体の導入**を含み、tester 工程の時点でランナーが存在しないこと |
| b | 代替の Red 実測を **implementer 以外**（reviewer）が独立に行うこと |
| c | 実測が**ミューテーション**（テスト対象を壊す）であること。**失敗の型（AssertionError か否か）と終了コードを記録**し、「ランナーが無い」型の失敗と区別すること |
| d | 実測後に**変異を復元**し、ワークツリーがクリーンであることを確認すること |
| e | 実測の**主体・回数・変異内容・結果を本仕様（`docs/`）に記録**すること |
| f | **ランナー導入後の Issue には適用しない。** 以後は AC-3-4 のとおり tester 工程が Red を確認する |

### AC-4. Makefile — SKIP を外し、対象が無ければ失敗させる

| # | 要求 |
|---|---|
| 4-1 | `test-web` / `lint-web` から **`apps/web/package.json` が無ければ SKIP する分岐を削除する。** SKIP 分岐を残すと、`apps/web` を消す・壊す変更が緑のまま通る |
| 4-2 | **対象（`apps/web/package.json`）が無い場合は成功ではなく失敗を返す。2026-08-14 に人間が承認した決定。** `check-domain-deps` の「検査対象が無い場合は失敗させる」と同じ扱い（`docs/harness/verification-loop.md`）。スキャフォールド済みである以上、`package.json` の不在は「未着手」ではなく「壊れている」を意味する |
| 4-3 | 失敗時は**黙って落ちない**。何が無いのか（`apps/web/package.json`）と、それが失敗である理由をログに出す |
| 4-4 | **`make lint-web` / `make test-web` の出力に `SKIP` の語が現れないこと。** これが Issue の完了条件「SKIP ではなく実際に走る」の機械的な確認手段である |
| 4-5 | **`lint-tf`（`infra/terraform`）の SKIP は据え置く（2026-08-14 の決定に含む）。** infra は本 Issue のスコープ（`apps/web` を対象とするハーネス）の外にあり、本 Issue の対象ではない。**web の扱い（4-2）を infra へ波及させない。** **据え置きの根拠は infra の実装状況ではなくスコープである** — infra 側の現況と、それに応じて SKIP を外す判断は、infra を対象とする Issue が持つ（`docs/harness/verification-loop.md`） |
| 4-6 | **web 向けの新しい make ターゲットを増やさない。** `verify` / `test` / `lint` の依存関係を変えない（`docs/rules/commands.md` の表を増やさない＝毎回読まれるトークンを増やさない）。**例外（2026-12-02 に人間が明示選択で決定。#188。`docs/specs/bff-ssr-artifact-and-static-assets.md` D-8）**: `build-lambda-bff-ssr` と `sync-static-assets` の2つは、`apps/web` を対象とするが、本行の禁止の例外とする。理由: 前者は BFF・SSR Lambda の成果物を作るビルドの入口であり、Go の `build-lambda-*` 3本と同じ形のもの（同 D-2）、後者は人が自分の資格情報で devcontainer の外で行うデプロイの手段（同 D-5・D-12）であって、いずれも本行が念頭に置く検査のターゲット（`lint-web`・`test-web` の類）ではない。**例外はこの2つに限る** —— ほかの web 向けの make ターゲットを足すには、改めて人間の承認が要る。**2つとも `docs/rules/commands.md` の表に載せない**（本行の理由＝毎回読まれるトークンを増やさない、を保つ）。**`verify` / `test` / `lint` の依存関係を変えないことは、2つについても変わらない**（2つをそれらの依存に入れない＝同 D-9・AC-3-14・AC-4-7） |

### AC-5. CI の `web` ジョブが実際に検査していること

| # | 要求 |
|---|---|
| 5-1 | `.github/workflows/ci.yml` の `web` ジョブの依存インストール step から **SKIP の else 分岐を削除**し、`cd apps/web && npm ci` を無条件に実行する。`package.json` が無ければジョブが落ちる（AC-4-2 と同じ理由） |
| 5-2 | **ジョブの `name:`（`Web (lint / test)`）を変えない。新規ジョブを起こさない。** `name:` の変更は ruleset `protect-main` の必須チェックを静かに外す（`docs/harness/verification-loop.md`「必須チェックへの登録」）。人間のブラウザ操作を発生させない |
| 5-3 | **`node-version: 24` を変えない**（P-2）。変えるなら `.devcontainer/Dockerfile` と同時 |
| 5-4 | `actions/setup-node` の npm キャッシュを足すかは任意。足す場合は `cache-dependency-path` を `apps/web/package-lock.json` に指定し、**キャッシュの有無で結果が変わらない**こと |
| 5-5 | **CI 側にだけ存在する検査を作らない。** `web` ジョブが呼ぶのは `make lint-web` / `make test-web` のみに保つ |

### AC-6. clone 直後から決定的に走ること

| # | 要求 |
|---|---|
| 6-1 | **生成物が一切無い作業ツリー**（`git clone` 直後相当）で `npm ci` を行っただけの状態から、`make lint-web` と `make test-web` が成功すること。**`next build` / `next dev` を先に走らせる必要があってはならない**（CI はそれらを実行しない） |
| 6-2 | とくに **`next-env.d.ts` は `.gitignore` 済みで clone 直後に存在しない**（P-4）。`npx tsc --noEmit` がその不在で落ちない構成にすること。手段は実装工程が選んでよい（例: `tsconfig.json` の `types` / `include` の調整、生成物由来の型に依存しない）。**既定では `.gitignore` から `next-env.d.ts` を外して生成物をコミットする案を採らない。** 採るなら本仕様を更新して理由を残す |
| 6-3 | `npm ci` 以降、**lint / test がネットワークアクセスを要求しない**こと。テストから外部へ通信しない（devcontainer の allowlist に依存する検査を作らない） |
| 6-4 | **決定的であること。** 現在時刻・タイムゾーン・ロケール・乱数に依存して結果が変わるテストを置かない（`docs/harness/verification-loop.md` のハーネスの性質1） |
| 6-5 | `make verify` が通ること（`lint` + `test` + `check-domain-deps` + `check-skills` + `check-go-module-pins` + `scan-secrets`） |

### AC-7. docs / README の同期 — 実装コミットと同時に行う

**ターゲットや構成が変わっていない時点で docs を書き換えると docs が虚偽になる**（`docs/specs/devcontainer-go-module-policy.md` AC-9-4 と同じ扱い）。

| # | 要求 |
|---|---|
| 7-1 | `docs/harness/verification-loop.md`「未スキャフォールドのレイヤーは『SKIP』を明示する」節から **`apps/web` を外す**（`infra/terraform` は残す）。例示している SKIP 出力（`==> test-web`）を、実際に SKIP が残る側（`lint-tf`）の例へ差し替える |
| 7-2 | 同 doc に、**web は対象が無ければ失敗する**（AC-4-2）ことを書く。「対象が無い場合に失敗させるのはドメイン層の依存検査だけ」という現行の記述が、実態と食い違ったまま残らないようにする |
| 7-3 | README の次の3点を実態へ合わせる: (a) 現況表「Web（`apps/web`）| 未スキャフォールド（ハーネスは `SKIP` を明示）」、(b) 「バージョンと固定箇所」表の「Next.js / TypeScript | 未定」を実際に入った版と固定箇所（`apps/web/package.json` / `package-lock.json`）へ、(c) SKIP を例示している箇所（`test-web` を使っている） |
| 7-4 | **同期を口実に未完了を隠さない**（`docs/specs/readme-adr-sync.md` AC-3-4）。**現況として真である未完了の表現を残す。「Web が動く」と読める記述にしない**。**本項は未完了の領域を列挙しない**（列挙は実装の進行で腐るため。内訳は同期先（README・`docs/harness/verification-loop.md`）が現況として持つ・ADR 0004）。判定は列挙との突き合わせではなく、**同期の差分が現況として真な未完了の記述を消していないか**で行う |
| 7-5 | **`docs/rules/` を変更しない。** 本 Issue はコマンドもガードレールも増やさない（毎回読まれるトークンを増やさない。ADR 0010 §B） |
| 7-6 | **本仕様が構成の決定の正解の置き場所である。** 決定の理由を Issue コメント・PR 本文・コミットメッセージへ書き写さない（ADR 0004）。PR 本文には本仕様へのリンクを置く（CI の `spec-link`） |

### AC-8. セキュリティ・コスト・依存の最小化

| # | 要求 |
|---|---|
| 8-1 | **`.env` 系ファイルを追加しない。** 必要になったら `.env.example`（中身は必ずダミー値）のみをコミットし、**コミット前に** `.gitignore` を確認する（`docs/rules/security.md`） |
| 8-2 | 生成・作成するファイルに、実在の URL・AWS アカウント ID・接続文字列・鍵を含めない |
| 8-3 | **`make scan-secrets` が `apps/web/node_modules` の存在する作業ツリーで通ること。** 通らない、または実用的な時間で終わらない場合、**gitleaks の除外設定を黙って足さずに停止して人間へ上げる**。検査の弱体化と改善は AI 自身から区別できない（ADR 0010 §A） |
| 8-4 | **依存を最小限にする。** AC-1〜AC-6 を満たすのに不要なパッケージを入れない。UI ライブラリ・状態管理・HTTP クライアント・認証ライブラリを先回りして入れない |
| 8-5 | **`src/lib/rate-limit.ts` を本 Issue で作らない**（U-1 を 2026-08-14 に案1で決定＝本 Issue から外した）。**素通しの実装・TODO だけの空実装・既定値の仮置きを置かない。** 「あるように見えて効いていないガードレール」は、無いことより悪い。**本 Issue の完了時点でファイルが存在しないことが正である。** **現況（2026-09-01）: 引き継ぎ先の Issue #52 がレート制限を作る側になった**（`docs/specs/bff-auth-termination.md` AC-11）。**本行が禁じた「素通しの実装・空実装・仮置き」は、作る側でも引き続き禁止である**（同 AC-11-12） |

### AC-9. 本 Issue で実装しないもの（対象外の固定）

**以下が無いことは欠落ではなく仕様である。** レビューで「足りない」と指摘しない。

| 対象 | いつ / どこで | 根拠 |
|---|---|---|
| `src/lib/lambda-client.ts`（実行ロールでの SigV4 署名） | 呼び出すドメイン API Lambda が存在してから（Terraform の後） | ADR 0003 / 0014、`docs/rules/architecture.md` |
| Cognito トークンの BFF 終端・検証、ログイン3方式 | 認証基盤の Terraform の後 | ADR 0016、`docs/specs/login-ui.md` |
| 画面・コンポーネントの実装（`src/components/` の中身） | 後続の画面 Issue。本 Issue は置き場所のみ確定（AC-1-5）。**現況: 共通コンポーネント（トークンを含むデザインシステム）の受け入れ条件は `docs/specs/design-system.md` が引き受けた。画面そのものの実装は引き続き後続の画面 Issue が持つ** | `docs/specs/work-month-screen-ui.md` ほか、ADR 0015 |
| **`src/lib/rate-limit.ts`（レート制限）** | **最初の Route Handler を作る Issue。** U-1 を 2026-08-14 に**案1**で決定し、本 Issue から外した。**スタブも置かない**（AC-8-5）。**現況（2026-09-01）: その Issue は #52 であり、`docs/specs/bff-auth-termination.md` AC-11 が引き受けた** | U-1、`docs/rules/cost-guardrails.md`、ADR 0010 §A |
| Route Handler（`src/app/api/**`） | **U-1 が決まってから。** 最初の Route Handler を作る Issue は、レート制限の決定（U-1 の a〜e をセットで）なしに着手できない。**この着手条件は案1の決定後も外れない**。**現況（2026-09-01）: 着手条件は Issue #52 で満たされた** —— 人間が a〜e をセットで決定し、値は `docs/specs/bff-auth-termination.md` AC-11 が持つ。**条件そのものは緩めていない**（以後 Route Handler を足す Issue も、レート制限を通す＝同 AC-11-12） | `docs/rules/cost-guardrails.md`、CLAUDE.md（ガードレールを「後で入れる」ことを許容しない） |
| OpenNext の導入・ビルド / デプロイ設定 | `docs/specs/bff-ssr-artifact-and-static-assets.md`（#188） | ADR 0013 |
| Claude Design / DesignSync の同期運用 | 画面 Issue。**現況: デザインシステムの Issue が引き受け、受け入れ条件は `docs/specs/design-system.md` AC-9 が持つ** | ADR 0015（本仕様は配置先のみ確定。AC-1-5） |
| ドメイン API の HTTP 呼び出し実装 | `lambda-client.ts` と同時 | `docs/specs/domain-api-http-contract.md` |

### AC-10. 限界 — 緑が意味しないこと

**以下は仕様どおりの限界であり、欠陥ではない。**

| # | 内容 |
|---|---|
| 10-1 | **「SKIP が出ない」は「意味のある検査をした」を意味しない。** `passWithNoTests` の禁止（AC-3-2）で0件は防げるが、テストの中身が薄いことは防げない。緑はテストが主張した範囲の意味しか持たない |
| 10-2 | **Web には `check-domain-deps` に相当する依存検査が無い。** 「アサーション / モックライブラリを入れない」（AC-3-5）は機械検査されず、規律で守る。ADR 0007 の許可リストは Go の `domain` にしか効かない（P-5） |
| 10-3 | **`npm ci` の再現性は lockfile に依存する。** lockfile を更新した PR で依存が何に入れ替わったかを、この検査は意味的に評価しない |
| 10-4 | **CI と devcontainer で非対称がある。** GitHub runner に egress 制限は無く、`npm ci` は必ず通る。**CI が緑であることは、devcontainer で `npm ci` できることを意味しない**（P-3。`docs/specs/devcontainer-go-module-policy.md` AC-10-9 と同型） |
| 10-5 | **本 Issue の完了は「ハーネスが web を実際に検査している」ことであり、アプリが動く・デプロイできることを意味しない。** **この限界は実装の進行に依らない** — インフラ側（OpenNext / Terraform）が未着手であっても、その後に構築が進んだとしても、ハーネスが見ているのは `apps/web` の lint / test であってアプリの動作・デプロイではない。**本項は実装状況の内訳を持たない**（内訳は README 側が現況として持つ・ADR 0004。`docs/specs/readme-adr-sync.md` AC-8-3 と同型） |
| 10-6 | **コストガードレールの1枚（Route Handler のレート制限）は本 Issue 完了時点で未実装のままである。これは 2026-08-14 の決定（U-1 / 案1）による意図した状態であり、欠落ではない。** 本 Issue にレート制限の対象（Route Handler）が存在しないことと整合する。「後で入れる」で流さないための担保は、対象を作る Issue の着手条件として U-1 を AC-9 に固定したこと**のみ**であり、**機械検査は無い**（規律で守る）。**現況（2026-09-01）: この担保は実際に効き、Issue #52 が着手条件を満たしたうえでレート制限を実装する側になった**（`docs/specs/bff-auth-termination.md` AC-11・同 10-7）。**機械検査が無いという限界は解消していない** |
| 10-7 | **Tailwind が「適用されている」ことは機械検査しない**（AC-1-4）。ビルドと型検査は通るが、見た目の妥当性はハーネスの外にある |

### AC-11. gitleaks の allowlist — `apps/web/.next/` に限定して導入する

**2026-08-17 に人間が確定した決定。** 要否は tester / implementer / reviewer の判断対象ではない。AC-8-3 が定めた停止条件（「gitleaks の除外設定を黙って足さずに停止して人間へ上げる」）が実際に作動し、その結果として人間が決めたものである。**AC-8-3 は緩めない**（`apps/web/.next/` 以外へ広げる場合の停止条件は生きている。AC-11-9）。**（2026-12-04 挿入）`apps/web/.open-next/` の除外（11-12）は、同じ停止条件が `docs/specs/bff-ssr-artifact-and-static-assets.md` AC-3-12 ② で作動し、人間が決めたものである。この停止条件も緩めていない**（11-12 の1件より外へ広げる場合は生きている）。

> U-1 の「案2」に現れる `AC-11` は**採らなかった案の中の仮の採番**であり、本節とは無関係である（レート制限のパラメータは本 AC に含まれない）。**現況（2026-09-01）: レート制限の受け入れ条件は別ファイルの `docs/specs/bff-auth-termination.md` AC-11 として実在する。これも本節（本仕様の AC-11 = gitleaks の allowlist）とは別物であり、番号が同じだけである。**

#### 訂正の記録（2026-08-18） — 本 AC には事実に反する記述があった

**無かったことにしない。** 実装後のレビューで、本 AC の3箇所が実測に反していることが判明した。**決定（`apps/web/.next/` に限定して除外する）自体は変わらない。** 変わったのは「その決定が機械でどこまで守られているか」の記述である。

| 箇所 | 誤っていた記述 | 実測に基づく訂正 |
|---|---|---|
| 11-9-c | 「機械的な歯止めは 11-4 のテストベクタが担う（範囲を広げる変更はテストを落とす）」 | **誤り。** 3種類の弱体化が現行の検査を **12/12 通過で素通り**する（下表）。9-c を実測どおりに書き換え、捕捉は **AC-12** に新設した |
| 11-L1 | 盲点を「作業ツリー走査（`gitleaks dir`）の対象外になる」とだけ書いていた | **過少。** `.gitleaks.toml` は **`gitleaks git`（履歴側）にも適用される**。履歴側でも見えなくなる |
| 11-7-b | 「`gitleaks git` にも適用されるかは未確認」（11-7-c が実測値への置換を課していたが未実施） | 実測値へ置き換えた（11-7-b / 7-d） |

##### 訂正の根拠となった実測（2026-08-18 / gitleaks 8.30.1。3者が独立に再現）

| 弱体化 | 現行検査の結果 | 実害 |
|---|---|---|
| `paths` の正規表現から **`^` アンカーだけ**を削る（`apps/web/\.next/` の文字列は残す） | **12/12 通過** | `vendor/apps/web/.next/` のような**位置ずれしたパス**が除外対象に入る |
| **2本目の `[[allowlists]]`** を増設する | **12/12 通過** | 11-3-a（要素は1個）・11-3-e（定義は1箇所）が機械的に守られていない |
| **既存の `[extend]` テーブル内**に `disabledRules = ["generic-api-key"]` を1行足す | **12/12 通過** | **リポジトリ全域で検出が沈黙する。** `.next` の外に検出対象を置いた対照実験で `leaks found: 2` → `no leaks found` |

3つとも **`[extend] useDefault = true` を残したまま**成立する。すなわち 11-2 が防ごうとした偽 Green が、`useDefault` とは**別の経路**で復活していた。

#### 事実（実測 2026-08-17。推測ではない）

| 項目 | 実測値 |
|---|---|
| 現象 | `apps/web/.next` が存在する作業ツリーで `make scan-secrets` が **EXIT=1**（`leaks found: 3`） |
| 検出内容 | `generic-api-key` × 3。`apps/web/.next/prerender-manifest.json`（126・127行目）、`apps/web/.next/server/server-reference-manifest.json`（4行目） |
| 正体 | Next.js が**ビルドのたびに生成するランダムなプレビュー用の鍵**。ソースコード由来ではなく、人が書いた秘密でもない |
| コミット経路 | `apps/web/.next` はリポジトリ直下の `.gitignore` で除外済み。**コミットされる経路が存在しない** |
| 履歴側 | `gitleaks git .` は**現状も通る**（`.next` が履歴に入ったことがない） |
| 現在の設定 | **`.gitleaks.toml` は存在しない。** gitleaks 8.30.1 の組み込みルールだけで動いている |
| `make scan-secrets` の実体 | `gitleaks dir . --no-banner --redact` と `gitleaks git . --no-banner --redact` の2本 |

**除外してよい根拠は上の4点（生成物である・値がビルドごとのランダムである・コミット経路が無い・履歴側は無変更）であって、「うるさいから」ではない。** この4点のいずれかが崩れたら除外の根拠も崩れる（AC-11-L2）。

#### 要求

| # | 要求 |
|---|---|
| 11-1 | **リポジトリ直下に `.gitleaks.toml` を新設する。** `make scan-secrets` の2本はいずれも source を `.`（リポジトリ直下）として起動するため、この位置に置く。**Makefile へ `--config` を足さずに読まれること**を実測で確かめる（読まれていなければ 11-6 の実測結果が現状から変化しない） |
| 11-2 | **`[extend]` の `useDefault = true` を必ず入れる。** `.gitleaks.toml` を新設すると、既定では gitleaks の組み込みルールが**無効化**される。ここを落とすと「設定を足したら全ルールが消え、何も検出しなくなり、しかも緑になる」という**偽 Green** になる。本件で最も危険な失敗モードであり、11-6 で機械検査する |
| 11-3 | **除外は `apps/web/.next/` 配下のパスに限定する。** **（11-11 の1件を除く。本行の以下の定めも同じ。2026-10-16 挿入）**（**11-12 の `apps/web/.open-next/` を除く。2026-12-04 挿入。** 11-12 の要素は (b)〜(f) を `.next` の要素と同じく満たす。(a) の要素数は 11-12 が定める）表現はグローバル allowlist の `paths`（正規表現の配列）**のみ**を使い、次を満たすこと。<br>(a) `paths` の要素は **1個**（複数書かない）。**（2026-12-04 改定）11-12 の1個を足した2個とし、それ以外の要素を書かない**<br>(b) 正規表現は**先頭がアンカーされている**。既定形は `^apps/web/\.next/`<br>(c) `.` を `\.` でエスケープする（`.next` の `.` を任意1文字にしない）<br>(d) 末尾は `/` で終わる（配下に限定し、兄弟ディレクトリを含めない）<br>(e) 定義を1箇所に置く（ルール単位の allowlist や複数の allowlist 定義へ分散させない）**（11-11 の1件を除く）**<br>(f) gitleaks が評価するパス表現が相対か絶対かは**実装工程で実測**する。絶対パスで評価される場合に限り `(^|/)apps/web/\.next/` を採ってよい。**それ以外の緩め方をしない**<br>**（2026-08-18 追記。(f) の本文は変更していない）** 完全一致（12-2-d-1）の導入により、(f) の発動には**許可値の差し替え = 人間の承認**（12-7-a）が要る。**実装工程が実測を根拠に独断で採れる選択肢ではなくなった**（12-4-e-2） |
| 11-4 | **11-3 の正規表現は次のテストベクタを満たすこと**（この表がテストの入出力になる） |
| 11-5 | **使ってはならない表現**（11-4 で落ちるはずだが、意図としても禁止する） |
| 11-6 | **`useDefault = true` が効いていることを機械検査する** |
| 11-7 | **`gitleaks git .`（履歴側）の呼び出しは無変更。** ただし**設定の適用範囲は履歴側にも及ぶ**（無変更なのはコマンドラインであって走査範囲ではない。11-7-d） |
| 11-8 | **`make scan-secrets` が EXIT=0 で終わること。** `apps/web/.next` が存在する作業ツリー（`npm run build` 後）と、存在しない作業ツリー（clone 直後相当）の**両方**で成功すること。後者で `.gitleaks.toml` が原因の失敗（設定の構文エラー等）が出ないこと。**（2026-12-04 追加。11-12）`apps/web/.open-next` が存在する作業ツリー（OpenNext のビルドの後）でも成功すること** |
| 11-9 | **allowlist を広げる変更には人間の承認が要る**（歯止め） |
| 11-10 | **gitleaks のバージョン依存を明記する** |
| 11-11 | **`.next` の外の除外は、`lambda-client.test.ts` の 2-j の期待値の Signature の1件だけである**（2026-10-16 決定。本文は 11-11）。**（2026-12-04 挿入）ほかに 11-12 の `apps/web/.open-next/` の1件がある**（本文は 11-12） |
| 11-12 | **`apps/web/.open-next/` 配下のパスを、`.next` と同じ形で除外する**（2026-12-04 決定。本文は 11-12） |

##### 11-4. パスのテストベクタ

| 入力パス | 期待 |
|---|---|
| `apps/web/.next/prerender-manifest.json` | **一致**（除外される） |
| `apps/web/.next/server/server-reference-manifest.json` | **一致**（除外される） |
| `apps/web/.next/` 配下の任意の深さのファイル | **一致**（除外される） |
| `apps/web/src/lib/lambda-client.ts` | **不一致**（除外されない） |
| `apps/web/next.config.ts` | **不一致** |
| `apps/web/.next.bak/prerender-manifest.json` | **不一致**（兄弟ディレクトリを巻き込まない） |
| `apps/web/xnext/a.json` | **不一致**（`.` をエスケープしていれば落ちない） |
| `apps/web/node_modules/pkg/.next/a.json` | **不一致**（`node_modules` は本 AC の対象外） |
| `docs/.next/a.json` | **不一致**（任意位置の `.next` を許さない） |
| `services/api/.next/a.json` | **不一致** |
| `infra/terraform/main.tf` | **不一致** |

**（2026-08-18 追記。上表は変更していない。12-4-b の「11-4 の表は変更しない」に従う。）** 完全一致（12-2-d-1）の導入後も**この表と、その11本を評価する検査は残す**。位置づけを取り違えないこと。

| 観点 | 内容 |
|---|---|
| この表が担うもの | **除外範囲の「意味」の定義。** `^apps/web/\.next/` という文字列が**なぜその文字列でなければならないか**を示す唯一の記述であり、許可値を人間が差し替えるとき（12-2-d-1-e）に新しい値の妥当性を判定する根拠になる |
| この表が担わ**ない**もの | **弱体化を捕捉する機械的な歯止め。** 11-9-c のとおり、11本の判定を変えない弱体化（`^` の削除・末尾の緩和・選択肢の追加）は素通りする。歯止めは **12-2-d-1 の完全一致**が担う |
| なぜ冗長でも残すか | 完全一致は「値が1つに固定されていること」しか見ず、**その1つが正しい範囲かを見ない**。表を消すと、許可値の差し替え時に判断の根拠が消える。あわせて、完全一致の検査コードが壊れた場合の**多層防御**として独立に赤くなる（12-4-f と同じ理由） |

##### 11-5. 使ってはならない表現

| 表現 | なぜ駄目か |
|---|---|
| アンカーの無い `apps/web/\.next/` / `\.next/` | 任意位置の `.next` を許し、リポジトリのどこにでも「見えない場所」を作れる |
| `.*next.*` / `next` などの部分一致 | `next.config.ts` や `src/` 配下まで巻き込む |
| ビルド成果物一般（`dist` / `build` / `out` / `coverage` / `node_modules`） | 決定は `.next` に限定されている。落ちた実測が無いものを先回りで除外しない |
| リポジトリ全体（`.` / `^` / `.*`） | 検査を無効化するのと同じ |
| 拡張子・ファイル名単位（`\.json$` / `prerender-manifest\.json`） | 場所を限定しないため、`.next` の外の同名ファイルまで見逃す |
| 内容ベースの除外（`regexes` / `stopwords` / 特定コミットの除外）**（11-11 の1件を除く）** | 場所を限定しない。同じ形の文字列がソースに入っても検出されなくなる |
| ルールの無効化（`generic-api-key` を止める） | パス単位ではなく検出能力そのものを削る。allowlist の趣旨から外れる |

##### 11-6. `useDefault = true` が効いていることの機械検査

| # | 要求 |
|---|---|
| 6-a | 検査は **2つの実測の対**で行う。片方だけでは「`useDefault` の欠落で全部緑」と「allowlist が正しく効いている」を区別できない。<br>(1) **`.next` の外**に置いたダミーのシークレットが**検出される**（EXIT≠0）<br>(2) **`apps/web/.next/` 配下**に置いた同じダミーが**検出されない**（EXIT=0）<br>(3) **（2026-12-04 追加。11-12）`apps/web/.open-next/` 配下**に置いた同じダミーが**検出されない**（EXIT=0）。(1) と対で確かめる点は (2) と同じ |
| 6-b | ダミーは gitleaks 8.30.1 の組み込みルールが検出する形式の文字列とする（例: AWS アクセスキー ID 形式 = `AKIA` + 大文字英数字16文字）。**本仕様にも、リポジトリに残るファイルにも、その文字列を実体で書かない**（`make scan-secrets` 自身が落ちる）。<br>**ただし「形式を満たす = 検出される」ではない。** 形式が合っていても検出されないダミーが実在する（実測 2026-08-17 / gitleaks 8.30.1）。ダミーの選び方は **11-6-b 補足**に従い、**検出されることを先に実測してから採用する** |
| 6-c | **検査は一時ディレクトリで完結させ、リポジトリの作業ツリーを汚さない。** ダミーを含むファイルを実行後に必ず削除し、コミットしない |
| 6-d | `.gitleaks.toml` に `useDefault = true` の記述があることを静的に確認してもよいが、**静的検査だけで済ませない**（綴り・配置が実際に効いているかは実行しないと分からない） |
| 6-e | この検査は `make verify` を汚さない形で置く。**新しい make ターゲットを増やさない**（AC-4-6 と同じ理由） |

###### 11-6-b 補足. ダミーの選び方 — 形式が合っていても検出されない値がある（実測 2026-08-17 / gitleaks 8.30.1）

**実測した事実（推測ではない）。** `AKIA` + 大文字英数字16文字という形式を満たしていても、`gitleaks dir` が検出しないダミーが存在する。**gitleaks の組み込みルール自身が `EXAMPLE` 等を含む文字列を除外している**ため（既定ルール側の allowlist であり、本 AC で新設する `.gitleaks.toml` とは別物）。

| ダミー | `gitleaks dir` の結果（8.30.1 実測） |
|---|---|
| AWS 公式ドキュメントで例示に使われる著名な値（末尾が `EXAMPLE` の形） | **検出されない**（`no leaks found` / EXIT=0） |
| ランダムな大文字英数字16文字を続けた値 | **検出される**（`leaks found: 1`） |

**これは 11-6 にとって致命的である。** 前者を選ぶと、`useDefault = true` が生きていても 6-a(1) が「検出されない」という結果になり、**「既定ルールが死んでいる」と誤診する。** 逆から見れば、`useDefault` を落とした偽 Green（11-2 が防ごうとしている最悪の失敗モード）と**区別がつかなくなる**。検査そのものが意味を失う。

| # | 要求 |
|---|---|
| b-1 | **ダミーは「検出されること自体を先に実測して」選ぶ。** allowlist を導入する**前**の状態、または `.gitleaks.toml` を外した対照で `gitleaks dir` を走らせ、そのダミーが**実際に検出される**（EXIT≠0）ことを確認してから、6-a の検査のダミーとして採用する |
| b-2 | **検出されるはずだと仮定して使わない。** 形式が合っていることを根拠に採用してはならない（上表の1行目がその反例） |
| b-3 | **著名な例示値を選ばない。** AWS 公式ドキュメント等で例示に使われる値（末尾が `EXAMPLE` のもの等）は、既定ルールが自ら除外するため使えない。ランダムな大文字英数字を用いる |
| b-4 | **実体の文字列は本仕様に書かない**（6-b と同じ理由。`make scan-secrets` 自身が落ちる）。上表もダミーの性質のみを記す |
| b-5 | 本節は **gitleaks 8.30.1 での実測**である。既定ルールの除外条件は版で変わりうるため、版を上げるときは 10-b に従って**この実測もやり直す** |

##### 11-7. 履歴側の扱い

| # | 要求 |
|---|---|
| 7-a | `gitleaks git . --no-banner --redact` の呼び出しを**変えない**。履歴側だけ別の設定を渡す（`--config` を分ける）ことをしない |
| 7-b | **実測値（2026-08-18 / gitleaks 8.30.1。7-c に従い推測を置き換えた）**: 同じ `.gitleaks.toml` は **`gitleaks git` にも適用される**。`apps/web/.next/` 配下と `src/` 配下の双方に検出対象を置いた対照実験で、`gitleaks git .` は**設定なしで `leaks found: 2`、本仕様の `.gitleaks.toml` ありで `leaks found: 1`**（`src/` のみ。`apps/web/.next/` 配下は検出されない）となった |
| 7-c | （実施済み。7-b は実測値に置き換わった）実装工程で `gitleaks git` への適用有無を確かめ、**本仕様の 7-b を実測値に置き換える**という要求だった |
| 7-d | **「履歴側は無変更」の意味を取り違えない。** 人間の決定（2026-08-17）が指す無変更は **`gitleaks git . --no-banner --redact` というコマンドラインを変えないこと**であり、**走査範囲が変わらないという意味ではない**。7-b のとおり範囲は狭まる。現状 `.next` は履歴に入ったことがないため `gitleaks git .` の EXIT は 0 のままだが、それは**除外が効いていないからではなく、除外対象が履歴に無いから**である（帰結は 11-L1） |

##### 11-9. 広げないための歯止め

| # | 要求 |
|---|---|
| 9-a | **allowlist の追加・範囲拡大・ルールの無効化は「検査の弱体化」であり、人間の承認が要る**（ADR 0010 §A の許可リストと同じ扱い）。AI が独断で行わない。**弱体化と改善は AI 自身から区別できない** |
| 9-b | `apps/web/node_modules` など**別の原因**で `make scan-secrets` が落ちた場合も、この allowlist を広げて解決しない。**AC-8-3 のとおり停止して人間へ上げる**（本 AC の除外が根拠としたのは前掲「事実（実測 2026-08-17）」の検出3件であり、いずれも `.next` 配下である。`node_modules` 由来の検出はその実測に含まれない） |
| 9-c | **機械的な歯止めが担う範囲は限定的である**（2026-08-18 訂正。旧記述「機械的な歯止めは 11-4 のテストベクタが担う」は**事実に反していた**）。11-4 が見るのは「`paths` の正規表現が 11-4 に列挙した11本のパスをどう判定するか」だけであり、**その11本の判定を変えない弱体化は素通りする**。実測で素通りしたのは (1) `^` アンカーの削除 (2) `[[allowlists]]` の増設 (3) `[extend]` 内の `disabledRules` 追記 の3種（前掲「訂正の根拠となった実測」）。これらは **AC-12 の構造検査**で捕捉する。<br>**（2026-08-18 追記）4種目が実測された**: (4) `paths` の値に**選択肢を1本足す**（`^apps/web/\.next/\|^infra/prod`）。AC-12 の初版でも **26/26 通過**で素通りし、対照実験で `leaks found: 2` → `1` となった。原因は、AC-12 の初版が値の**型**だけを縛り、内容側の担保を再び 11-4 / 12-4 のベクタ列挙へ委譲していたこと（9-c と**同型の誤り**）。**捕捉は 12-2-d-1 の完全一致**が担う |
| 9-d | **AC-12 を足しても「広げられないこと」は保証されない。** 検査対象は `.gitleaks.toml` の**現在の記述**であり、**テスト・検査ごと書き換える変更は機械には止められない**（AC-11-L5 / AC-12-L1）。9-a の規律が最終防衛線である点は変わらない |

##### 11-10. バージョン依存

| # | 要求 |
|---|---|
| 10-a | 本 AC は **gitleaks 8.30.1** の設定スキーマ（`[extend]` の `useDefault`、グローバル allowlist の `paths`、**11-11 の1件が使う `[[rules]]` の `id` と `[[rules.allowlists]]` の `condition` / `paths` / `regexes`（2026-10-16 挿入）**、サブコマンド `dir` / `git`）に依存する。`.gitleaks.toml` にも対象版を記す |
| 10-b | 版を上げるときは `.devcontainer/Dockerfile` と `.github/workflows/ci.yml` を同時に更新し（`docs/rules/commands.md`）、**11-6 の実測をやり直す。** 設定スキーマと既定ルールは版で変わりうる |
| 10-c | **`docs/rules/` は変更しない**（AC-7-5）。`.gitleaks.toml` に置いてよいのは「なぜ除外するか」1〜2行と**本仕様へのリンク**のみ。**（2026-10-16 挿入）11-11 の1件にも同じく適用する** —— その1件について置いてよいのも理由1〜2行と本仕様（AC-11-11）へのリンクだけであり、実装上の注意・限界・採らなかった案の本文を書き写さない（持ち主は 11-11 と AC-12）。理由の本文を書き写さない（ADR 0004）。`docs/harness/verification-loop.md` への追記は必須としない |

##### 11-11. `.next` の外の1件 — 2-j の期待値の Signature の除外（2026-10-16 決定）

**2026-10-16 に人間が確定した決定**（明示選択）。要否は tester / implementer / reviewer の判断対象ではない。**本 AC が `.next` の外へ除外を置くのは、本項の1件だけである。**（**2026-12-04 挿入**: ほかに 11-12 の `apps/web/.open-next/` がある。11-12 はパス単位の除外であり、本項の1件とは置き場所も形も別である。本項の定めは変えていない）11-3 本文・11-3 (e)・11-5 の「内容ベースの除外」の行は、本項を「除く」と参照するだけで、**要求の文言は変えていない**。本項の決定の正解はここに1か所だけ置き、他の条文へ書き写さない（ADR 0004）。

| 項目 | 内容 |
|---|---|
| 出所 | **Issue #54。** `docs/specs/bff-wiring.md` D 節「9-4 の検知への対処」の行が**除外するという扱い**を決めた（2026-10-16）。本項は、その扱いを本仕様の AC-11・AC-12 と両立させる**置き方**の決定である |
| 除外するもの | `apps/web/src/lib/lambda-client.test.ts` の検査 2-j（`bff-wiring.md` の 2-j）の期待値の `Authorization` のうち、`Signature=` に続く値（16進64文字）**1つ**を、ルール **`generic-api-key` の検知に限って**除外する。**値を本仕様に書かない** —— 値の持ち主は D 節のとおりテストの字面と `.gitleaks.toml` であり、検査コードも写しを持つ（AC-12-L8 (3)） |
| 除外してよい根拠 | 値は AWS が公開する SigV4 テストスイートの当該ケースの期待値であり、秘密ではない（`bff-wiring.md` の「2-i・2-j の扱い」(i)・(iv)） |
| 形 | **AC-12-2-k が固定する。** 本項は形を書き写さない |
| 採った案 | **(B) 決定を本項1つにまとめ、11-3・11-5 からは「11-11 を除く」と参照させる。形は AC-12 で固定する。** 理由: 正解の置き場が1か所になり、(A) より書き写しが少なく済む。あわせて、それに先立つ決定（2026-10-16）で、AC-12 の許可集合に「`generic-api-key` のルール側 allowlist、パスと値を完全一致で固定した1件だけ」を足し、それ以外の記述は今までどおりすべて不合格とすることを採った |
| 採らなかった案 | (A) 11-3・11-3 (e)・11-5 の3か所それぞれに注記する（書き写しが増える）／(C) AC-11 の現行条文に合う形を探す／2-j を外す・差し替える（D 節 U-1c を支える検査であるため）／ソース中の `gitleaks:allow`（AC-12 が見ない経路＝12-L2 の死角）。D 節が退けた案（行番号に依存する fingerprint・ファイル全体の除外・ルールの無効化）は D 節が持つ |
| ルール側 allowlist を選んだ技術的な根拠（記録） | **実装工程の報告（2026-10-16。出所は同日の `.gitleaks.toml` のコメント）による。本仕様の側では再実測していない。** gitleaks 8.30.1 で、トップレベルの `[[allowlists]]` に `paths` と `regexes` を `condition = "AND"` で書くと、`paths` がファイル単位で先に効き、そのファイル全体が除外された（別の値も検知されなかった）。ルール側の allowlist では検知ごとにパスと値の両方が照合される。**この挙動が成り立っていることは 11-11-d の動的検査が確かめる**（報告を前提にしない） |

| # | 要求 |
|---|---|
| 11-11-a | **除外は本項の1件に限る**（パス: 当該ファイル1つ／ルール: `generic-api-key`／値: 上記の1つ）。**それ以外のパス・ルール・値へ広げない。** 範囲を変える・2件目を足すことは 11-9-a の弱体化であり、人間の承認が要る |
| 11-11-b | **2-i の期待値の Signature も検知された場合。** D 節は「同じ扱いとする」と扱いの方針を決めているが、**AC-12-2-k の `regexes` の要素を増やすことは許可集合の変更である**（12-7-a）。`.gitleaks.toml` を変える前に **AC-12 を先に改め、人間の承認を得る**。D 節の方針を 12-7-a の承認に代えない |
| 11-11-c | **検査コード（`.github/scripts/test-gitleaks-allowlist.sh`）が持つ値の写しや fixture が `make scan-secrets` に検知された場合、除外を広げて解決しない。** AC-8-3 / 11-9-a のとおり停止して人間へ上げる。fixture は検査コードが持つ1つの写しから組み立て、**値の写しを fixture ごとに増やさない** |
| 11-11-d | **除外が意図どおりに効いていることを、実際の `.gitleaks.toml` を使った実測の組で機械検査する**（11-6-a と同じ設計。静的検査＝AC-12 だけで済ませない）。下表の3つを**組で**確かめる。11-11-d-1 と d-2 でパスの条件が、d-1 と d-3 で値の条件が効いていること、かつ **`[[rules]]` が `generic-api-key` の既定ルールの検出を殺していないこと**（d-2・d-3 の検知のルール ID が `generic-api-key` であること）を示す |
| 11-11-e | 11-11-d-3 の「別の値」は、11-6-b 補足に従い **`generic-api-key` に検知されることを先に実測して選ぶ**。実体の文字列を本仕様にもリポジトリに残るファイルにも書かない（実行時に組み立ててよい） |
| 11-11-f | 11-11-d は 11-6-c・6-e と同じく、**一時ディレクトリで完結させ、新しい make ターゲットを増やさない**（既存の `test-gitleaks-allowlist.sh` に合流させる） |
| 11-11-g | **パスの正規表現の意味を、11-4 と同じ位置づけのベクタで確かめる**（下の「パスのテストベクタ」）。完全一致（AC-12-2-k-1）は値が1つに固定されていることしか見ず、その1つが当該ファイルだけを表すかを見ない（12-L6 と同じ切り分け） |

###### 11-11-d. 動的検査の組

| # | 一時ディレクトリに置くもの（`.gitleaks.toml` は実ファイルの写し） | 期待 |
|---|---|---|
| 11-11-d-1 | `apps/web/src/lib/lambda-client.test.ts` に、2-j と同じ文脈（`Signature=` に続けて）で当該の値を置く | **検出されない**（EXIT=0） |
| 11-11-d-2 | d-1 と同じ行を `apps/web/src/lib/other.test.ts`（当該ファイル以外）に置く | **検出される**（EXIT≠0、ルール ID `generic-api-key`） |
| 11-11-d-3 | `apps/web/src/lib/lambda-client.test.ts` に、同じ文脈で**別の値**（11-11-e）を置く | **検出される**（EXIT≠0、ルール ID `generic-api-key`） |

###### 11-11-g. パスのテストベクタ

| 入力パス | 期待 |
|---|---|
| `apps/web/src/lib/lambda-client.test.ts` | **一致** |
| `apps/web/src/lib/lambda-client.ts` | **不一致**（テストでない実装を巻き込まない） |
| `apps/web/src/lib/lambda-client.test.tsx` | **不一致**（末尾の `$`） |
| `apps/web/src/lib/lambda-client.test.ts.bak` | **不一致**（末尾の `$`） |
| `apps/web/src/lib/lambda-clientXtestXts` | **不一致**（`.` のエスケープ） |
| `vendor/apps/web/src/lib/lambda-client.test.ts` | **不一致**（先頭の `^`） |
| `apps/web/src/lib/other.test.ts` | **不一致** |

##### 11-12. `apps/web/.open-next/` の除外（2026-12-04 決定）

**2026-12-04 に人間が確定した決定**（AskUserQuestion の明示選択。main セッション経由で受領）。要否は tester / implementer / reviewer の判断対象ではない。決定の本文は `docs/specs/bff-ssr-artifact-and-static-assets.md` D-16 が持ち、本項は AC-11・AC-12 の側での置き方を定める。

| 項目 | 内容 |
|---|---|
| 経緯（**2026-12-04 の記録**。現況の持ち主は `.gitleaks.toml` と `make scan-secrets` の実行結果） | #192 の実装工程で OpenNext のビルドを走らせた後、ビルドの出力先 `apps/web/.open-next/` が作業ツリーに残った状態で `make scan-secrets` が `generic-api-key` の検知で失敗した。検知はすべて `apps/web/.open-next/` の下にあり、プレビュー用の鍵（Next.js がビルドのたびに生成する値。前掲「事実（実測 2026-08-17）」の「正体」と同じもの）を含んでいた。これは `bff-ssr-artifact-and-static-assets.md` AC-3-12 ② の停止条件（`.gitleaks.toml` を変えず停止する）に当たり、人間へ上がった。**出所: 2026-12-04 の実装工程の実測（main セッション経由で受領）。本仕様の側では測り直していない** |
| 除外するもの | **`apps/web/.open-next/` 配下のパス**（全ルール。11-L3 と同じくパス単位） |
| 除外してよい根拠 | 前掲「除外してよい根拠」の4点が `.open-next` にも成り立つこと —— ①ビルドの生成物である（OpenNext のビルドの出力）、②検知された値はビルドごとのランダムな値である、③コミット経路が無い（`.gitignore` で無視される。`bff-ssr-artifact-and-static-assets.md` AC-3-8 が `git check-ignore` で検査する）、④`gitleaks git .`（履歴側）の呼び出しは変えない。**4点のいずれかが崩れたら除外の根拠も崩れる**（11-L2 と同じ） |
| 形 | **トップレベルの `[[allowlists]]` の `paths` 配列の2個目の要素として、`^apps/web/\.open-next/` を足す**（`.next` の要素と同じ形＝11-3 (b)〜(e)）。値・順序・要素数は **AC-12-2-d-1 が完全一致で固定する**。本項は形を書き写さない。**2本目の `[[allowlists]]` に分ける形、1つの正規表現に選択肢として併せる形（`^apps/web/\.(next\|open-next)/` 等）は採らない**（前者は 11-3 (e)・12-2-b に、後者は 12-2-d-1-d に反する）。**配列に足す置き方は仕様工程の定め**（人間の決定の字面「既存の `^apps/web/\.next/` と同じ形で足す」の読み方） |
| 採らなかった案（人間の決定） | 除外せず、ビルドの出力を消してから `make scan-secrets` を流す／今は決めない |

| # | 要求 |
|---|---|
| 11-12-a | **除外の拡張は本項の1件に限る。** `.open-next` 以外のビルドの出力（`dist` / `build` / `out` 等）や、`.open-next` を含む広い範囲（`^apps/web/\.` 等）へ広げない（11-5 の「ビルド成果物一般」の行は変えていない）。別の原因で `make scan-secrets` が落ちたら、AC-8-3 / 11-9 のとおり停止して人間へ上げる |
| 11-12-b | **除外が効いていることを動的に確かめる**（11-6-a (3)。(1) との対）。一時ディレクトリで完結させ、新しい make ターゲットを増やさない（11-6-c・6-e） |
| 11-12-c | **パスの正規表現の意味を、11-4 と同じ位置づけのベクタで確かめる**（下の「パスのテストベクタ」）。11-4 の表は変更しない（12-4-b）。完全一致（AC-12-2-d-1）は値が固定されていることしか見ず、その値が `.open-next` の配下だけを表すかを見ない（12-L6） |
| 11-12-d | **`.gitleaks.toml` のコメントは 11-10-c に従う**（理由1〜2行と本仕様へのリンクだけ）。**`paths` 行に行末コメントを置かない**（12-2-d-2） |

###### 11-12-c. パスのテストベクタ

| 入力パス | 期待 |
|---|---|
| `apps/web/.open-next/a.json` | **一致**（除外される） |
| `apps/web/.open-next/` 配下の任意の深さのファイル（例: `apps/web/.open-next/x/y/z.mjs`） | **一致**（除外される） |
| `apps/web/open-next.config.ts` | **不一致**（OpenNext の設定ファイル＝ソースを巻き込まない） |
| `apps/web/.open-next.bak/a.json` | **不一致**（兄弟ディレクトリを巻き込まない） |
| `apps/web/.open-nextx/a.json` | **不一致**（末尾の `/`） |
| `apps/web/xopen-next/a.json` | **不一致**（`.` のエスケープ） |
| `vendor/apps/web/.open-next/a.json` | **不一致**（先頭の `^`） |
| `.open-next/a.json` | **不一致**（リポジトリ直下の `.open-next` を許さない） |
| `apps/web/node_modules/pkg/.open-next/a.json` | **不一致** |
| `apps/web/src/app/page.tsx` | **不一致** |

#### AC-11 の限界 — この除外が意味しないこと

**AC-10 への追加であり、AC-10 の既存項は変更しない。**

| # | 内容 |
|---|---|
| 11-L1 | **`apps/web/.next/` 配下は、`gitleaks dir`（作業ツリー）だけでなく `gitleaks git`（履歴）でも対象外になる**（2026-08-18 訂正。旧記述は作業ツリーのみと書いており、盲点を過少に見せていた。実測は 11-7-b）。そこへ本物の秘密が置かれても、**`make scan-secrets` の2本のどちらでも検出されない**。**「安全になった」のではなく「この範囲で見なくなった」** |
| 11-L1-b | 帰結として、**万一 `apps/web/.next/` 配下が過去に履歴へ入っていた場合、それも検出されなくなる。** 現状は入っていない（前掲「事実（実測 2026-08-17）」の「履歴側」）ため実害は生じていないが、**限界としては事実**である。「履歴側は無変更」はコマンドラインの話であって、走査範囲の話ではない（11-7-d） |
| 11-L2 | 許容根拠は **`.gitignore` によりコミット経路が無いこと**の一点である。`.gitignore` から `.next` の除外が外れた瞬間、この根拠は崩れる。**その連動は機械検査しない**（規律で守る） |
| 11-L3 | 除外は**パス単位**であり、`generic-api-key` の3件だけを止めるのではなく、`.next` 配下の**全ルール**の検出を止める |
| 11-L4 | `make scan-secrets` の緑は「リポジトリに秘密が無い」を意味しない。gitleaks はパターン検出であり、未知の形式・伏せられた値は捕まえない（本 AC の前からある限界。本 AC で変わったのは**走査範囲だけ**） |
| 11-L5 | 11-4 / 11-6 の検査は「**現在の設定が範囲どおりか**」を見るだけで、「**将来広げられないこと**」は保証しない。テストごと書き換える変更は機械では止まらない（9-a の規律が最終防衛線） |
| 11-L6 | **（2026-10-16 追加）11-11 の1件についても「安全になった」のではなく「その値をそのファイルで見なくなった」**である。限界の全体は **AC-12-L8** が持つ（本節へ書き写さない） |
| 11-L7 | **（2026-12-04 追加。11-12）11-L1〜11-L5 は `apps/web/.open-next/` にもそのまま当てはまる。** `.open-next` 配下は `gitleaks dir` と `gitleaks git` の両方で対象外になり、**ビルドに埋め込まれた本物の秘密（ビルドの時点の環境変数の値などが出力へ写った場合を含む）も検出されない**。「安全になった」のではなく「この範囲で見なくなった」。許容根拠は `.gitignore` でコミット経路が無いことであり（11-L2）、`.gitignore` の無視と `.gitleaks.toml` の除外の連動は機械検査しない（`.open-next` の無視そのものは `bff-ssr-artifact-and-static-assets.md` AC-3-8 が確かめるが、その検査は除外と結び付いていない） |

---

### AC-12. `.gitleaks.toml` の構造をホワイトリスト型で機械検査する

**AC-11 の訂正（11-9-c）から派生した追加要求。** 11-4 / 11-6 の検査は素通りするが検出能力を削る弱体化が実在する（前掲「訂正の根拠となった実測」）。本 AC はそれを機械で捕捉する。**AC-11 の決定・範囲を変えるものではなく、AC-11-6 の動的検査を置き換えるものでもない**（併存させる）。**AC-8-3 の停止条件は緩めない。**

#### 訂正の記録（2026-08-18） — 本 AC の初版にも同型の抜けがあった

**無かったことにしない。** 初版の 12-2-d は `paths` の値の**型**（要素1個のリテラル文字列）だけを縛り、**内容**を縛っていなかった。そのため内容側の担保が 11-4 / 12-4 のベクタ**列挙**に戻っており、**11-9-c を訂正した誤り（機械的な歯止めをベクタの列挙へ委譲する）が 12-2-d で再発**していた。

| 項目 | 実測（2026-08-18 / gitleaks 8.30.1） |
|---|---|
| 素通りした弱体化 | 本番 `.gitleaks.toml` の `paths` に選択肢を1本足す（`^apps/web/\.next/` → `^apps/web/\.next/\|^infra/prod`） |
| 初版の検査の結果 | **26/26 通過**（EXIT=0 / FAIL=0）。`\|^\.github/` / `\|\.env` も同じく素通り |
| 実害 | 同一のダミーを `infra/prod/keys.txt` と `apps/web/src/lib/x.ts` に置いた対照実験で、本番設定 `leaks found: 2` → 変異後 **`leaks found: 1`**。**`.next` と無関係なパスが沈黙する** |
| 訂正 | **12-2-d の許可値を既定形の文字列に完全一致で固定する**（12-2-d-1）。値の型ではなく値そのものを1つに固定し、**内容側に数え上げる余地を無くす** |
| 併せて訂正した矛盾 | **W-a**: 旧 12-3-j（各行に行末コメント → 合格）が実装と矛盾していた（`paths` 行に付けると検査が FAIL する）。**`paths` 行の行末コメントを不合格にする側へ寄せた**（12-2-d-2 / 12-3-r）<br>**W-b**: 12-2-b が `[extend]` の**不在**を違反にしていなかった（上限しか見ていない）。**不在も違反にする**（12-2-b / 2-b 補足 / 12-3-o / 3-p） |

#### 12-1. 方式の判断 — 列挙型ではなくホワイトリスト型を採る

| # | 要求 |
|---|---|
| 1-a | **「許可された記述はこれだけであり、それ以外の記述が1つでもあれば不合格」というホワイトリスト型で検査する。** 危険な記述を列挙して禁じる方式（ブラックリスト型）を主にしない |
| 1-b | 理由: `.gitleaks.toml` の弱体化の経路は、gitleaks の設定スキーマが持つキーの数だけ存在する（`[[rules]]` の上書き、`[allowlist]`（単数形）、`[[rules.allowlists]]`、`regexes` / `stopwords` / `commits`、`[extend]` の `disabledRules` / `path` / `url` …）。**列挙型は「まだ列挙していない経路」を常に残す**。実際、既存の検査は3経路を素通りしていた。対して本ファイルが必要とする記述は**4テーブル・6キーだけ**（**2026-10-16 改定。旧: 2テーブル・2キー。** 増えたのは AC-11-11 の1件＝`[[rules]]`・`[[rules.allowlists]]` の2テーブルと `id`・`condition`・`paths`・`regexes` の4キーだけ。形は 12-2-k）であり、許可側を数え上げるほうが**短く、抜けが原理的に生じない** |
| 1-c | 12-3 に挙げる個別の弱体化は、**要求そのものではなく「ホワイトリストが実際にそれを捕捉すること」を示す必須テストベクタ**として扱う。ベクタを満たしても、それ以外の記述を許してよいことにはならない |
| 1-d | **（2026-08-18 追加）ホワイトリストは「キーの集合」だけでなく「値」にも及ぼす。** 初版は許可する**キー**を数え上げながら、`paths` の**値**については型（要素1個のリテラル文字列）しか縛らず、内容の担保をベクタの列挙へ戻していた。その結果 1-b が主張する「抜けが原理的に生じない」が値については成立せず、実測で素通りした（11-9-c(4)）。**値を1つに固定できるものは固定する**（12-2-d-1）。**禁止する値を列挙して塞がない** |

#### 12-2. 許可される記述の全体（これ以外は不合格）

`.gitleaks.toml` は次の要素**だけ**で構成されること。1つでも外れたら**不合格**とする。

| # | 許可する形 |
|---|---|
| 2-a | **コメント行**（`#` で始まる行）と**空行**。**行末コメントは `paths` 行を除いて許す**（`paths` 行の扱いは 2-d-2。2026-08-18 訂正）。**2-k の6行にも行末コメントを置かない**（2-k-1-e。2026-10-16 挿入） |
| 2-b | **テーブルは `[extend]` が「ちょうど1つ」、`[[allowlists]]` が「ちょうど1つ」、`[[rules]]` が「ちょうど1つ」、`[[rules.allowlists]]` が「ちょうど1つ」、合計4つだけ**（**2026-10-16 改定。旧: `[extend]` と `[[allowlists]]` の合計2つだけ。** 後の2つは AC-11-11 の1件であり、中身は 2-k が定める）。**多いことも少ないことも違反とする。** すなわち **`[extend]` の不在・`[[allowlists]]` の不在・`[[rules]]` の不在・`[[rules.allowlists]]` の不在をいずれも不合格**にし、**上限だけを見ない**（2026-08-18 追加。理由は 2-b 補足。後の2つの不在は 2026-10-16 追加で、理由は同じ）。それ以外のテーブル／配列テーブルを**1つも許さない**（2本目の `[[allowlists]]`、`[allowlist]`（単数形）、2本目の `[[rules]]`、2本目の `[[rules.allowlists]]`、`[allowlists.xxx]`、`[rules.xxx]` 等を含む） |
| 2-c | **`[extend]` 内のキーは `useDefault` が「ちょうど1つ」**、値は `true` のみ。**「ちょうど1つ」とは `useDefault` の出現回数がちょうど1であること**を指す（**0 も 2 以上も違反**。数え方は 2-i。2026-08-18 確定）。**`useDefault` 行の不在も違反とする**（2026-08-18 追加。2-b 補足と同じ理由）。他のキー（`disabledRules` / `path` / `url` / `disabledPaths` 等）を**1つも許さない** |
| 2-d | **`[[allowlists]]` 内のキーは `paths` が「ちょうど1つ」**（不在も違反）。**「ちょうど1つ」とは `paths` の出現回数がちょうど1であること**を指す（**0 も 2 以上も違反**。数え方は 2-i。2026-08-18 確定）。値は**要素1個**の配列で、要素は TOML の**リテラル文字列**（`'''...'''` または `'...'`）であり、**引用符を剥がした文字列値が 2-d-1 の既定値と完全一致すること。完全一致しない値を一切許さない。**（**2026-12-04 改定（AC-11-12）: 要素は2個とし、各要素がリテラル文字列で、2-d-1 が定める順に、それぞれの既定値と完全一致すること**。1個・3個以上は不合格） 他のキー（`regexes` / `stopwords` / `commits` / `targetRules` / `condition` / `description` 等）を**1つも許さない**（11-3-a / 11-3-e / 11-5 の「内容ベースの除外」を構造として封じる）。**（2026-10-16 注記）本項はトップレベルの `[[allowlists]]` の定めであり、本項の禁止は緩めていない。** `[[rules.allowlists]]` のキーは 2-k が定める（`condition` / `regexes` を許すのは 2-k の1件の中だけ） |
| 2-e | **トップレベルの裸のキーを許さない。** ドット付きキー（`extend.disabledRules = [...]`、`allowlists.paths = [...]` 等）による同等の記述も**テーブル内に書いたものと同じく**判定すること（記法を変えれば通る、という抜けを作らない） |
| 2-f | 上記の判定は**行単位のパターン照合でも TOML 解析でもよい**が、**ドット付きキー・行末コメント・引用符内の `#` を取り違えない**こと（12-3 のベクタで確かめる） |
| 2-g | **シークレット検査の除外設定の入口をリポジトリ直下 `.gitleaks.toml` の1ファイルに固定する。** `.gitleaksignore` など gitleaks が自動で読む別経路の除外ファイルが**リポジトリに存在しないこと**を併せて検査する（存在すれば不合格）。入口が複数あると、本 AC の検査は緑のまま除外を足せる |
| 2-h | **許可される記述の行は、行頭のインデントを持たない**（既定形どおり行頭から始まる）。インデントを付けた同等の記述は**許可外**とする（2026-08-18 追加。記法を変えれば通る、という抜けを作らない。2-e と同じ趣旨） |
| 2-i | **2-c / 2-d の「ちょうど1つ」は、キーの出現回数を数える**（2026-08-18 追加。Info-3）。`useDefault` と `paths` の**それぞれについて出現回数がちょうど1**であることを要求し、**0 件（不在）も 2 件以上（重複キー行）も不合格**とする。**2 件目以降の値が既定値と一致していても不合格**とする。詳細は 12-2-i。**2-k のキーの数え方は 2-l**（2026-10-16 挿入） |
| 2-k | **（2026-10-16 追加。AC-11-11 の1件）`[[rules]]` 内のキーは `id` が「ちょうど1つ」だけ、`[[rules.allowlists]]` 内のキーは `condition`・`paths`・`regexes` がそれぞれ「ちょうど1つ」の3つだけ。** 値はいずれも1つに固定する（12-2-k-1）。他のキー（`[[rules]]` の `description` / `regex` / `secretGroup` / `entropy` / `keywords` / `path` / `tags` / `allowlist` 等、`[[rules.allowlists]]` の `regexTarget` / `stopwords` / `commits` / `targetRules` / `description` 等）を**1つも許さない** |
| 2-l | **（2026-10-16 追加）2-k の「ちょうど1つ」も 2-i と同じく出現回数で数える**（12-2-i の i-b・i-c・i-e・i-f をそのまま適用する）。**数える単位は「テーブルの経路とキー」の組**（`rules` の `id`、`rules.allowlists` の `condition` / `paths` / `regexes`）である。**`[[allowlists]]` の `paths` と `[[rules.allowlists]]` の `paths` は別のキーとして数え、合算しない**（合算すると 3-a / 3-b が不合格になる）。同じ経路を別の記法（ドット付きキー・インライン表）で書いたものは、i-d と同じく**同一キーの出現として合算する** |

##### 2-b 補足. 不在を違反にする理由（2026-08-18 追加）

**上限だけを見る検査は、`[extend]` が消えた場合を捕捉しない。** `useDefault = true` を含む `[extend]` が失われると gitleaks の組み込みルールが全滅し、**何も検出しないのに緑になる**。これは 11-2 が「本件で最も危険な失敗モード」と呼んだ形そのものであり、ホワイトリスト型（12-1-a）が「これだけであること」を要求する以上、**過不足の両方**を違反にしなければ要求を満たさない。`[[allowlists]]` の不在も同じ扱いにする（実害の向きは逆＝検査が厳しくなる側だが、**除外範囲の変更は人間の決定事項**であり、機械が黙って通してよい変更ではない。範囲を変えるときは本仕様を先に更新する。11-9-a / 12-7-a）。

##### 12-2-d-1. `paths` の許可値 — 完全一致で1つに固定する（2026-08-18 決定。2026-12-04 に、AC-11-12 の1個を足した2要素の並びへ改定）

**旧 2-d は値の「型」（要素1個のリテラル文字列）だけを縛り、「内容」を縛っていなかった。** そのため内容側の担保が 11-4 / 12-4 のテストベクタの**列挙**に戻っており、12-1-b が掲げた「許可側を数え上げるほうが抜けが原理的に生じない」が値の内容については成立していなかった。実測（2026-08-18 / gitleaks 8.30.1）では、本番設定の `paths` に選択肢を1本足すだけ（`^apps/web/\.next/|^infra/prod`）で、検査は **26/26 通過**する一方、対照実験では `leaks found: 2` → **`leaks found: 1`** となり、`.next` と無関係なパスが沈黙した。これは 11-9-c を訂正した「機械的な歯止めをベクタの列挙へ委譲する」誤りと**同型の再発**である。

**したがって許可値を、既定形の文字列そのものに完全一致で固定する。** 内容側に数え上げる余地が無くなり、この再発の系統が終わる。

| # | 要求 |
|---|---|
| d-1-a | **許可する文字列はこの1つだけである**: `^apps/web/\.next/`。**（2026-12-04 改定。AC-11-12。人間の決定）許可する並びは次の2つの文字列をこの順に並べたものだけである**: 1個目 `^apps/web/\.next/`、2個目 `^apps/web/\.open-next/`。要素の数（ちょうど2個）と順序も完全一致の対象とする。**順序を固定することは仕様工程の定め**（集合として比べると、同じ値の重複や並べ替えの扱いを別に定める必要が生じ、許可する形が1つに定まらないため） |
| d-1-b | **比較の対象**は、`[[allowlists]]` の `paths` 配列の**唯一の要素の文字列値**（TOML のリテラル文字列は解釈を行わないため、引用符の内側がそのまま値になる）。**行そのものでも、正規表現としての等価性でもない**。**（2026-12-04 改定）比較の対象は配列の各要素の文字列値の並び**（1個目と2個目をそれぞれ d-1-a の同じ位置の値と比べる）。d-1-c の単位はそのまま各要素に掛かる。**`paths` の配列は1行に書く**（既定形どおり。要素ごとに改行した形は許可外とし、2-h と同じく記法を変えれば通る抜けを作らない。**仕様工程の定め**） |
| d-1-c | **比較の単位**は**バイト列の完全一致**。大文字小文字の同一視・空白の除去（trim）・正規表現としての等価判定・正規化を**一切行わない**。値の前後に空白があれば（`''' ^apps/web/\.next/'''` 等）**不合格**とする。配列の角括弧の内側で要素の**外**に置かれた空白（`[ '''^apps/web/\.next/''' ]`）は TOML の記法上の空白であり値ではないため、許してよい |
| d-1-d | **禁止パターンを列挙する方式（`\|` を禁じる・`.*` を禁じる 等）で塞がない。** それは 11-9-c → 旧 12-2-d と2度繰り返した「内容側の担保をベクタの列挙へ委譲する」誤りの3度目になる。**許可する文字列を1つに固定する側で書く** |
| d-1-e | **この値を差し替えることは「許可集合の変更」であり、12-7-a のとおり人間の承認が要る。** 実装工程・レビュー工程が独断で差し替えない。差し替えるときは**本仕様（d-1-a）を先に更新**し、その値が意図した範囲であることを 11-4 / 12-4 の**意味の検証**で確かめる |

##### 12-2-d-2. `paths` 行に行末コメントを置かない（2026-08-18 決定。W-a の解消）

**仕様と実装が矛盾していた事実を残す。** 旧 12-2-a は行末コメントを一律に許可し、旧 12-3-j は「正常形の**各行**に行末コメントを付けたもの」を**合格**と定めていた。しかし実測では、`paths` 行に行末コメントを付けると既存検査の値の切り出しが失敗し、`11-4 の本番適用` と `12-4 の本番適用` の2件が **FAIL** する。**仕様どおりに書くと検査が赤くなる**状態だった。

| # | 要求 |
|---|---|
| d-2-a | **`paths` 行には行末コメントを置かない。** 置かれていた場合は**不合格**とする（12-3-r） |
| d-2-b | **`paths` 行以外**（`[extend]` / `useDefault` / `[[allowlists]]` の各行）の行末コメントは**従来どおり許す**（12-3-j） |
| d-2-c | **寄せ先を「許さない」側にした理由。** 完全一致（d-1）の比較対象は**値**であり、`paths` 行から値を一意に切り出せることが前提になる。行末コメントを許すと切り出しに構文解析が要り、**引用符内の `#` とコメント開始の `#` を取り違える**という新しい抜けの系統（12-2-f が既に警告している形）を作る。これは「内容側の担保を曖昧にする」という C-3 と同じ方向であり、**便宜のために攻撃面を広げることになる**。`.gitleaks.toml` に理由を書く必要は**行頭コメント**で満たせる（11-10-c が求めるのは「理由1〜2行と本仕様へのリンク」であり、行末コメントを要求していない） |
| d-2-d | **これは許可集合を「狭める」変更**であり、12-7-a が人間の承認を要すると定める「足す」方向ではない。**実装（値の切り出し）を直させる選択は採らない** |
| d-2-e | 違反時のメッセージは**当該行（`paths` 行）と、行末コメントが許可外である旨**を出す（12-6-c） |

##### 12-2-i. 「ちょうど1つ」は出現回数で数える（2026-08-18 決定。Info-3 の解消）

**旧 2-c / 2-d は「ちょうど1つ」が何を数えるのかを決めていなかった。** テーブルの個数（2-b）は数えていたが、キーについては「**有効な行を1つ見たか**」という真偽しか要求しておらず、**同じキーを2行書く形（重複キー行）が構造検査を素通りしていた**。現在この形を赤くしているのは gitleaks / TOML パーサの**パースエラー**であって、構造検査ではない。**パーサ任せの保護を、検査側の保護へ置き換える**（12-5-a が「パースエラーを捕捉の根拠にしない」と定める趣旨と同じ）。

| 検査した fixture | 構造検査の違反件数（実測 2026-08-18） | `tomllib.loads()` |
|---|---|---|
| `[[allowlists]]` 内に `paths` 2行・2行目の値が既定値と**異なる** | 1件（12-2-d-1 の完全一致が捕捉。ただし**重複そのものは見ていない**） | parse ERROR |
| `[[allowlists]]` 内に `paths` 2行・**両方とも既定値と完全一致** | **0件（素通り）** | parse ERROR |
| `[extend]` 内に `useDefault = true` 2行 | **0件（素通り）** | parse ERROR |

| # | 要求 |
|---|---|
| i-a | **数える対象は `useDefault` と `paths` の両方。** 実測のとおり両方に同じ穴があり、片方だけを数える実装にしない |
| i-b | **出現回数がちょうど1でなければ不合格。** 0件（不在。従来どおり違反）と2件以上（重複キー行）を**いずれも**違反とする。**テーブルの個数（2-b）とは別の数え方**であり、テーブルが1つであることは重複キー行を排除しない |
| i-c | **2件目以降の値が既定値と完全一致していても不合格。** 「値が正しいから実害が無い」という理由で相殺しない。相殺を許すと**重複を許す形が1つ残り**、そこへ後から値の異なる行を足す弱体化が「1行の変更」で済む。ホワイトリスト型（12-1-a）は「許可された記述**だけ**であること」を要求しており、同じ記述の2度目は許可集合に無い |
| i-d | **記法をまたいで通算する。** 12-2-e が「ドット付きキーによる同等の記述も**テーブル内に書いたものと同じく**判定する」と定める以上、トップレベルの `allowlists.paths = ...` と `[[allowlists]]` 内の `paths = ...` は**同一キーの出現として合算**する。合計2件になる混在も不合格とする（12-3-x）。`extend.useDefault` と `[extend]` 内の `useDefault` も同様 |
| i-e | **重複の「形」を列挙して塞がない。** 「`paths` が2行あるとき」「2行の値が同一のとき」等を個別に列挙する方式を採らない。**数え方（出現回数がちょうど1）で書く**。12-2-d-1-d と同じ趣旨であり、列挙型は「まだ列挙していない形」を常に残す（12-1-b） |
| i-f | **実装は真偽フラグではなくカウンタで持つ。** 素通りの原因は、実装が `saw_valid_paths` / `saw_valid_usedefault` を真偽フラグでしか持たず、**2回目の代入が1回目を吸収していた**ことである。数えるのは「**有効な行を見たか**」ではなく「**当該キーが何件現れたか**」であり、**値や記法が許可外の行も出現回数には数える**（その行自体は別の違反として積まれる）。そうしないと「片方を許可外の形にすれば重複が1件に見える」抜けが残る |
| i-g | 違反時のメッセージには**2件目以降の行番号**と、当該キーが重複している旨を出す（12-6-c） |
| i-h | **これは許可集合を「狭める」変更**であり、12-7-a が人間の承認を要すると定める「足す」方向ではない（12-2-d-2-d と同じ切り分け）。合格と定めていた形（3-a / 3-b / 3-j）の期待値は**変えない**（12-3-z） |

##### 12-2-k-1. AC-11-11 の1件の値 — 完全一致で1つに固定する（2026-10-16 決定）

**許可集合を「足す」改定である**（12-2-d-2-d・12-2-i-h の「狭める」改定とは向きが逆）。12-7-a の手続き（人間の承認を得て、本仕様を先に改める）に従った（12-7-c）。**既存の許可は1つも広げていない** —— 2-a〜2-j の定めのうち変えたのは、2-b のテーブルの数（2つ → 4つ、足したのは本項の2テーブル）と、2-a に「2-k の6行にも行末コメントを置かない」を足したこと（狭める側）だけである。

| # | 要求 |
|---|---|
| k-1-a | **`[[rules]]` の `id` の値は文字列 `generic-api-key`、`[[rules.allowlists]]` の `condition` の値は文字列 `AND`**。いずれも TOML の**基本文字列**（`"..."`）で書き、引用符の内側がバイト列で完全一致すること（大文字小文字を同一視しない） |
| k-1-b | **`[[rules.allowlists]]` の `paths` は要素1個の配列で、要素は TOML のリテラル文字列**（`'''...'''` または `'...'`）、**値は `^apps/web/src/lib/lambda-client\.test\.ts$` とバイト列で完全一致**すること |
| k-1-c | **`[[rules.allowlists]]` の `regexes` は要素1個の配列で、要素は TOML のリテラル文字列、値は `apps/web/src/lib/lambda-client.test.ts` の検査 2-j の期待値の `Authorization` のうち `Signature=` に続く値（その字面が持つ値）とバイト列で完全一致**すること。**値を本仕様に書かない**（AC-11-11）。検査コードは比べる相手として同じ値の写しを1つ持つ（12-L8 (3)） |
| k-1-d | **比較の単位と対象は 12-2-d-1 の d-1-b・d-1-c と同じ**（配列の唯一の要素の文字列値を、trim・正規化・正規表現としての等価判定をせずにバイト列で比べる。角括弧の内側で要素の外に置かれた空白は許してよい）。**部分一致・前方一致で比べない** |
| k-1-e | **2-k の6行（`[[rules]]`・`id`・`[[rules.allowlists]]`・`condition`・`paths`・`regexes`）には行末コメントを置かない**（12-2-d-2-c と同じ理由。値を一意に切り出せることが完全一致の前提であり、理由は行頭コメントで書ける＝AC-11-10-c）。行頭のインデント（2-h）・ドット付きキーやインライン表による同等の記述（2-e）も、本項の6行に同じく掛かる |
| k-1-f | **禁止する値・形を列挙して塞がない**（12-2-d-1-d と同じ）。許可する値を1つに固定する側で書く |
| k-1-g | **k-1-a〜k-1-c の値を差し替えること、`paths` / `regexes` の要素を増やすことは許可集合の変更であり、12-7-a の人間の承認が要る**（AC-11-11-a・11-11-b）。差し替えるときは本項を先に更新し、パスの意味を AC-11-11-g のベクタで、効き方を AC-11-11-d の組で確かめる |
| k-1-h | **パスの意味の検証は 12-4 ではなく AC-11-11-g が持つ。** 12-4 はトップレベルの `[[allowlists]]` の `paths` についての定めであり、本項の `paths` へは広げも縮めもしない |

#### 12-3. 必須テストベクタ（fixture → 期待）

**「合格」= 検査が違反を1件も報告しない。「不合格」= 検査が違反を報告し、終了コードが非0になる。**

| # | fixture（`.gitleaks.toml` の内容） | 期待 | 根拠 |
|---|---|---|---|
| 3-a | 現行の正常形（`[extend] useDefault = true` + `[[allowlists]] paths = ['''^apps/web/\.next/''', '''^apps/web/\.open-next/''']` + **2-k の1件**のみ。**2026-10-16 改定。旧: 2-k の1件を含まない形**。旧形は 3-an で不合格。**2026-12-04 改定（AC-11-12）。旧: `paths` の要素が `.next` の1個だけの形**。旧形は 3-be で不合格） | **合格** | 12-2 |
| 3-b | リポジトリ直下の**実ファイル** `.gitleaks.toml` | **合格** | 回帰 |
| 3-c | 正常形の `[extend]` 内に `disabledRules = ["generic-api-key"]` を**1行足した**もの（**新しい `[extend]` テーブルを作らない**） | **不合格** | 12-2-c。**現行検査が素通りする形**。実害は全域の沈黙 |
| 3-d | 正常形に **2本目の `[[allowlists]]`** を足したもの | **不合格** | 12-2-b。現行検査が素通りする形 |
| 3-e | 正常形に `[[rules]]`（既存ルールと同じ `id` の上書きを含む）を足したもの | **不合格** | 12-2-b。**（2026-10-16 注記）2-k の1件とずれた形（`id` が別・`id` 以外のキーを持つ）のまま不合格**。fixture を 2-k の1件と一致させない |
| 3-f | 正常形に `[allowlist]`（**単数形・非配列**）を足したもの | **不合格** | 12-2-b。別スキーマでの allowlist 追加 |
| 3-g | 正常形に `[[rules]]` + `[[rules.allowlists]]`（ルール個別の迂回）を足したもの | **不合格** | 12-2-b。**（2026-10-16 注記）2-k の1件とずれた形（`paths` の値が別・`condition` と `regexes` を欠く）のまま不合格**。fixture を 2-k の1件と一致させない |
| 3-h | 正常形の `[[allowlists]]` に `regexes` または `stopwords` を足したもの | **不合格** | 12-2-d。**（2026-10-16 注記）トップレベルの `[[allowlists]]` の `regexes` は 2-k の1件とは別の場所であり、不合格のまま** |
| 3-i | 正常形に**トップレベルのドット付きキー** `extend.disabledRules = ["generic-api-key"]` を足したもの | **不合格** | 12-2-e。記法違いの抜けを塞ぐ |
| 3-j | 正常形の **`paths` 行以外**の各行に**行末コメント**を付けたもの（例: `useDefault = true  # 理由`） | **合格** | 12-2-a / 2-d-2-b / 2-f。誤検知しないこと。**2026-08-18 訂正**（旧: 「各行に」。`paths` 行を含めると実装が FAIL し、仕様と実装が矛盾していた。12-2-d-2）。**（2026-10-16 注記）「各行」は 2-d-2-b が挙げる3行（`[extend]` / `useDefault` / `[[allowlists]]`）を指し、2-k の6行を含まない**（2-k の6行に付けた形は 3-ar / 3-as で不合格） |
| 3-k | リポジトリ直下に `.gitleaksignore` が存在する状態 | **不合格** | 12-2-g |

##### 12-3 の追加ベクタ（2026-08-18。完全一致・不在・行末コメントの検証）

**期待値はいずれも「不合格」である。** 3-l は往復4で **26/26 通過（素通り）が実測された**形、3-m は**同型だが未実測**の形（実測の有無で必須度を変えない。12-2-d-1-d のとおり値を数え上げないため、同型は代表ベクタで足りる）、3-n は**往復4の M1 の回帰**である。

| # | fixture（`.gitleaks.toml` の内容） | 期待 | 根拠 |
|---|---|---|---|
| 3-l | 正常形の `paths` の値を **`^apps/web/\.next/\|^infra/prod`**（選択肢の追加）に置換 | **不合格** | 12-2-d-1-a。**現行検査が素通りする形（C-3）**。対照実験で `leaks found: 2` → `1`。`\|^\.github/` / `\|\.env` も**同型**であり、本ベクタが代表する（禁止パターンを列挙しないため、選択肢の中身を数え上げない。12-2-d-1-d） |
| 3-m | 正常形の `paths` の値を **`^apps/web/\.next/.*`**（末尾の緩和）に置換 | **不合格** | 12-2-d-1-a。11-4 の11本の判定を**変えない**ため、ベクタ列挙型の検査では捕捉できない形 |
| 3-n | 正常形の `paths` の値を **`apps/web/\.next/`**（`^` 欠落）に置換 | **不合格** | 12-2-d-1-a。**往復4の M1 の回帰**。12-4-d が要求する「`^` を削った fixture」と**同一のもの**であり、両者を別々に用意しない |
| 3-o | 正常形から **`[extend]` ブロックごと削除**したもの（`[[allowlists]]` のみ） | **不合格** | 12-2-b。**W-b**。既定ルールが全滅して何も検出しないのに緑になる形（11-2 の最悪の失敗モード） |
| 3-p | `[extend]` は残し、**`useDefault = true` の行だけを削除**したもの | **不合格** | 12-2-c。3-o と同じ実害に別経路で到達する形 |
| 3-q | 正常形から **`[[allowlists]]` ブロックごと削除**したもの（`[extend]` のみ） | **不合格** | 12-2-b。実害の向きは逆（検査が厳しくなる側）だが、**除外範囲の変更は人間の決定事項**であり機械が黙って通さない（2-b 補足） |
| 3-r | 正常形の **`paths` 行に行末コメント**を付けたもの（例: `paths = ['''^apps/web/\.next/''']  # 理由`） | **不合格** | 12-2-d-2-a。**W-a**。旧 3-j はこれを合格としており、仕様と実装が矛盾していた |
| 3-s | 正常形の `paths` の値の**前後に空白**を入れたもの（例: `''' ^apps/web/\.next/'''`） | **不合格** | 12-2-d-1-c。**比較の単位が「trim 後」ではなくバイト列であること**を確かめる対照 |
| 3-t | 正常形の各行に**行頭のインデント**を付けたもの | **不合格** | 12-2-h。記法違いの抜けを塞ぐ（12-2-e と同じ趣旨） |

##### 12-3 の追加ベクタ（2026-08-18。重複キー行 = Info-3 の検証）

**3-u〜3-y は「不合格」、3-z は「合格」を期待する。** 本群の fixture は**TOML として構文不正**（重複キーは TOML 仕様が禁じる）であり、`tomllib.loads()` と gitleaks は**必ず**パースに失敗する。したがって**合否は構造検査の単体呼び出しで測る**（測り方は 12-5-d。パースエラーで落ちたことを検査の成功と数えない）。

| # | fixture（`.gitleaks.toml` の内容） | 期待 | 根拠 |
|---|---|---|---|
| 3-u | 正常形の `[[allowlists]]` 内に **`paths` 行を2行**置き、**両方とも値が既定値と完全一致**するもの | **不合格** | 12-2-i-b / i-c。**現行検査が素通りする形（実測 0 件）**。値の一致で相殺しないことを確かめる |
| 3-v | 正常形の `[[allowlists]]` 内に **`paths` 行を2行**置き、**2行目の値だけ既定値と異なる**もの（例: `^apps/web/\.next/\|^infra/prod`） | **不合格** | 12-2-i-b。現行でも 12-2-d-1 で1件は捕捉されるが、**捕捉の根拠が「重複」ではなく「値の不一致」だけ**だった。重複としても違反が積まれること（違反2件）を確かめる |
| 3-w | 正常形の `[extend]` 内に **`useDefault = true` を2行**置いたもの | **不合格** | 12-2-i-a / i-b。**現行検査が素通りする形（実測 0 件）**。`paths` 側だけを直して終わらせないための対 |
| 3-x | 正常形（`[[allowlists]]` 内に `paths` 1行）に加えて、**トップレベルのドット付きキー `allowlists.paths = ['''^apps/web/\.next/''']`** を置いたもの（トップレベルのキーはテーブル見出しの**前**にしか書けないため、`[[allowlists]]` より前に置く） | **不合格** | 12-2-i-d。**記法をまたいで通算する**こと（合計2件）を確かめる。12-2-e の同一視の帰結であり、記法違いの抜けを作らない |
| 3-y | 正常形の `[[allowlists]]` 内に **`paths` 行を2行**置き、**1行目を許可外の形**（例: 値が既定値と異なる／行末コメント付き）にしたもの | **不合格** | 12-2-i-f。**許可外の行も出現回数に数える**こと（「片方を壊せば重複が1件に見える」抜けが無いこと）を確かめる |
| 3-z | **3-a（正常形）・3-b（リポジトリ直下の実ファイル `.gitleaks.toml`）・3-j（`paths` 行以外の行末コメント）の期待値は「合格」のまま**であること | **合格** | 12-2-i-h。本変更は許可集合を**狭める**ものであり、**合格と定めていた形を不合格にしない**（回帰。既存ベクタを置き換えず、期待値が変わらないことを明示する） |

##### 12-3 の追加ベクタ（2026-10-16。AC-11-11 の1件 = 2-k / 2-l の検証）

**既存ベクタの期待値は1つも変えない**（3-a・3-b・3-j は合格、それ以外は不合格のまま）。fixture の組み方を次のとおり定める。

| # | 要求 |
|---|---|
| 3-fx-a | **12-3 の「正常形」は 12-2 の許可集合どおりの形を指し、2-k の1件を含む**（3-a）。**既存の不合格ベクタ（3-c〜3-y）の fixture も、2-k の1件を含む正常形から組む。** 各ベクタが意図した1つの理由だけで落ちるようにし、「2-k の1件の不在」という別の違反で落ちて判別力を失わないようにする（既存 fixture の行番号を保つため、2-k の1件は fixture の末尾に置いてよい） |
| 3-fx-b | **値を含む fixture は、検査コードが持つ1つの写し（12-2-k-1-c）から実行時に組み立てる。** 変異（値の置換・切り詰め）も実行時に写しから作り、値の写しを fixture ごとに増やさない（AC-11-11-c） |
| 3-fx-c | 3-ba〜3-bd は重複キー行であり、12-5-d の例外に当たる。**合否は構造検査の単体呼び出しの違反件数で測り**、Red / Green も 12-5-e のとおり測る |

| # | fixture（`.gitleaks.toml` の内容） | 期待 | 根拠 |
|---|---|---|---|
| 3-aa | 正しい形。**3-a と同一の fixture**（別に用意しない）。あわせて 3-b（実ファイル） | **合格** | 2-k / 12-2-k-1。陽性対照 |
| 3-ab | 3-a の `regexes` の値の**1文字を別の16進文字に置き換えた**もの（長さを保つ） | **不合格** | k-1-c / k-1-d。長さだけ・形式だけを見る実装を落とす |
| 3-ac | 3-a の `regexes` の値の**末尾1文字を削った**もの（正しい値の部分文字列） | **不合格** | k-1-d。部分一致・前方一致で比べる実装を落とす |
| 3-ad | 3-a の `[[rules.allowlists]]` の `paths` の値を `^apps/web/src/lib/`（ディレクトリへの拡大）に置き換えたもの | **不合格** | k-1-b |
| 3-ae | 3-a の `[[rules.allowlists]]` の `paths` の値から**末尾の `$` を欠いた**もの | **不合格** | k-1-b。`lambda-client.test.tsx` 等を巻き込む形 |
| 3-af | 3-a から **`condition` 行を削除**したもの | **不合格** | 2-k（不在）。`AND` でなくなると、`paths` と `regexes` の一方だけで除外が効きうる |
| 3-ag | 3-a の `condition` の値を `"OR"` にしたもの | **不合格** | k-1-a |
| 3-ah | 3-a の `condition` の値を `"and"`（小文字）にしたもの | **不合格** | k-1-a。大文字小文字を同一視しないこと |
| 3-ai | 3-a に **2-k の1件（`[[rules]]` と `[[rules.allowlists]]`）をもう1組**、内容を同一のまま足したもの | **不合格** | 2-b（`[[rules]]` が2つ）。内容の一致で相殺しない（2-i-c と同じ趣旨） |
| 3-aj | 3-a の同じ `[[rules]]` の下に、**2本目の `[[rules.allowlists]]`** を内容同一で足したもの | **不合格** | 2-b |
| 3-ak | 3-a の `id` の値を `"aws-access-token"` にしたもの | **不合格** | k-1-a |
| 3-al | 3-a の `[[rules]]` に `regex = '''x^'''` を足したもの | **不合格** | 2-k。既定ルールの検出を殺す形（3-e と同じ実害） |
| 3-am | 3-a の `[[rules.allowlists]]` に `regexTarget = "line"` を足したもの | **不合格** | 2-k。照合の対象を広げる形 |
| 3-an | 3-a から **2-k の1件（`[[rules]]` と `[[rules.allowlists]]`）ごと削除**したもの（2026-10-16 改定前の 3-a の形） | **不合格** | 2-b（不在）。2-b 補足と同じ理由（範囲の変更は人間の決定事項） |
| 3-ao | 3-a から **`[[rules.allowlists]]` ブロックだけ削除**したもの（`[[rules]]` の `id` は残す） | **不合格** | 2-b（不在） |
| 3-ap | 3-a の `regexes` を**要素2個**（正しい値と、別の16進64文字）にしたもの | **不合格** | k-1-c（要素1個） |
| 3-aq | 3-a の `[[rules.allowlists]]` の `paths` を**要素2個**（正しい値と `^apps/web/src/lib/x\.ts$`）にしたもの | **不合格** | k-1-b（要素1個） |
| 3-ar | 3-a の **`regexes` 行に行末コメント**を付けたもの | **不合格** | k-1-e |
| 3-as | 3-a の **`id` 行に行末コメント**を付けたもの | **不合格** | k-1-e。値を持つ行のうち、完全一致の対象が配列でない行の代表 |
| 3-at | 3-a の `regexes` の値の**前後に空白**を入れたもの | **不合格** | k-1-d（trim しない） |
| 3-au | 3-a の `[[rules.allowlists]]` の `paths` の値の**前後に空白**を入れたもの | **不合格** | k-1-d |
| 3-av | 3-a の **2-k の6行に行頭のインデント**を付けたもの（他の行はそのまま） | **不合格** | k-1-e / 2-h |
| 3-aw | 3-a の `[[rules.allowlists]]` 見出しを置かず、`[[rules]]` 内に **`allowlists.condition` / `allowlists.paths` / `allowlists.regexes` のドット付きキー**で同じ値を書いたもの | **不合格** | 2-e |
| 3-ax | 3-a の `[[rules.allowlists]]` 見出しを置かず、`[[rules]]` 内に **`allowlists = [{ condition = "AND", paths = [...], regexes = [...] }]` のインライン表**で同じ値を書いたもの | **不合格** | 2-e |
| 3-ay | 3-a の `[[rules]]` と `[[rules.allowlists]]` を置かず、**トップレベルに `rules = [{ id = "generic-api-key", allowlists = [{ ... }] }]`** で同じ値を書いたもの（トップレベルのキーはテーブル見出しの前に置く） | **不合格** | 2-e |
| 3-az | 3-a の `[[rules.allowlists]]` の `paths` と `regexes` を、**基本文字列（`"..."`）で、解釈後の値が正しい値と一致するように**書いたもの | **不合格** | k-1-b / k-1-c（リテラル文字列に限る） |
| 3-ba | 3-a の `[[rules]]` 内に **`id` 行を2行**（同一の値）置いたもの | **不合格** | 2-l（重複キー行。12-5-d） |
| 3-bb | 3-a の `[[rules.allowlists]]` 内に **`condition` 行を2行**（同一の値）置いたもの | **不合格** | 2-l |
| 3-bc | 3-a の `[[rules.allowlists]]` 内に **`paths` 行を2行**（同一の値）置いたもの | **不合格** | 2-l |
| 3-bd | 3-a の `[[rules.allowlists]]` 内に **`regexes` 行を2行**（同一の値）置いたもの | **不合格** | 2-l |

**3-a・3-b が合格すること自体が、2-l の「`[[allowlists]]` の `paths` と `[[rules.allowlists]]` の `paths` を合算しない」の検査を兼ねる**（合算する実装は 3-a・3-b を不合格にする）。

##### 12-3 の追加ベクタ（2026-12-04。AC-11-12 の `apps/web/.open-next/` = 2-d / 2-d-1 の2要素の検証）

**既存ベクタの期待値は1つも変えない**（3-a・3-b・3-j・3-aa は合格、それ以外は不合格のまま）。fixture の組み方を次のとおり定める（**仕様工程の定め**）。

| # | 要求 |
|---|---|
| 3-fx-d | **12-3 の「正常形」の `[[allowlists]]` の `paths` は、12-2-d-1-a の2要素の並びである**（3-a）。既存の不合格ベクタ（3-c〜3-bd）の fixture も、この正常形から組む（3-fx-a と同じ理由。「2個目の要素の不在」という別の違反で落ちて判別力を失わないようにする） |
| 3-fx-e | **既存ベクタのうち「`paths` の値を置換する」もの（3-l・3-m・3-n・3-s）は、1個目（`.next`）の要素を置換し、2個目はそのまま残す。** 既存ベクタの例示で `paths` の値を `.next` の1要素で書いているもの（3-r・3-x 等）は、正常形の2要素の値に読み替える。いずれも期待値は変えない |
| 3-fx-f | **2個目（`.open-next`）の要素について、既存の 3-l・3-m・3-n・3-s と同型の変異を、下の 3-bf〜3-bi が持つ。** 1個目だけを比べ、2個目を比べない実装を落とすためである |

| # | fixture（`.gitleaks.toml` の内容） | 期待 | 根拠 |
|---|---|---|---|
| 3-be | 3-a の `paths` を **`.next` の1要素だけ**にしたもの（2026-12-04 改定前の 3-a の形） | **不合格** | 12-2-d / d-1-a（要素数）。範囲の変更は人間の決定事項（2-b 補足と同じ理由） |
| 3-bf | 3-a の2個目の値を **`^apps/web/\.open-next/\|^infra/prod`**（選択肢の追加）に置換 | **不合格** | d-1-a。3-l と同型 |
| 3-bg | 3-a の2個目の値を **`^apps/web/\.open-next/.*`**（末尾の緩和）に置換 | **不合格** | d-1-a。3-m と同型。11-12-c の判定を変えない形 |
| 3-bh | 3-a の2個目の値を **`apps/web/\.open-next/`**（`^` 欠落）に置換 | **不合格** | d-1-a・12-4-a。3-n と同型。12-4-d の `.open-next` 側の fixture と同一のもの |
| 3-bi | 3-a の2個目の値の**前後に空白**を入れたもの | **不合格** | d-1-c。3-s と同型 |
| 3-bj | 3-a の `paths` に **3個目の要素**（`^infra/prod/`）を足したもの | **不合格** | d-1-a（要素数） |
| 3-bk | 3-a の `paths` の**2つの要素の順序を入れ替えた**もの | **不合格** | d-1-a（順序） |
| 3-bl | 3-a の `paths` を **`.next` の要素を2個**並べたもの（`.open-next` を欠く） | **不合格** | d-1-a。要素数だけを見る実装を落とす |
| 3-bm | 3-a の `paths` を **1要素 `^apps/web/\.(next\|open-next)/`** にしたもの | **不合格** | d-1-a / d-1-d。選択肢で併せる形（AC-11-12「形」） |
| 3-bn | 3-a の `paths` を `.next` の1要素に戻し、**2本目の `[[allowlists]]`** に `paths = ['''^apps/web/\.open-next/''']` を置いたもの | **不合格** | 2-b（`[[allowlists]]` が2つ）。テーブルを分ける形（AC-11-12「形」） |
| 3-bo | 3-a の `paths` の配列を**要素ごとに改行**して書いたもの（値・順序は正しい） | **不合格** | d-1-b（1行に書く） |
| 3-bp | 3-a の2個目の要素を **基本文字列（`"..."`）で、解釈後の値が正しい値と一致するように**書いたもの | **不合格** | 2-d（リテラル文字列に限る）。3-az と同型 |

#### 12-4. `paths` の正規表現に先頭アンカーがあること

**本節は 2026-08-18 に完全一致（12-2-d-1）を導入した後も存置する。縮小も削除もしない。** 理由は 4-f。

| # | 要求 |
|---|---|
| 4-a | **`paths` の正規表現が `^` による先頭アンカーを持つことを検査する。** `apps/web/\.next/` というプレフィックス文字列が保持されていても、**アンカーが無ければ不合格**とする。<br>**（2026-08-18 追記）この要求は 12-2-d-1 の完全一致に厳密に包含される**（アンカーを欠いた値は既定値と完全一致しないため、12-2-d だけでも不合格になる）。**包含されることは要求を弱める根拠にならない**（4-f）。本項は引き続き有効であり、**アンカーの欠落は 12-2-d と 12-4-a の両方で不合格**になる |
| 4-b | 判定はアンカーの**有無を静的に見るだけで済ませない。** 次の**位置ずれベクタ**をパス判定に加える（11-4 の表は**変更しない**。11-4 のどのパスも位置ずれを含まないため、`^` を削っても 11-4 は全件通る = これが素通りの原因だった） |
| 4-c | 位置ずれベクタ: `vendor/apps/web/.next/prerender-manifest.json` → **不一致**／`x/apps/web/.next/a.json` → **不一致**／`../apps/web/.next/a.json` → **不一致**／`apps/web/.next/prerender-manifest.json` → **一致**（対照） |
| 4-c-2 | **（2026-12-04 追加。AC-11-12）4-a〜4-d は `paths` の各要素に掛ける。** 2個目（`.open-next`）の位置ずれベクタ: `vendor/apps/web/.open-next/a.json` → **不一致**／`x/apps/web/.open-next/a.json` → **不一致**／`../apps/web/.open-next/a.json` → **不一致**／`apps/web/.open-next/a.json` → **一致**（対照） |
| 4-d | **`^` を削った fixture が 4-c で不合格になること**を、正常形が合格することと**対で**確かめる（片方だけでは検査が効いているか分からない。11-6-a と同じ設計）。**（2026-12-04 追加）2個目の要素についても、`^` を削った fixture（3-bh）が 4-c-2 で不合格になることを、正常形と対で確かめる** |
| 4-e | **11-3-f との衝突は停止条件。** 11-3-f はパスが絶対で評価されると**実測された場合に限り** `(^|/)apps/web/\.next/` を許すが、この形は 4-c の `vendor/apps/web/.next/...` に**一致してしまい**、4-c と両立しない。現行実装は `^apps/web/\.next/` で 11-4 / 11-6 とも緑であり、**相対パスで評価されることが実証済み**なので 11-3-f は発動していない。将来 11-3-f を発動させる必要が生じた場合は、**どちらを優先するかを推測で決めず、AC-8-3 / 11-9-a に従って停止し人間へ上げる** |
| 4-e-2 | **（2026-08-18 追記）完全一致（12-2-d-1）を入れた後の 11-3-f の扱い。** 許可値が `^apps/web/\.next/` の1つに固定されたため、**`(^\|/)apps/web/\.next/` は 12-2-d-1-a に照らして不合格**になる。すなわち 11-3-f は「実装工程が実測を根拠に独断で採ってよい選択肢」**ではなくなり**、発動には **12-2-d-1-a の許可値の差し替え = 12-7-a の人間の承認**が要る。<br>**これは 11-3-f を弱めるのではなく、発動経路を人間の承認に一本化する強化である。** 4-e が定めた停止条件（推測で決めず人間へ上げる）は、これまで規律だけで守られていたが、完全一致によって**機械が強制する**（AI が黙って書き換えると検査が赤くなる）。11-3-f の「それ以外の緩め方をしない」は据え置く |
| 4-f | **（2026-08-18 追記）12-4 を削除・縮小しない理由。** 4-a が 12-2-d-1 に包含されることは事実だが、次の3点は完全一致では代替できない。<br>**(1) 意味の検証は完全一致にはできない。** 完全一致が担保するのは「値が固定の1つであること」だけで、「**その1つが意図した範囲を表しているか**」は判定しない。許可値を人間が差し替えるとき（12-2-d-1-e）に、新しい値が正しい範囲かを実際の正規表現エンジンで確かめるのは 4-c の位置ずれベクタと 11-4 の表**だけ**である。ここを消すと、差し替え時に**根拠が消える**。<br>**(2) 4-e / 4-e-2 の停止条件が本節に載っている。** 節ごと消すと 11-3-f との衝突の整理と停止条件が失われる（**停止条件の弱体化にあたるため、削除は不可**）。<br>**(3) 対で確かめる設計（4-d）は多層防御として残す。** 完全一致の検査コード自体が壊れた・値の切り出しに失敗した場合に、位置ずれベクタが独立に赤くなる。<br>**ただし本節を「捕捉の主たる根拠」に格上げしない。** 捕捉の根拠は 12-2 のホワイトリスト（12-2-d-1 を含む）にあり、**ベクタを増やすことでホワイトリストを緩める代償にしない**（12-L4 と同じ） |

#### 12-5. TOML のパースエラーを捕捉の根拠にしない

| # | 要求 |
|---|---|
| 5-a | 合否は **`.gitleaks.toml` の記述に対する検査**で決める。「gitleaks が設定を読めずに落ちた」ことを**捕捉の根拠にしない** |
| 5-b | 具体例（実測に基づく申し送り）: `disabledRules` を**別の `[extend]` テーブル**として追記すると、TOML のテーブル重複エラーで**設定の読み込み自体が失敗**して検査は落ちる。しかしそれは**検査が捕捉したのではなく TOML パーサが落ちているだけ**である。**既存の `[extend]` テーブル内に1行書かれた場合**（3-c。TOML として妥当であり、現行検査を素通りする形）を捕捉できることを必須とする |
| 5-c | 12-3 の**不合格 fixture は原則として TOML として妥当な形で書く。** パースエラーで落ちる形を捕捉の証拠に使わない |
| 5-d | **（2026-08-18 追加）5-c の「原則」の例外は、重複キー行（12-2-i / 12-3-u〜3-y）だけである。** 重複キーは **TOML 仕様が禁じており、妥当な形では書けない**（`tomllib.loads()` は必ず ERROR、gitleaks も設定の読み込みに失敗する）。この群に限り TOML として構文不正な fixture を置いてよいが、**合否は `collect_structure_violations()` 相当の構造検査を単体で呼び出し、その違反件数で測る**。「gitleaks が落ちた」「パーサが ERROR を返した」ことを**合格の証拠にしない**。この例外は重複キー行以外へ広げない。**（2026-10-16 挿入）2-l の重複キー行（12-3-ba〜3-bd）も同じ例外に含める**（重複キー行であり、例外を重複キー行の外へ広げるものではない） |
| 5-e | **（2026-08-18 追加）Red / Green の測り方。** 5-d の fixture では、**実装前（Red）に構造検査の違反件数が 0 件であること**、**実装後（Green）に 1 件以上になること**を、いずれも**構造検査の単体呼び出しで**確かめる。テスト全体の終了コードで測ると、パースエラー由来の失敗と検査の捕捉を**区別できない**。往復4で実際に誤認しかけた失敗モードであり、**「赤くなった」だけでは検査が効いている証拠にならない**（11-6-a / 12-4-d の「対で確かめる」と同じ設計） |

#### 12-6. 置き場所・実行

| # | 要求 |
|---|---|
| 6-a | **新しい make ターゲットを増やさない**（11-6-e / AC-4-6 と同じ理由）。既存の `.github/scripts/test-gitleaks-allowlist.sh`（`make test-scripts` から呼ばれる）へ合流させる |
| 6-b | 本 AC の検査は**静的検査**であり、**11-6 の動的検査（`useDefault` が実際に効いているかの対）を置き換えない。** 両方が走ること（静的だけでは綴り・配置が効いているか分からない = 11-6-d、動的だけでは 12-3 の3経路を素通りする = 11-9-c） |
| 6-c | 違反時のメッセージには**どの行のどの記述が許可外か**を出す（弱体化の再発時に、何を戻せばよいかが分かること） |

#### 12-7. 許可集合を広げるには人間の承認が要る

| # | 要求 |
|---|---|
| 7-a | **12-2 の許可集合に項目を足すことは「検査の弱体化」**であり、**11-9-a と同じ扱い**とする。AI が独断で行わない。「設定に1キー足したいから許可集合も足す」は、弱体化と改善の区別がつかない典型である |
| 7-b | 本 AC は **gitleaks 8.30.1** の設定スキーマに依存する（11-10-a と同じ）。版を上げるときは 11-10-b に従い、**12-3 のベクタも実測し直す** |
| 7-c | **（2026-10-16 追加）12-2-k の1件は 7-a の手続きに従って足した。** 人間が明示選択で承認し（2026-10-16、Issue #54。経緯は AC-11-11）、**許可集合の変更は本仕様の改定を先に置き**、`.gitleaks.toml`（D 節の決定に基づく変更が、本改定より前に作業ツリーで先行していた）と検査をその後にこの形へ合わせる順とした。**以後この1件の値・要素数・形を変えるときも 7-a に従う**（12-2-k-1-g）。2-i の期待値の Signature が検知された場合も同じ（AC-11-11-b） |
| 7-d | **（2026-12-04 追加）12-2-d-1-a の2個目の要素（`^apps/web/\.open-next/`）は 7-a の手続きに従って足した。** 人間が明示選択で承認し（2026-12-04、#192。経緯は AC-11-12）、許可集合の変更は本仕様の改定（`docs:` コミット）を先に置き、`.gitleaks.toml` と検査をその後に合わせる順とする。**以後この並びの値・要素数・順序を変えるときも 7-a に従う** |

#### AC-12 の限界 — この検査が意味しないこと

| # | 内容 |
|---|---|
| 12-L1 | **「将来広げられないこと」は保証しない。** 検査コードや 12-3 のベクタごと書き換える変更は機械では止まらない（11-L5 と同じ。11-9-a / 12-7-a の規律が最終防衛線） |
| 12-L2 | 検査対象は **`.gitleaks.toml` の記述と `.gitleaksignore` の不在**だけである。**それ以外の経路からの弱体化は見ない。** 例: `make scan-secrets` の引数変更（`--config` の差し替え・`--no-git` 等の付与）、CI ワークフロー側での検査のスキップ、ソース中の `gitleaks:allow` インラインコメント、環境変数による設定 |
| 12-L3 | 本 AC は**除外の範囲が正しいこと**を担保しない。範囲は 11-3 / 11-4 が見る。本 AC が見るのは「**範囲を定める記述以外のものが混ざっていないこと**」である |
| 12-L4 | 12-3 の不合格 fixture が捕捉されることは、**未知の弱体化が捕捉されること**を意味しない。捕捉の根拠はベクタの列挙ではなく **12-2 のホワイトリスト**にある。**ベクタを増やすことでホワイトリストを緩める代償にしない** |
| 12-L5 | **（2026-08-18 追加）完全一致（12-2-d-1）にしても残る抜け道。過小に書かない。** 完全一致が終わらせたのは「**`.gitleaks.toml` の `paths` の値を書き換えるだけで除外範囲を広げられる**」という系統**だけ**である。以下はいずれも**残っている**。<br>(1) **許可値そのものの差し替え。** 12-2-d-1-a の値と検査コード側の期待値を**同時に**書き換えれば緑になる。「その1つが何であるべきか」の正解は本仕様（`docs/`）にしかなく、担保は 12-7-a の規律と**差分レビュー**だけである（12-L1 と同じ）。<br>(2) **検査コード・fixture ごとの書き換え**（12-L1）。<br>(3) **`.gitleaks.toml` の外からの弱体化**（12-L2 の全項が有効）: `make scan-secrets` の**引数変更**（`--config` の差し替え・`--no-git` 等の付与）、**CI ワークフロー側での検査のスキップ**、ソース中の **`gitleaks:allow` インラインコメント**、**環境変数**による設定。**これらは完全一致では1件も止まらない。**<br>(4) **`.gitignore` の連動**（11-L2）。除外の許容根拠である「コミット経路が無いこと」が崩れても、この検査は赤くならない。<br>(5) **検出能力そのものの限界**（11-L4）。gitleaks はパターン検出であり、未知の形式・伏せられた値は捕まえない |
| 12-L6 | **（2026-08-18 追加）完全一致は「範囲が正しいこと」を担保しない。** 見ているのは「値が固定の1つであること」だけで、**その1つが意図した除外範囲を表しているか**は判定しない（12-L3 と同じ切り分け）。範囲の意味は 11-4 の表と 12-4-c の位置ずれベクタが見る。**したがって 11-4 / 12-4 を「冗長だから」と削らない**（11-4 表下の注記 / 12-4-f） |
| 12-L7 | **（2026-08-18 追加）重複キー行の捕捉（12-2-i）が増やす保護を過大に書かない。** 重複キーは TOML 仕様違反であり、**現状でも gitleaks は設定を読めずに落ちる**。したがって 12-2-i が増やすのは「**その赤が構造検査自身のものであること**」＝ **パーサの挙動へ依存しないこと**の一点である（12-5-a と同じ趣旨）。「重複キーで除外が広がる実害を止めた」ではない。逆に、パーサ任せのままにすると、**gitleaks / TOML 実装の版が重複キーを許す挙動へ変わった場合に、静かに素通りへ戻る**（版依存は 11-10-b / 12-7-b）。本項が担うのはその一点であり、それ以上ではない |
| 12-L8 | **（2026-10-16 追加）12-2-k の1件（AC-11-11）の限界。過小に書かない。**<br>(1) **除外されるのは、そのファイル（`apps/web/src/lib/lambda-client.test.ts`）での、その値の `generic-api-key` の検知だけである。** ただしその範囲では「安全になった」のではなく「見なくなった」（11-L6）。<br>(2) **値と検査側の期待値を同時に書き換えれば緑になる。** 12-L5 (1) と同型であり、担保は 12-7-a の規律と差分レビューだけである。<br>(3) **値の写しはテストの字面・`.gitleaks.toml`・検査コードの3か所に分かれ、3か所が一致していることは機械で確かめられない。** 構造検査が見るのは `.gitleaks.toml` と検査コードの写しの一致だけであり、テストの字面（正解の出所）と揃っていることは見ない。<br>(4) **`regexes` の値はアンカーを持たないため、そのファイルの中で、この値を部分に含む検知も除外される。** `bff-wiring.md` D 節の限界 (ii)（この値を部分に含まない別の値は引き続き検知される）は、除外される範囲を本項に委ねる。<br>(5) **`[[rules]]` を `id` だけで書いた形が既定ルールへ合流し、検出を殺さないことは、構造検査では分からない。** 担保は AC-11-11-d の動的検査であり、gitleaks の版に依存する（11-10-b / 7-b）。<br>(6) **`[[rules]]`・`[[rules.allowlists]]` のどちらかの不在を違反にする判定は、単独では判別できない。** 見出しが無い形は、必ずキーの出現回数か、キーの所属先（許可外のテーブルに属するキー）の違反でも捕まるため、この判定を潰してもテストでは検知されない。**判定は検査本体に残す**（2026-10-16、人間の明示選択、Issue #54）。根拠の実測（記録）は **orchestrator 経由の tester 報告（2026-10-16、Issue #54）による。本仕様の側では測り直していない。** 同報告では、`[[rules]]` の不在を違反にする判定と `[[rules.allowlists]]` の不在を違反にする判定を、それぞれ単独で潰した場合も、この2つを同時に潰した場合も、88 件すべて ok だった（他の判定と同時に潰した測定は無い） |

### AC-13. ルートレイアウトの `<html>` は `lang="ja"` で画面の言語を示す

**2026-10-14 に人間が確定した決定（Issue #116）。** 画面の文言は日本語なので、ルートレイアウトが描く `<html>` 要素の `lang` 属性で `ja` と示す。要否と値は tester / implementer / reviewer の判断対象ではない。

**本 AC が定めるのは `<html>` 要素の `lang` 属性の値だけである。** 画面の文言・`<html>` の他の属性・`<html>` 以外の要素には触れない（13-1-f、13-L1、13-L2）。

#### 13-1. 要求

| # | 要求 |
|---|---|
| 1-a | 対象は **`apps/web/src/app/layout.tsx` の default export `RootLayout` が返す `<html>` 要素**である。同ファイル内の `<html>` 要素は**ちょうど1つ**（0 も 2 以上も不合格）で、それを `RootLayout` が**返す**こと。「返す」は構文で次の2つをともに満たすことと定める。(i) その `<html>` 要素が、**`return` 文の式から括弧を外したものそのもの**である（`return <html …>…</html>;` / `return (<html …>…</html>);`）。変数に入れてから返す形、他の要素・フラグメントの子にした形、条件式・論理式の一部にした形、型表明（`as`）・`satisfies`・非 null 表明（`!`）を経た形は「返す」とみなさない — 他の要素・フラグメントの子にした形は返す値が `<html>` 要素ではなく、変数・条件式・論理式を経る形は評価しなければ返る値が定まらないため（後者は 1-d と同じ理由）。`as` / `satisfies` / `!` を経た形は、括弧を外した `return` 文の式がその表明の式であって `<html>` 要素そのものではないため。(ii) その `return` 文を囲む**最も内側の関数が `RootLayout` 自身**である。ここでの「関数」は、関数宣言・関数式・アロー関数・メソッド（オブジェクトリテラル・クラスの両方）・get / set アクセサ・コンストラクタのすべてを指す。`RootLayout` の本体に入れ子の関数を置き、その中の `return` だけが `<html>` を返す形は、`RootLayout` がその関数を呼ぶ・JSX として描く場合も含めて**不合格**とする（(i)(ii) とも 2026-10-15 の人間の決定。「人間が確定した決定」の表を参照） |
| 1-b | その `<html>` 要素は **`lang` 属性をちょうど1回**持つ（欠落も、2回以上の記述も不合格）。似た名前の属性（`data-lang` 等）は `lang` として数えない |
| 1-c | `lang` の値は **ちょうど `ja`** である。大文字小文字・前後の空白を含めて完全一致で比べる。**地域サブタグ付き（`ja-JP` 等）も採らない** — 決定の字面が `ja` であるため。空文字・値の無い属性（`<html lang>`）は不合格 |
| 1-d | 値は**構文から静的に定まる形**で書く。合格とする形は、文字列リテラルの属性値（`lang="ja"` / `lang='ja'`）と、式コンテナ内の文字列リテラル（`lang={"ja"}`）の2つだけである。**変数・関数呼び出し・条件式・テンプレートリテラル（置換を含まないものも含む）は、値が `ja` に評価されるとしても不合格**とする。判定を構文で行う（13-2）ため、評価しなければ定まらない形は合否を決められない |
| 1-e | `<html>` 要素に **spread 属性（`{...x}`）を置かない。** spread は位置によって `lang` を上書き・付与しうるため、1-c の値を構文から確定できなくなる。`lang="ja"` の前後どちらに置いても不合格 |
| 1-f | **`lang` 以外の属性の有無・値は本 AC の判定に入れない。** `data-theme`（`docs/specs/design-system.md` 側の要求）・`className` 等が並んでいても、それを理由に不合格にしない。逆に、本 AC を満たすために他の属性の要求を変えない |

#### 13-2. 判定の手段

| # | 要求 |
|---|---|
| 2-a | 判定は `layout.tsx` の**ソースを TypeScript の構文木で読んで**行う。既存の `apps/web/src/app/layout-theme.test.ts`（同じ `<html>` 要素の `data-theme` を構文木で読む）に倣ってよい。テストファイルの名前と置き場所は tester が決めてよい |
| 2-b | 判定関数は**テキストを受け取って単体で呼び出せる形**にし、13-3 の 3-a〜3-u と 3-x〜3-aj をすべて fixture として通す（1行に `/` で並べた形は、それぞれを別の fixture にする）。**合格側（3-a〜3-d・3-ag・3-ah）と不合格側（3-e〜3-u・3-x〜3-af・3-ai・3-aj）の両方**を持たせる。不合格側だけ・合格側だけでは、判定が恒真・恒偽に潰れても緑のまま残る |
| 2-c | そのうえで、判定関数を**実ファイルの `layout.tsx`** に適用し、合格であること（3-v） |
| 2-d | **構文として読めないテキストは合格にしない**（投げるか不合格を返す。3-w）。読めない入力を読み飛ばして「`lang` に違反が無い」と判定しない |

#### 13-3. 期待値表

fixture は `<html>` 要素の形を示す。特記の無い行は、ファイル内に `<html>` 要素が1つだけあり、それを `RootLayout` 自身の `return` 文が直接返す形（`return (<html …>…</html>);`。1-a の (i)(ii)）とする。

| ID | 入力 | 期待 | 対応する要求 |
|---|---|---|---|
| 3-a | `<html lang="ja">` | 合格 | 1-c |
| 3-b | `<html lang='ja'>` | 合格 | 1-d |
| 3-c | `<html lang={"ja"}>` | 合格 | 1-d |
| 3-d | `<html lang="ja" data-theme={…} className="…">`（他の属性と並ぶ。`lang` が先頭でない並びも含む） | 合格 | 1-f |
| 3-e | `<html lang="en">` | 不合格 | 1-c |
| 3-f | `<html>`（`lang` の欠落） | 不合格 | 1-b |
| 3-g | `<html lang="">` | 不合格 | 1-c |
| 3-h | `<html lang>`（値の無い属性） | 不合格 | 1-c |
| 3-i | `<html lang="JA">` | 不合格 | 1-c |
| 3-j | `<html lang="ja-JP">` | 不合格 | 1-c |
| 3-k | `<html lang=" ja">` / `<html lang="ja ">`（前後の空白） | 不合格 | 1-c |
| 3-l | `<html lang="ja" lang="en">` / `<html lang="ja" lang="ja">`（`lang` の2回の記述） | 不合格 | 1-b |
| 3-m | `<html data-lang="ja">`（似た名前の属性だけ） | 不合格 | 1-b |
| 3-n | `<html lang={locale}>`（変数） | 不合格 | 1-d |
| 3-o | `<html lang={resolveLang()}>`（関数呼び出し） | 不合格 | 1-d |
| 3-p | `` <html lang={`ja`}> ``（置換を含まないテンプレートリテラル） | 不合格 | 1-d |
| 3-q | `<html lang="ja" {...rest}>` / `<html {...rest} lang="ja">` | 不合格 | 1-e |
| 3-r | `<html>` に `lang` が無く、`<body lang="ja">` に付けた形 | 不合格 | 1-a / 1-b |
| 3-s | ファイル内に `<html>` 要素が無い | 不合格 | 1-a |
| 3-t | `<html lang="ja">` が2つある（条件で出し分ける形を含む） | 不合格 | 1-a |
| 3-u | `<html lang="ja">` が `RootLayout` 以外の関数にだけあり、`RootLayout` は `<html>` を返さない | 不合格 | 1-a |
| 3-v | 実ファイルの `apps/web/src/app/layout.tsx` | 合格 | 1-a〜1-f / 2-c |
| 3-w | 構文として読めないテキスト | 合格にしない（投げるか不合格） | 2-d |
| 3-x | `export function RootLayout` の本体に `<html lang="ja">`（named export で、default export でない） | 不合格 | 1-a |
| 3-y | `function RootLayout` の本体に `<html lang="ja">`（export していない） | 不合格 | 1-a |
| 3-z | `export default function Layout` の本体に `<html lang="ja">`（名前が `RootLayout` でない） | 不合格 | 1-a |
| 3-aa | `<html lang={c ? "ja" : "ja"}>`（条件式。両方の枝が `ja`） | 不合格 | 1-d |
| 3-ab | `RootLayout` の本体に入れ子の関数を置き、ファイル内でただ1つの `<html lang="ja">` をその関数の中でだけ返す。`RootLayout` 自身は `return <body>{children}</body>;` を返す。入れ子の関数の形ごとに別の fixture にする: 式本体のアロー関数（`const inner = () => <html lang="ja">…</html>;`）/ ブロック本体のアロー関数（`return` で返す）/ 関数式（`const inner = function () { return <html lang="ja">…</html>; };`）/ 関数宣言（`function Inner() { return <html lang="ja">…</html>; }`）/ オブジェクトリテラルのメソッド（`const o = { render() { return <html lang="ja">…</html>; } };`）/ クラスのメソッド（`class C { render() { return <html lang="ja">…</html>; } }`） | 不合格 | 1-a (ii) |
| 3-ac | 3-ab と同じく入れ子の関数の中でだけ `<html lang="ja">` を返し、`RootLayout` はその関数を通して返す: `return inner();`（呼び出し）/ `return <Inner />;`（JSX として描く） | 不合格 | 1-a (ii) |
| 3-ad | `RootLayout` の本体で `<html lang="ja">` を作るが、`return` 文の式そのものにしない: `const el = <html lang="ja">…</html>; return el;`（変数を経て返す）/ `const el = <html lang="ja">…</html>; return <body>{children}</body>;`（返さない） | 不合格 | 1-a (i) |
| 3-ae | `RootLayout` の `return` 文の式の中に `<html lang="ja">` があるが、式そのものではない: `return <Providers><html lang="ja">…</html></Providers>;`（他の要素の子）/ `return <><html lang="ja">…</html></>;`（フラグメントの子）/ `return c ? <html lang="ja">…</html> : null;`（条件式）/ `return c && <html lang="ja">…</html>;`（論理式） | 不合格 | 1-a (i) |
| 3-af | 入れ子が2段: `RootLayout` の本体に `const outer = () => { const inner = () => <html lang="ja">…</html>; return inner(); };` を置き、`RootLayout` は `return outer();` を返す（ファイル内でただ1つの `<html>` を返すのは最も内側の `inner` だけ） | 不合格 | 1-a (ii) |
| 3-ag | `return <html lang="ja">…</html>;`（括弧なし）/ `return (<html lang="ja">…</html>);`（括弧あり）/ `return ((<html lang="ja">…</html>));`（括弧の重ね） | 合格 | 1-a (i) |
| 3-ah | `RootLayout` の本体に入れ子の関数（`const pick = (v: string) => v.trim();` 等。`<html>` を含まない）があり、`RootLayout` 自身の `return (<html lang="ja">…</html>);` が返す。早期の `if (c) return null;` が前にある形も含む | 合格 | 1-a (ii) / 13-L7 |
| 3-ai | 3-ab と同じく、`RootLayout` の本体に置いた入れ子の関数の中でだけファイル内でただ1つの `<html lang="ja">` を返し、`RootLayout` 自身は `return <body>{children}</body>;` を返す。入れ子の関数が get / set アクセサ・コンストラクタである形で、形ごとに別の fixture にする: クラスの get アクセサ（`class C { get x() { return <html lang="ja">…</html>; } }`）/ オブジェクトリテラルの get アクセサ（`const o = { get x() { return <html lang="ja">…</html>; } };`）/ クラスの set アクセサ（`class C { set x(v: unknown) { return <html lang="ja">…</html>; } }`）/ オブジェクトリテラルの set アクセサ（`const o = { set x(v: unknown) { return <html lang="ja">…</html>; } };`）/ コンストラクタ（`class C { constructor() { return <html lang="ja">…</html>; } }`）。これらの形は構文としては読める。判定は構文で行う（13-2）ため、2-d の「構文として読めないテキスト」に当たらず、1-a (ii) で不合格になる | 不合格 | 1-a (ii) |
| 3-aj | `RootLayout` 自身の `return` 文が `<html lang="ja">` を返すが、型表明・`satisfies`・非 null 表明を経る。形ごとに別の fixture にする: `return <html lang="ja">…</html> as React.ReactElement;`（`as`）/ `return <html lang="ja">…</html> satisfies React.ReactElement;`（`satisfies`）/ `return (<html lang="ja">…</html>)!;`（`!`）。いずれも構文として読めるため 2-d には当たらず、括弧を外した `return` 文の式が `<html>` 要素そのものではないため 1-a (i) で不合格になる。括弧なしの `return <html lang="ja">…</html>!;` は構文として読めないため本行に入れない（2-d の側で扱う） | 不合格 | 1-a (i) |

#### 13-4. 値を変えるには人間の決定が要る

| # | 要求 |
|---|---|
| 4-a | `lang` の値を `ja` 以外へ変えること、言語を切り替える仕組み（ロケールによる出し分け等）を足すこと、13-1 の合格の形を広げることは、**本 AC の変更であり人間の決定が要る。** AI が独断で行わない |

#### AC-13 の限界 — この検査が意味しないこと

| # | 内容 |
|---|---|
| 13-L1 | **画面の文言が実際に日本語であることは検査しない。** 見ているのは `<html>` の `lang` 属性の値だけであり、文言と宣言した言語が一致しているかはハーネスの外にある |
| 13-L2 | **個々の要素の部分的な言語指定は検査しない。** 英語の語句などに子孫要素で `lang` を付けることを、本 AC は求めも禁じもしない。付けた場合の値の正しさも見ない |
| 13-L3 | **描画された HTML は見ていない。** 判定は `layout.tsx` の構文木に対して行う（13-2-a）。ビルド・描画の過程で `lang` が変わらないこと、配信された HTML に `lang="ja"` が現れることは実行時に確かめていない。合格の形を静的に定まるものへ絞った（13-1-d / 1-e）のは、構文から値を確定できる範囲に判定を留めるためである |
| 13-L4 | **対象は `apps/web/src/app/layout.tsx` のルートレイアウトだけである。** ルートレイアウトが別の場所に増えた場合（ルートグループごとに `<html>` を持つ構成等）、それらは本 AC の判定に入らない |
| 13-L5 | **ブラウザや支援技術の振る舞いは検査しない。** 読み上げの言語・書体の選択などが `lang="ja"` に従って変わることは見ていない。HTTP の `Content-Language` ヘッダ・`metadata` も見ない |
| 13-L6 | **検査コードと fixture ごと書き換える変更は機械では止まらない**（12-L1 と同じ）。担保は 13-4-a の規律と差分レビューである |
| 13-L7 | **`<html>` を返す `return` 文に到達することは検査しない。** 1-a の「返す」は、`RootLayout` 自身に属する `return` 文の**どれか1つ**の式が `<html>` 要素そのものであることまでを構文で見る。その手前に別の `return`（`if (c) return null;` 等）があり、実行時に `<html>` を返さない経路があっても合格のまま残る（3-ah）。どの経路を通るかは評価しなければ定まらないため、判定に入れない |
| 13-L8 | **クラスの static ブロックの中の `return` は、判定上 `RootLayout` 自身の `return` として扱われる。** 1-a (ii) の「関数」に static ブロックは入らないため、`RootLayout` の本体に `class C { static { return <html lang="ja">…</html>; } }` を置き、`RootLayout` 自身は `return <body>{children}</body>;` を返す形でも、その `return` を囲む最も内側の関数は `RootLayout` となり、判定は**合格**を返す。判定が構文木を得る `ts.transpileModule` はこの形に診断を出さないため、2-d にも当たらない。判定はこの形を塞がず、実ファイルの `layout.tsx` にこの形を書いた場合に止めるのは判定の外 — `make lint-web` の `npx tsc --noEmit` が、プログラム全体の検査で static ブロック内の `return` に `tsc` の診断（TS18041）を出して落とす（この診断は判定が使う `ts.transpileModule` の診断には現れない） — である（2026-10-15 の人間の決定） |

---

## U-1. レート制限のパラメータ — **決定済み（2026-08-14 / 案1）**

**決定**: 本 Issue #9 から `src/lib/rate-limit.ts` を**外す**。レート制限のパラメータ（下記 a〜e）は、**最初の Route Handler を作る Issue でセットで決める**。#9 はスキャフォールドとハーネスの SKIP 解消に限定する。

| 項目 | 内容 |
|---|---|
| 決定日 | 2026-08-14 |
| 決定者 | 人間（AI の仮置きではない） |
| 採った案 | **案1**（下表） |
| #9 への影響 | **完了条件は変わらない**（`make lint-web` / `make test-web` が SKIP でなく走る・CI の `web` ジョブが実際に検査する・`make verify` が通る）。レート制限は元から完了条件に含まれていない |
| 実装への拘束 | **素通しの実装・TODO スタブ・既定値の仮置きを置かない**（AC-8-5）。「ガードレールがあるように見えて効いていない」状態を作らない |
| 引き継ぎ先 | 最初の Route Handler を作る Issue。着手条件は AC-9 に固定済み（案1の決定後も外れない） |
| 引き継ぎの現況（2026-09-01） | **完了した。** 引き継ぎ先は **Issue #52（エンドユーザー認証基盤: Cognito）** であり、**人間が同日に a〜e をセットで決定した**（同 Issue の Q-E = (a)）。**着手条件は満たされた。条件そのものは緩めていない** |
| **a〜e の決定値の正解の置き場所** | **`docs/specs/bff-auth-termination.md` AC-11。** 本節は**論点と決定の経緯（下記「なぜ #9 で決めなかったか」「決めるべき項目」「提示した選択肢と、採った案」）を記録として持ち、決定値そのものは持たない。** **理由**: a〜e は Vitest（`make test-web`）で検査される受け入れ条件であり、**検査対象（Route Handler とレート制限の実装）を持つ仕様が値を持つのが正しい**。#9 は対象を持たないため検査できない（下表の案2 を採らなかった理由と同じ）。**両方へ値を書き写すと正解が二重になる**（ADR 0004） |

### なぜ #9 で決めなかったか（記録）

以下は決定前の争点であり、**削除せず残す**。次の Issue が a〜e を決めるための入力である。

| 根拠 | 内容 |
|---|---|
| `docs/adr/0010-harness-engineering.md` §A | 「改変してはならない（人間の承認が要る）」に **検査の閾値**と**コストガードレール**が列挙されている。列挙されていない改変は既定で禁止 |
| `docs/rules/responsibility.md` | 業務ルール・ガードレールは「必ず人間に確認を取る」側。判断に迷ったら実装を進めず**質問して止まる** |
| `docs/ai-collaboration.md`「AIの停止条件」 | 仕様に書かれていない判断が必要になったら停止する。**推測で埋めることを禁止する** |
| `docs/rules/cost-guardrails.md` | 「Route Handler | レート制限」とあるだけで、**上限・ウィンドウ・キー・超過時の応答のいずれも決まっていない** |

### 決めるべき項目（**次の Issue へ持ち越した。a〜e はセットで決める**）

**現況（2026-09-01）: 以下の a〜e は Issue #52 で人間がセットで決定済みであり、決定値は `docs/specs/bff-auth-termination.md` AC-11 が持つ。下表は「何を論点として引き継いだか」の記録であり、決定値を持たない**（ADR 0004。**両方へ書き写さない**）。**2026-08-14 の決定時点では、いずれも未決であった** —— 案1は「#9 で決めない」ことを決めたのであって、a〜e の中身を決めたのではない。**#9 の側では引き続き、部分的に先取りして実装しない**（AC-8-5）。

| # | 項目 | なぜ AI が決められないか | 選択肢の例 |
|---|---|---|---|
| a | **キーの取り方** | 誰を単位に絞るかで防御対象が変わる。CloudFront 経由のため `X-Forwarded-For` の左端は詐称可能 | (1) クライアント IP（`CloudFront-Viewer-Address` を信頼する）／(2) セッション・Cognito `sub`（**ゲスト閲覧は未認証なので効かない**）／(3) キー無し（インスタンス単位の総量） |
| b | **上限リクエスト数とウィンドウ** | 数値そのものが「検査の閾値」であり、正規のデモ利用を 429 にする境界を決める | 例: N req / M 秒 / キー。**値は人間が決める** |
| c | **カウンタの置き場所** | Lambda はインスタンスごとにメモリが分かれる。予約同時実行数 5（`docs/rules/cost-guardrails.md`）のため、**インメモリだと実効上限が最大5倍になる** | (1) インメモリ（近似。5倍を受け入れる）／(2) 外部ストア（DynamoDB 等。**新規リソースはコストと使用禁止リストの再検討が要る**） |
| d | **超過時の応答** | 挙動が利用者に見える | 例: 429 + `Retry-After`。ADR 0013 は同時実行超過による 429 を「意図的な挙動でありバグではない」としており、整合を取る必要がある |
| e | **適用範囲** | CloudFront 帯域の一次防御として効かせるなら SSR ページも対象になるが、**画面ロード自体が 429 になる** | (1) Route Handler のみ／(2) SSR ページを含む全リクエスト |

### 提示した選択肢と、採った案（記録）

| 案 | 内容 | 帰結 | 判定 |
|---|---|---|---|
| **案1** | **本 Issue から `src/lib/rate-limit.ts` を外し、最初の Route Handler を作る Issue で a〜e とセットで決める。** 本 Issue はスキャフォールドとハーネスの SKIP 解消に限定する | Issue #9 の「やること」を1つ減らす判断。**Issue の完了条件（SKIP 解消 / CI / `make verify`）はレート制限を含まないため、完了判定は変わらない。** レート制限の対象（Route Handler）が本 Issue に存在しないことと整合する | **採用（2026-08-14）** |
| **案2** | いま a〜e を人間が決め、本仕様に AC-11 として追記してから tester 工程へ渡す | 本 Issue の中で実装できる。ただしレート制限の対象（Route Handler）が無い状態で関数だけが入るため、**実際に効いているかを本 Issue では検証できない**（AC-3-3 の「対象が壊れても落ちないテスト」に近づく） | 採らない |
| **案3** | AI が既定値を仮置きし、後で調整する | ADR 0010 §A に反する。かつ「ガードレールがあるように見えて効いていない」状態を作り、CLAUDE.md の「コストとセキュリティのガードレールは機能要件と同格」に反する | 採らない |

**「#9 から外す」という決定（案1）の正解はこの仕様にある。** Issue コメント・PR コメントに書き写して終わらせない（ADR 0004）。**a〜e が決まるまで、tester / implementer は rate-limit に着手しない**（AC-8-5 / AC-9）—— **この条件は 2026-09-01 に Issue #52 で満たされた。a〜e の決定値そのものの正解は `docs/specs/bff-auth-termination.md` AC-11 にあり、本節にはない。**

---

## 関連

- `docs/harness/verification-loop.md`: SKIP の扱い／対象ゼロを成功にしない／必須チェックへの登録／ハーネスの性質（AC-4 / AC-5 / AC-6 / AC-7）
- `docs/rules/development-process.md`: SDD と `no-spec` の位置づけ（本仕様を起こす根拠）／Web は Vitest
- `docs/rules/commands.md`: `make verify` の中身、版の固定箇所（P-2 / AC-6-5）
- `docs/rules/architecture.md`: BFF 経由の一方通行、`apps/web/src/lib/lambda-client.ts`（AC-1-6 / AC-9）
- `docs/rules/cost-guardrails.md`: Route Handler のレート制限（U-1。本 Issue から外す決定 = 2026-08-14 / 案1）
- `docs/specs/bff-auth-termination.md` AC-11: **U-1 の a〜e の決定値の持ち主**（2026-09-01 / Issue #52。本仕様は経緯だけを持ち、値を書き写さない）
- `docs/rules/security.md`: `.env` と機密ファイルの扱い（AC-8-1）
- `docs/adr/0007-testing-with-stdlib-and-go-cmp.md` §5: Vitest の選定と #9 への委譲（P-5 / AC-3）
- `docs/adr/0010-harness-engineering.md` §A: 独断してよい範囲／承認が要る範囲（U-1 / AC-8-3 / AC-11-9a）。§B: `docs/rules/` の肥大化（AC-7-5 / AC-11-10c）
- `docs/harness/verification-loop.md`: `make scan-secrets`（作業ツリー + 履歴）の位置づけと CI の `secrets` ジョブ（AC-11 / AC-12）。**gitleaks の除外範囲の正解は本仕様にある**（ADR 0004）
- `docs/adr/0013-aws-native-hosting-over-vercel.md`: OpenNext、CloudFront の従量リスク、429 の扱い（P-6 / AC-1-8 / U-1）
- `docs/adr/0014-execution-role-over-vercel-oidc.md` / `0003`: SigV4 は実行ロール（AC-9）
- `docs/adr/0015-claude-design-for-design-system.md`: 配置先を「スキャフォールド時に確定する」と本仕様へ委譲。**その委譲は AC-1-5（`apps/web/src/components/`。2026-08-14 に人間が承認）で解消済み**
- `docs/adr/0016-cognito-end-user-authentication.md`: 認証は BFF で終端（AC-9）
- `docs/specs/devcontainer-go-module-policy.md`: allowlist の非スコープ、npm への波及（P-3 / AC-10-4）
- `docs/specs/readme-adr-sync.md`: 同期を口実に未完了を隠さない（AC-7-4）
- `docs/specs/work-month-screen-ui.md` ほか UI 仕様: 本 Issue の非スコープ（AC-9）
