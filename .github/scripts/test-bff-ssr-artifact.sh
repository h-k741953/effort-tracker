#!/usr/bin/env bash
# BFF/SSR の成果物（OpenNext）の検査のうち、単体で実行するもの（Issue #192 前半・#193 後半）。
#
# 仕様の単一情報源: docs/specs/bff-ssr-artifact-and-static-assets.md
#   前半（#192）: AC-1-6（直接依存を1つだけ足す）・AC-3-8（OpenNext のビルドの出力先の無視）・
#                 AC-3-12 ①（lint と型検査が出力先を検査の対象に取らない）。
#   後半（#193）: AC-3（3-1〜3-14）・AC-4（4-1〜4-11）・AC-6。
#     - 3-1〜3-7・3-9〜3-14 と 4-x を検査する。3-8 は lambda-artifacts/ の無視を足す。
#     - 3-10 は AWS のクォータ（zip 50MB・展開後 250MB。いずれも十進で保守的に取る）を
#       定数で持つ。仕様は数値を持たない。超えたら実装で通さず停止して人間へ上げる。
#     - 3-11（devcontainer で走る）は、devcontainer 内で本スクリプトが実ビルドを走らせること
#       自体が観測である。ビルドの失敗が通信の失敗に見えるときは、停止の通知を出す。
#     - 4-x の aws は、PATH に置く偽の aws が引数を記録する（AWS へ通信しない）。
#     - 4-2・4-3・4-4 の実行系は、Makefile だけを写した一時ディレクトリ（サンドボックス）で行い、
#       作業ツリーの .open-next を動かさない。
#
# 【単体で実行する。Makefile のどのターゲットからも、.github/workflows/ からも呼ばない】
#   AC-3-14 ③（D-9 が退けた形にしないため）。AC-1-6 は make test に常設すると、後の
#   正当な依存追加まで落ちる。使い方:  bash .github/scripts/test-bff-ssr-artifact.sh
#   実ビルド（next build + OpenNext）と make test-scripts・lint-web・test-web・scan-secrets を
#   走らせるため数分かかる。
#
# 【OpenNext のビルドの出力先は apps/web/.open-next（OpenNext の規約）】
#
# 【AC-3-12 ① の検査の方法】
#   出力先の下に探針ファイルを一時的に置き、eslint が無視するか・tsc が対象に取るかを
#   実測する。探針は終了時に必ず消す。陽性対照として、出力先の外に置いた同じ探針が
#   eslint に無視されず tsc に対象に取られること（＝検査が空洞でないこと・除外を広げて
#   いないこと）を同時に確かめる。
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
WEB="${ROOT}/apps/web"
OUT_DIR=".open-next"
PROBE_OUT="__probe__"           # 出力先の下の探針の置き場
PROBE_CTRL="__probe_control__"  # 出力先の外の探針の置き場（陽性対照）

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "  ok: $1"; }
ng() { fail=$((fail + 1)); echo "  NG: $1"; }

# --- AC-1-6 -----------------------------------------------------------------
# develop との分岐点の package.json に対し、足された直接依存が
# @opennextjs/aws の1つだけであること。
ac_1_6() {
  local base added
  base="$(git -C "$ROOT" merge-base HEAD develop 2>/dev/null || git -C "$ROOT" merge-base HEAD origin/develop 2>/dev/null)" || {
    ng "AC-1-6 develop との分岐点が取れない"
    return
  }
  added="$(
    git -C "$ROOT" show "${base}:apps/web/package.json" | node -e '
      const fs = require("fs");
      const before = JSON.parse(fs.readFileSync(0, "utf8"));
      const after = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
      const keys = (p) => new Set([
        ...Object.keys(p.dependencies || {}),
        ...Object.keys(p.devDependencies || {}),
        ...Object.keys(p.optionalDependencies || {}),
        ...Object.keys(p.peerDependencies || {}),
      ]);
      const b = keys(before);
      console.log([...keys(after)].filter((k) => !b.has(k)).sort().join(","));
    ' "${WEB}/package.json"
  )"
  # 前半（#192）が develop に入った後の作業ブランチ（後半 #193）では、足された依存は 0 件になる。
  if [ "$added" = "@opennextjs/aws" ] || [ -z "$added" ]; then
    ok "AC-1-6 足した直接依存は @opennextjs/aws の1つだけ（前半が分岐点に入済みなら 0 件）"
  else
    ng "AC-1-6 足した直接依存が @opennextjs/aws の1つだけでない（実測: '${added}'）"
  fi
}

# --- AC-3-8（出力先の無視のみ） ----------------------------------------------
ac_3_8() {
  local p
  for p in "apps/web/${OUT_DIR}/" "apps/web/${OUT_DIR}/server-functions/default/index.mjs" "apps/web/${OUT_DIR}/assets/_next/static/a.js"; do
    if git -C "$ROOT" check-ignore -q "$p"; then
      ok "AC-3-8 ${p} は無視される"
    else
      ng "AC-3-8 ${p} が無視されない"
    fi
  done
  for p in "lambda-artifacts/" "lambda-artifacts/bff-ssr/server-function.zip"; do
    if git -C "$ROOT" check-ignore -q "$p"; then
      ok "AC-3-8 ${p} は無視される"
    else
      ng "AC-3-8 ${p} が無視されない"
    fi
  done
  if git -C "$ROOT" check-ignore -q "services/api/main.go"; then
    ng "AC-3-8 陽性対照: services/api のソースまで無視される"
  else
    ok "AC-3-8 陽性対照: lambda-artifacts/ の外は無視されない"
  fi
  # 陽性対照: 無関係なソースまで無視していない
  if git -C "$ROOT" check-ignore -q "apps/web/src/app/page.tsx"; then
    ng "AC-3-8 陽性対照: apps/web/src/app/page.tsx まで無視される"
  else
    ok "AC-3-8 陽性対照: ソースは無視されない"
  fi
}

# --- AC-3-12 ① ---------------------------------------------------------------
created_out=0
created_next=0
TMP_ROOT=""
stale_created=0
cleanup() {
  if [ -n "$TMP_ROOT" ]; then rm -r "${TMP_ROOT:?}" 2>/dev/null || true; fi
  if [ "$stale_created" = 1 ]; then rm -r "${ROOT:?}/lambda-artifacts/bff-ssr" 2>/dev/null || true; fi
  cleanup_probes
}
# AC-3-12 ① の探針。make test-scripts（AC-3-13）が apps/web の中の余計なファイルを見るため、
# 検査の直後に消す（EXIT まで残さない）。
cleanup_probes() {
  rm -r "${WEB:?}/${OUT_DIR:?}/${PROBE_OUT:?}" "${WEB:?}/${PROBE_CTRL:?}" "${WEB:?}/.next/${PROBE_OUT:?}" 2>/dev/null || true
  if [ "$created_out" = 1 ]; then rmdir "${WEB}/${OUT_DIR}" 2>/dev/null || true; fi
  if [ "$created_next" = 1 ]; then rmdir "${WEB}/.next" 2>/dev/null || true; fi
}
trap cleanup EXIT

# eslint が $1（apps/web からの相対パス）を無視したか。無視 = 0。
eslint_ignores() {
  (cd "$WEB" && npx eslint --format json "$1" 2>/dev/null) | node -e '
    const r = JSON.parse(require("fs").readFileSync(0, "utf8"));
    const msgs = r.flatMap((f) => f.messages.map((m) => m.message));
    process.exit(msgs.some((m) => /File ignored because of a matching ignore pattern/.test(m)) ? 0 : 1);
  '
}

ac_3_12() {
  [ -e "${WEB}/${OUT_DIR}" ] || created_out=1
  [ -e "${WEB}/.next" ] || created_next=1
  mkdir -p "${WEB}/${OUT_DIR}/${PROBE_OUT}" "${WEB}/${PROBE_CTRL}" "${WEB}/.next/${PROBE_OUT}"
  local d
  for d in "${OUT_DIR}/${PROBE_OUT}" "${PROBE_CTRL}" ".next/${PROBE_OUT}"; do
    printf 'var unused = 1;\n' >"${WEB}/${d}/probe.js"
    printf 'export const probe: number = "type error";\n' >"${WEB}/${d}/probe.ts"
  done

  # eslint
  if eslint_ignores "${OUT_DIR}/${PROBE_OUT}/probe.js"; then
    ok "AC-3-12 ① eslint は ${OUT_DIR} を検査の対象に取らない"
  else
    ng "AC-3-12 ① eslint が ${OUT_DIR} の下を検査の対象に取る（除外が無い）"
  fi
  if eslint_ignores "${PROBE_CTRL}/probe.js"; then
    ng "AC-3-12 ① 陽性対照: 出力先の外の探針まで eslint に無視される（除外を広げている）"
  else
    ok "AC-3-12 ① 陽性対照: 出力先の外の探針は eslint の対象になる"
  fi
  if eslint_ignores ".next/${PROBE_OUT}/probe.js"; then
    ok "AC-3-12 ① 既存の .next の除外が残っている"
  else
    ng "AC-3-12 ① 既存の .next の除外が無くなっている"
  fi

  # tsc（tsconfig の include の解決結果を読む。.next と同じく、除外を足さない形も許す）
  local listed
  listed="$(cd "$WEB" && npx tsc -p . --listFilesOnly 2>/dev/null)"
  if printf '%s\n' "$listed" | grep -qF "/${PROBE_CTRL}/probe.ts"; then
    ok "AC-3-12 ① 陽性対照: 出力先の外の探針は tsc の対象になる"
  else
    ng "AC-3-12 ① 陽性対照: tsc の一覧が探針を拾えない（検査が空洞）"
  fi
  if printf '%s\n' "$listed" | grep -qF "/${OUT_DIR}/"; then
    ng "AC-3-12 ① tsc が ${OUT_DIR} の下を検査の対象に取る"
  else
    ok "AC-3-12 ① tsc は ${OUT_DIR} を検査の対象に取らない"
  fi
  cleanup_probes
}

# =============================================================================
# 後半（#193）: AC-3・AC-4・AC-6
# =============================================================================
BASE="$(git -C "$ROOT" merge-base HEAD develop 2>/dev/null || git -C "$ROOT" merge-base HEAD origin/develop 2>/dev/null || true)"
T_BUILD="build-lambda-bff-ssr"
T_SYNC="sync-static-assets"
ZIP_REL="lambda-artifacts/bff-ssr/server-function.zip"
# 3-10: AWS のクォータ（zip の直接アップロード 50MB / 展開後 250MB）。十進で保守的に取る。
LIMIT_ZIP_BYTES=50000000
LIMIT_UNZIPPED_BYTES=250000000
HANDLER_SPEC="$(sed -n 's/^[[:space:]]*handler[[:space:]]*=[[:space:]]*"\(.*\)"[[:space:]]*$/\1/p' "${ROOT}/infra/terraform/lambda_bff_ssr.tf" | head -n1)"
STATIC_PATH_SPEC="$(sed -n 's/^[[:space:]]*path_pattern[[:space:]]*=[[:space:]]*"\(.*\)"[[:space:]]*$/\1/p' "${ROOT}/infra/terraform/cloudfront.tf" | head -n1)"

# chk <ラベル> <コマンド...>: コマンドが 0 で終われば ok
chk() {
  local label="$1"; shift
  if "$@" >/dev/null 2>&1; then ok "$label"; else ng "$label"; fi
}
# has <拡張正規表現> <文字列>
has() { printf '%s\n' "$2" | command grep -qE -- "$1"; }
# n_ok <出力>: make -n の出力が空でなく、ターゲットの不在（No rule）でもない
n_ok() { [ -n "$1" ] && ! printf '%s\n' "$1" | command grep -qF 'No rule to make target'; }
# strip_msgs: echo / printf の引用文字列（利用者へのメッセージ）を除く。
# 「npm ci が要る」と案内する文言を、npm ci を実行するレシピと取り違えないため。
strip_msgs() { sed -E "s/(echo|printf)[[:space:]]+(\"[^\"]*\"|'[^']*')//g"; }
mk_n() { make -C "$ROOT" --no-print-directory -n "$@" 2>&1; }
# Makefile の生のレシピ（ターゲット行と、続くタブ始まりの行）
raw_recipe() {
  awk -v t="$1" '
    $0 ~ ("^" t ":") { on = 1; print; next }
    on && /^\t/ { print; next }
    on && /^[[:space:]]*$/ { next }
    on { exit }
  ' "${ROOT}/Makefile"
}
unchanged_since_base() {
  [ -n "$BASE" ] || return 1
  git -C "$ROOT" diff --quiet "$BASE" -- "$@" || return 1
  [ -z "$(git -C "$ROOT" ls-files --others --exclude-standard -- "$@")" ]
}

# --- 偽の aws / npm / npx（AWS へ通信しない。引数を記録するだけ）--------------
make_fakes() {
  FAKEBIN="${TMP_ROOT}/fakebin"
  mkdir -p "$FAKEBIN"
  cat >"${FAKEBIN}/emulate.py" <<'PY'
import fnmatch, os, sys
a = sys.argv[1:]
src, dst = a[0], a[1]
filters = []
i = 2
while i < len(a):
    f = a[i]
    if f in ("--exclude", "--include") and i + 1 < len(a):
        filters.append((f[2:], a[i + 1])); i += 2
    elif f.startswith("--exclude=") or f.startswith("--include="):
        k, v = f.split("=", 1); filters.append((k[2:], v)); i += 1
    else:
        i += 1
rest = dst[len("s3://"):]
bucket, _, prefix = rest.partition("/")
prefix = prefix.strip("/")
out = []
for d, _, fs in os.walk(src, followlinks=True):
    for f in fs:
        rel = os.path.relpath(os.path.join(d, f), src).replace(os.sep, "/")
        inc = True
        for kind, pat in filters:
            if fnmatch.fnmatchcase(rel, pat):
                inc = (kind == "include")
        if inc:
            out.append("s3://%s/%s" % (bucket, (prefix + "/" + rel) if prefix else rel))
print("\n".join(sorted(out)))
PY
  cat >"${FAKEBIN}/aws" <<'SH'
#!/usr/bin/env bash
printf '%s ' "$@" >>"${FAKE_LOG:?}"; printf '\n' >>"$FAKE_LOG"
if [ "${1:-}" = "s3" ] && [ "${2:-}" = "sync" ]; then
  python3 "$(dirname "$0")/emulate.py" "${@:3}" >>"${FAKE_KEYS:?}"
fi
exit 0
SH
  local n
  for n in npm npx; do
    cat >"${FAKEBIN}/${n}" <<'SH'
#!/usr/bin/env bash
printf '%s ' "$(basename "$0")" "$@" >>"${FAKE_LOG:?}"; printf '\n' >>"$FAKE_LOG"
exit 0
SH
  done
  chmod +x "${FAKEBIN}/aws" "${FAKEBIN}/npm" "${FAKEBIN}/npx"
}

# mk_sandbox <名前> <静的アセットの出力を置くか 1|0>: Makefile だけを写した一時ディレクトリ
mk_sandbox() {
  local d="${TMP_ROOT}/$1"
  mkdir -p "${d}/apps/web"
  cp "${ROOT}/Makefile" "${d}/Makefile"
  cp "${WEB}/package.json" "${d}/apps/web/package.json"
  if [ "$2" = 1 ]; then
    local a="${d}/apps/web/${OUT_DIR}/assets"
    mkdir -p "${a}/_next/static/chunks" "${a}/_next/static/css" "${a}/_next/static/media" \
      "${a}/_next/data" "${a}/other" "${a}/decoy_next/static"
    echo BID >"${a}/BUILD_ID"
    echo a >"${a}/_next/static/chunks/a.js"
    echo b >"${a}/_next/static/css/b.css"
    echo c >"${a}/_next/static/media/c.woff2"
    echo d >"${a}/_next/data/d.json"
    echo e >"${a}/other/e.txt"
    echo z >"${a}/decoy_next/static/z.js"
  fi
  echo "$d"
}
# run_in <dir> <fake|real> <make の引数...> → OUT / RC / CALLS / KEYS
run_in() {
  local d="$1" pm="$2"; shift 2
  : >"${d}/calls.log"; : >"${d}/keys.txt"
  local p="$PATH"; [ "$pm" = fake ] && p="${FAKEBIN}:${PATH}"
  OUT="$(cd "$d" && env -u AWS_PROFILE -u AWS_ACCESS_KEY_ID -u AWS_SECRET_ACCESS_KEY -u STATIC_ASSETS_BUCKET \
    PATH="$p" FAKE_LOG="${d}/calls.log" FAKE_KEYS="${d}/keys.txt" make --no-print-directory "$@" 2>&1)"
  RC=$?
  CALLS="$(cat "${d}/calls.log")"
  KEYS="$(cat "${d}/keys.txt")"
}
aws_on_path() { command -v aws >/dev/null 2>&1; }

# --- 静的な読み取り: AC-3-1・3-3・3-4・3-14・4-1・4-5・4-8・4-9 ----------------
ac_help_phony() { # <ターゲット> <ラベル接頭> → 説明文を DESC に入れる
  local t="$1" l="$2"
  if command grep -qE "^\.PHONY:.*(^|[[:space:]])${t}([[:space:]]|\$)" "${ROOT}/Makefile"; then ok "${l} .PHONY に ${t} がある"; else ng "${l} .PHONY に ${t} が無い"; fi
  DESC="$(sed -n "s/^${t}:.*## \(.*\)\$/\1/p" "${ROOT}/Makefile" | head -n1)"
  if [ -n "$DESC" ]; then ok "${l} ${t} に ## の説明がある"; else ng "${l} ${t} に ## の説明が無い"; fi
  local h; h="$(make -C "$ROOT" --no-print-directory help 2>&1)"
  if [ -n "$DESC" ] && printf '%s\n' "$h" | command grep -qF -- "$t" && printf '%s\n' "$h" | command grep -qF -- "$DESC"; then
    ok "${l} make help に名前と説明が出る"
  else
    ng "${l} make help に名前と説明が出ない"
  fi
}

ac_3_1_3_3_static() {
  ac_help_phony "$T_BUILD" "AC-3-1"
  local n nm; n="$(mk_n "$T_BUILD")"; nm="$(printf '%s\n' "$n" | strip_msgs)"
  has "==> ${T_BUILD}" "$n" && ok "AC-3-3 ① ==> ${T_BUILD} を出す" || ng "AC-3-3 ① ==> ${T_BUILD} を出す"
  has "${ZIP_REL//./\\.}" "$n" && ok "AC-3-3 ② zip を ${ZIP_REL} に出す" || ng "AC-3-3 ② zip を ${ZIP_REL} に出す"
  local rm_line py_line
  rm_line="$(printf '%s\n' "$n" | command grep -nE 'rm .*server-function\.zip' | head -n1 | cut -d: -f1)"
  py_line="$(printf '%s\n' "$n" | command grep -nE 'python3 -m zipfile -c' | head -n1 | cut -d: -f1)"
  if [ -n "$rm_line" ] && [ -n "$py_line" ] && [ "$rm_line" -lt "$py_line" ]; then
    ok "AC-3-3 ③④ zip を作る前に古い zip を消し、python3 -m zipfile -c で作る"
  else
    ng "AC-3-3 ③④ zip を作る前に古い zip を消し、python3 -m zipfile -c で作る（rm=${rm_line:-無} python=${py_line:-無}）"
  fi
  local stripped; stripped="$(printf '%s\n' "$nm" | sed 's/zipfile//g; s/\.zip//g')"
  if n_ok "$n" && ! printf '%s\n' "$stripped" | command grep -qwE 'zip'; then ok "AC-3-3 ④ zip CLI を使わない"; else ng "AC-3-3 ④ zip CLI を使わない（または展開結果が空）"; fi
  if has '  -> ' "$n" && printf '%s\n' "$n" | command grep -E '(echo|printf).*  -> .*server-function\.zip' >/dev/null; then ok "AC-3-3 ⑤ 最後に '  -> zip のパス' を出す"; else ng "AC-3-3 ⑤ 最後に '  -> zip のパス' を出す"; fi
  local raw; raw="$(raw_recipe "$T_BUILD")"
  if [ -n "$raw" ] && ! printf '%s\n' "$raw" | command grep -qF 'lambda-artifacts/' \
     && command grep -qE '^[A-Z_]+[[:space:]]*:?=[[:space:]]*\$\(LAMBDA_ARTIFACT_DIR\)/bff-ssr' "${ROOT}/Makefile"; then
    ok "AC-3-3 ② パスを Makefile の変数（\$(LAMBDA_ARTIFACT_DIR)/bff-ssr）で持つ"
  else
    ng "AC-3-3 ② パスを Makefile の変数（\$(LAMBDA_ARTIFACT_DIR)/bff-ssr）で持つ"
  fi
  # ⑥ 節の位置と、節の冒頭のコメントが本仕様を参照すること
  local s e t h
  s="$(command grep -n 'Lambda 成果物のビルド + zip 化' "${ROOT}/Makefile" | head -n1 | cut -d: -f1)"
  e="$(command grep -n '^# \.github/scripts のロジック' "${ROOT}/Makefile" | head -n1 | cut -d: -f1)"
  t="$(command grep -nE "^${T_BUILD}:" "${ROOT}/Makefile" | head -n1 | cut -d: -f1)"
  h="$(command grep -n '^LAMBDA_ARTIFACT_DIR' "${ROOT}/Makefile" | head -n1 | cut -d: -f1)"
  if [ -n "$s" ] && [ -n "$e" ] && [ -n "$t" ] && [ "$t" -gt "$s" ] && [ "$t" -lt "$e" ] \
     && sed -n "${s},${h}p" "${ROOT}/Makefile" | command grep -qF 'bff-ssr-artifact-and-static-assets'; then
    ok "AC-3-3 ⑥ 『Lambda 成果物のビルド + zip 化』節にあり、節の冒頭のコメントが本仕様を参照する"
  else
    ng "AC-3-3 ⑥ 『Lambda 成果物のビルド + zip 化』節にあり、節の冒頭のコメントが本仕様を参照する"
  fi
  # 3-4 静的
  if n_ok "$n" && ! has 'npm[[:space:]]+(ci|install|i|update|up|add)([[:space:]]|$)' "$nm"; then ok "AC-3-4 レシピに npm ci/install/update が無い"; else ng "AC-3-4 レシピに npm ci/install/update が無い（または展開結果が空）"; fi
  has 'npm[[:space:]]+ci' "$(printf 'cd apps/web && npm ci\n' | strip_msgs)" || ng "AC-3-4 陽性対照: 正規表現が npm ci を拾えない"
  has 'npm[[:space:]]+ci' "$(printf 'echo "npm ci が要る"\n' | strip_msgs)" && ng "AC-3-4 陽性対照: メッセージの npm ci を実行と取り違える"
}

ac_3_4_sandbox() {
  local d; d="$(mk_sandbox nm 0)"
  run_in "$d" fake "$T_BUILD"
  if [ "$RC" -ne 0 ] && n_ok "$OUT"; then ok "AC-3-4 node_modules が無いと非 0 で終わる"; else ng "AC-3-4 node_modules が無いと非 0 で終わる（RC=0）"; fi
  if has 'node_modules' "$OUT" && has 'npm ci' "$OUT"; then ok "AC-3-4 何が無く、先に npm ci が要ることを出す"; else ng "AC-3-4 何が無く、先に npm ci が要ることを出す"; fi
  if n_ok "$OUT" && [ -z "$CALLS" ]; then ok "AC-3-4 npm / npx を呼ばない"; else ng "AC-3-4 npm / npx を呼んだ: ${CALLS}"; fi
  if n_ok "$OUT" && [ ! -e "${d}/${ZIP_REL}" ]; then ok "AC-3-4 失敗時に zip を作らない"; else ng "AC-3-4 失敗時に zip を作った"; fi
}

ac_4_static() {
  ac_help_phony "$T_SYNC" "AC-4-1"
  if has 'devcontainer' "$DESC" && has '資格情報' "$DESC"; then ok "AC-4-1 説明が devcontainer の外で自分の資格情報で実行することを示す"; else ng "AC-4-1 説明が devcontainer の外で自分の資格情報で実行することを示す（説明: ${DESC:-無}）"; fi
  local n nm raw; n="$(mk_n "$T_SYNC" STATIC_ASSETS_BUCKET=dummy-bucket)"; raw="$(raw_recipe "$T_SYNC")"; nm="$(printf '%s\n' "$n" | strip_msgs)"
  if has 'aws s3 sync' "$n"; then ok "AC-4-4 レシピが aws s3 sync を呼ぶ"; else ng "AC-4-4 レシピが aws s3 sync を呼ぶ"; fi
  if n_ok "$n" && ! has 'create-invalidation|aws[[:space:]]+cloudfront' "$nm"; then ok "AC-4-4 create-invalidation を呼ばない"; else ng "AC-4-4 create-invalidation を呼ばない（または展開結果が空）"; fi
  if n_ok "$n" && ! has '--delete' "$nm"; then ok "AC-4-8 --delete を付けない"; else ng "AC-4-8 --delete を付けない（または展開結果が空）"; fi
  if n_ok "$n" && ! has '--cache-control' "$nm"; then ok "AC-4-8 --cache-control を付けない"; else ng "AC-4-8 --cache-control を付けない（または展開結果が空）"; fi
  has '--delete' 'aws s3 sync --delete' || ng "AC-4-8 陽性対照: 正規表現が --delete を拾えない"
  if n_ok "$n" && ! has '(^|[[:space:];&|])terraform[[:space:]]+(init|plan|apply|destroy|fmt|validate|test|output)' "$nm"; then ok "AC-4-9 terraform を呼ばない"; else ng "AC-4-9 terraform を呼ばない（または展開結果が空）"; fi
  # 4-5 資格情報
  local mf_bad
  mf_bad="$(printf '%s\n' "$raw" | command grep -E -- '--profile|AWS_PROFILE|AWS_ACCESS_KEY|AWS_SECRET|AWS_SESSION|arn:aws' || true)"
  if [ -n "$raw" ] && [ -z "$mf_bad" ] && ! command grep -qE 'AKIA[0-9A-Z]{16}' "${ROOT}/Makefile"; then ok "AC-4-5 レシピに資格情報・プロファイル・ロール ARN が無い"; else ng "AC-4-5 レシピに資格情報・プロファイル・ロール ARN が無い（または空）: ${mf_bad}"; fi
  if ! command grep -qE '^[[:space:]]*(export[[:space:]]+)?STATIC_ASSETS_BUCKET[[:space:]]*(\?=|:=|::=|=)[[:space:]]*[^[:space:]#]' "${ROOT}/Makefile"; then ok "AC-4-5 STATIC_ASSETS_BUCKET に既定値を置かない"; else ng "AC-4-5 STATIC_ASSETS_BUCKET に既定値を置いた"; fi
  if [ -n "$raw" ] && ! printf '%s\n' "$raw" | command grep -oE 's3://[^[:space:]"]*' | command grep -qvE '^s3://\$'; then ok "AC-4-2 バケット名の実値を Makefile に書かない（s3:// の後は変数）"; else ng "AC-4-2 バケット名の実値を Makefile に書かない（または空）"; fi
}

# --- 4-2〜4-4・4-10・4-11（偽の aws。サンドボックスで実行）---------------------
ac_4_sandbox() {
  local d keys_expected
  # 成功系: 4-3 載せる対象とキー・4-4 手段・4-5・4-8
  d="$(mk_sandbox s_ok 1)"
  run_in "$d" fake "$T_SYNC" STATIC_ASSETS_BUCKET=dummy-bucket-0000
  [ "$RC" -eq 0 ] && ok "AC-4-3 前提が揃っていれば成功する" || ng "AC-4-3 前提が揃っていれば成功する（RC=${RC}: ${OUT}）"
  if [ -n "$CALLS" ] && ! printf '%s\n' "$CALLS" | command grep -qvE '^s3 sync '; then ok "AC-4-4 aws の呼び出しはすべて s3 sync"; else ng "AC-4-4 aws の呼び出しはすべて s3 sync（実測: ${CALLS:-呼ばれず}）"; fi
  if [ -n "$CALLS" ] && ! has '--delete|--cache-control|cloudfront|create-invalidation|--profile' "$CALLS"; then ok "AC-4-4/4-5/4-8 実引数に --delete・--cache-control・cloudfront・--profile が無い"; else ng "AC-4-4/4-5/4-8 実引数に --delete・--cache-control・cloudfront・--profile が無い（実測: ${CALLS:-呼ばれず}）"; fi
  keys_expected="$(printf 's3://dummy-bucket-0000/%s\n' _next/static/chunks/a.js _next/static/css/b.css _next/static/media/c.woff2 | sort)"
  if [ "$(printf '%s\n' "$KEYS" | sort | command grep -v '^$')" = "$keys_expected" ]; then
    ok "AC-4-3 載るキーが ${STATIC_PATH_SPEC} の下のファイルだけで、パスの先頭の / を除いたものに一致する"
  else
    ng "AC-4-3 載るキーが ${STATIC_PATH_SPEC} の下のファイルだけで、パスの先頭の / を除いたものに一致する（実測: $(printf '%s' "$KEYS" | tr '\n' ' ')）"
  fi
  # 4-2: バケット名が無い・空
  d="$(mk_sandbox s_nobucket 1)"
  run_in "$d" fake "$T_SYNC"
  if [ "$RC" -ne 0 ] && has 'STATIC_ASSETS_BUCKET' "$OUT" && [ -z "$CALLS" ]; then ok "AC-4-2 バケット名が無いと aws を呼ばずに非 0 で、足りないものを出す"; else ng "AC-4-2 バケット名が無いと aws を呼ばずに非 0 で、足りないものを出す（RC=${RC} CALLS=${CALLS:-無}）"; fi
  run_in "$d" fake "$T_SYNC" STATIC_ASSETS_BUCKET=
  if [ "$RC" -ne 0 ] && has 'STATIC_ASSETS_BUCKET' "$OUT" && [ -z "$CALLS" ]; then ok "AC-4-2 バケット名が空でも aws を呼ばずに非 0 で終わる"; else ng "AC-4-2 バケット名が空でも aws を呼ばずに非 0 で終わる（RC=${RC} CALLS=${CALLS:-無}）"; fi
  # 4-3: 静的アセットの出力が無い
  d="$(mk_sandbox s_noassets 0)"
  run_in "$d" fake "$T_SYNC" STATIC_ASSETS_BUCKET=dummy-bucket-0000
  if [ "$RC" -ne 0 ] && has "$T_BUILD" "$OUT" && [ -z "$CALLS" ]; then ok "AC-4-3 出力が無いと aws を呼ばずに非 0 で、先に ${T_BUILD} が要ることを出す"; else ng "AC-4-3 出力が無いと aws を呼ばずに非 0 で、先に ${T_BUILD} が要ることを出す（RC=${RC} CALLS=${CALLS:-無}）"; fi
  if n_ok "$OUT" && [ ! -e "${d}/lambda-artifacts" ] && [ ! -e "${d}/apps/web/${OUT_DIR}" ]; then ok "AC-4-3 ビルドを暗黙に走らせない"; else ng "AC-4-3 ビルドを暗黙に走らせた（成果物が作られた）"; fi
  # 4-11: 順序（バケット → 出力 → aws）。aws が PATH に無い環境では 3つ全部欠けた状態も見る
  local pm=fake; aws_on_path || pm=real
  d="$(mk_sandbox s_all_missing 0)"
  run_in "$d" "$pm" "$T_SYNC"
  if [ "$RC" -ne 0 ] && has 'STATIC_ASSETS_BUCKET' "$OUT" && ! has "$T_BUILD" "$OUT"; then ok "AC-4-11 3つとも欠けるとき、最初の STATIC_ASSETS_BUCKET だけを出す"; else ng "AC-4-11 3つとも欠けるとき、最初の STATIC_ASSETS_BUCKET だけを出す（RC=${RC}）"; fi
  run_in "$d" "$pm" "$T_SYNC" STATIC_ASSETS_BUCKET=dummy-bucket-0000
  if [ "$RC" -ne 0 ] && has "$T_BUILD" "$OUT"; then ok "AC-4-11 出力と aws が欠けるとき、4-3（${T_BUILD}）を先に出す"; else ng "AC-4-11 出力と aws が欠けるとき、4-3（${T_BUILD}）を先に出す（RC=${RC}）"; fi
  # 4-10: aws が無い
  if aws_on_path; then
    echo "  skip: AC-4-10 / 4-11 の aws 無しの実行は、この環境の PATH に aws がある（devcontainer では実行される）"
  else
    d="$(mk_sandbox s_noaws 1)"
    run_in "$d" real "$T_SYNC" STATIC_ASSETS_BUCKET=dummy-bucket-0000
    if [ "$RC" -ne 0 ] && has 'aws' "$OUT" && has 'devcontainer' "$OUT"; then ok "AC-4-10 aws が無いと、aws CLI が要ること・devcontainer の外で人が実行することを出して非 0"; else ng "AC-4-10 aws が無いと、aws CLI が要ること・devcontainer の外で人が実行することを出して非 0（RC=${RC}）"; fi
  fi
}

# --- Makefile の依存と呼び出し: 3-14 ①・4-7・4-9・6-9 --------------------------
deps_hit() {
  awk -F: -v a="$T_BUILD" -v b="$T_SYNC" '/^[A-Za-z0-9_][A-Za-z0-9_.-]*:([^=]|$)/ {
    t = $1; rest = substr($0, index($0, ":") + 1); n = split(rest, w, /[ \t]+/)
    for (i = 1; i <= n; i++) if (w[i] == a || w[i] == b) print t ": " w[i] }'
}
ac_make_graph() {
  local db hits calls tab; tab="$(printf '\t')"
  db="$(make -C "$ROOT" --no-print-directory -qp 2>/dev/null)"
  if [ -z "$(printf 'verify: lint %s\n' "$T_BUILD" | deps_hit)" ]; then ng "AC-3-14 ① 陽性対照: 依存の検出器が合成の依存を拾えない"; fi
  if [ -z "$db" ]; then ng "AC-3-14 ① make -qp の出力が空（検査が空洞）"; return; fi
  hits="$(printf '%s\n' "$db" | deps_hit)"
  if [ -z "$hits" ]; then ok "AC-3-14 ① / AC-4-7 どのターゲットの依存にも ${T_BUILD}・${T_SYNC} を入れない"; else ng "AC-3-14 ① / AC-4-7 ターゲットの依存に入っている: $(printf '%s' "$hits" | tr '\n' ' ')"; fi
  calls="$(printf '%s\n' "$db" | command grep -E "^${tab}.*(\\\$\\(MAKE\\)|[[:space:]]make[[:space:]]).*(${T_BUILD}|${T_SYNC})" || true)"
  printf '%s\n' "${tab}@\$(MAKE) ${T_SYNC}" | command grep -qE "^${tab}.*(\\\$\\(MAKE\\)|[[:space:]]make[[:space:]]).*(${T_BUILD}|${T_SYNC})" || ng "AC-4-9 陽性対照: レシピの \$(MAKE) 呼び出しの検出器が合成の行を拾えない"
  if [ -z "$calls" ]; then ok "AC-4-9 / 6-9 どのレシピも ${T_BUILD}・${T_SYNC} を make で呼ばない"; else ng "AC-4-9 / 6-9 レシピが make で呼んでいる: ${calls}"; fi
}

# --- ワークフロー・Makefile を読む: 3-14 ②③・4-6・6-1・6-3・6-9 ----------------
ac_workflows_and_forbidden() {
  local pat='build-lambda-bff-ssr|sync-static-assets|aws[[:space:]]+s3|create-invalidation|terraform[[:space:]]+apply|test-bff-ssr-artifact'
  has "$pat" 'run: aws s3 sync' || ng "AC-3-14 陽性対照: ワークフロー検査の正規表現が aws s3 を拾えない"
  local w; w="$(command grep -rnE -- "$pat" "${ROOT}/.github/workflows" 2>/dev/null || true)"
  if [ -d "${ROOT}/.github/workflows" ] && [ -z "$w" ]; then ok "AC-3-14 ②③ / 4-6 / 6-1 / 6-9 ワークフローが ${T_BUILD}・${T_SYNC}・aws s3・create-invalidation・terraform apply・本スクリプトを呼ばない"; else ng "AC-3-14 ②③ / 4-6 / 6-1 / 6-9 ワークフローに該当がある: ${w}"; fi
  if ! command grep -qE 'test-bff-ssr-artifact' "${ROOT}/Makefile"; then ok "AC-3-14 ③ Makefile が本スクリプトを呼ばない"; else ng "AC-3-14 ③ Makefile が本スクリプトを呼んでいる"; fi
  if ! command grep -qE 'create-invalidation|aws[[:space:]]+cloudfront' "${ROOT}/Makefile"; then ok "AC-6-3 CloudFront の無効化を行う手段が Makefile に無い"; else ng "AC-6-3 CloudFront の無効化を行う手段が Makefile にある"; fi
}

ac_6() {
  chk "AC-3-9 / 6-2 / 6-4 infra/ を変えていない（develop との分岐点との差分が無い）" unchanged_since_base infra
  if ! command grep -rqE 'null_resource|local-exec|archive_file' "${ROOT}/infra/terraform" --include='*.tf'; then ok "AC-6-5 Terraform の中でビルドしない（null_resource・local-exec・archive_file が無い）"; else ng "AC-6-5 Terraform の中でビルドしている"; fi
  has 'null_resource|local-exec|archive_file' 'resource "null_resource" "x"' || ng "AC-6-5 陽性対照: 正規表現が null_resource を拾えない"
  if ! command grep -qE '"sst"' "${WEB}/package.json" && [ -z "$(find "$ROOT" -maxdepth 3 -name 'sst.config.*' -not -path '*/node_modules/*' 2>/dev/null)" ]; then ok "AC-6-6 SST を導入していない"; else ng "AC-6-6 SST を導入している"; fi
  chk "AC-6-7 .devcontainer/ と .gitleaks.toml を変えていない（D-16 は前半で入済み）" unchanged_since_base .devcontainer .gitleaks.toml
  chk "AC-6-8 ADR を足していない（docs/adr に差分が無い）" unchanged_since_base docs/adr
}

# --- 実ビルド: 3-2・3-3 ①⑤・3-4・3-5〜3-7・3-10〜3-12 ---------------------------
ZIPCHECK_PY='
import json, os, sys, zipfile
zip_path, src, bundle_rel, module, assets = sys.argv[1:6]
lim_zip, lim_unz = int(sys.argv[6]), int(sys.argv[7])
z = zipfile.ZipFile(zip_path)
names = z.namelist()
files = {n for n in names if not n.endswith("/")}
expect = set()
for d, _, fs in os.walk(src, followlinks=True):
    for f in fs:
        expect.add(os.path.relpath(os.path.join(d, f), src).replace(os.sep, "/"))
def res(tag, cond, detail=""):
    print(("ok " if cond else "ng ") + tag + ((" " + detail) if detail else ""))
cands = [module + e for e in (".js", ".mjs", ".cjs")]
res("3-5①a handler module at root", any(c in files for c in cands), "candidates=%s" % cands)
child = os.path.basename(bundle_rel.rstrip("/"))
bad = [n for n in names if n.startswith("./") or n.startswith("/") or n.startswith(bundle_rel.rstrip("/") + "/")
       or n.startswith(".open-next/") or (n.startswith(child + "/") and not os.path.isdir(os.path.join(src, child)))]
res("3-5①b no directory prefix", not bad, "bad=%s" % bad[:3])
res("3-6 file set equals server function dir", files == expect,
    "extra=%s missing=%s" % (sorted(files - expect)[:3], sorted(expect - files)[:3]))
unz = sum(i.file_size for i in z.infolist())
zs = os.path.getsize(zip_path)
res("3-10 zip size %d <= %d" % (zs, lim_zip), zs <= lim_zip)
res("3-10 unzipped size %d <= %d" % (unz, lim_unz), unz <= lim_unz)
bid = [n for n in files if n.endswith(".next/BUILD_ID")]
a = open(os.path.join(assets, "BUILD_ID")).read() if os.path.exists(os.path.join(assets, "BUILD_ID")) else None
b = z.read(bid[0]).decode() if bid else None
res("3-7 BUILD_ID in zip equals BUILD_ID in assets (same build)", a is not None and a == b, "zip=%r assets=%r" % (b, a))
'
NODE_LOAD_JS='
const { pathToFileURL } = require("url");
(async () => {
  const m = await import(pathToFileURL(process.argv[1]).href);
  const f = m[process.argv[2]] ?? (m.default && m.default[process.argv[2]]);
  process.exit(typeof f === "function" ? 0 : 3);
})().catch((e) => { console.error(String(e)); process.exit(4); });
'

ac_3_build() {
  local zip="${ROOT}/${ZIP_REL}" assets="${WEB}/${OUT_DIR}/assets"
  local before_id before_pkg lint_b test_b scan_b
  before_id="$(cat "${assets}/BUILD_ID" 2>/dev/null || true)"
  before_pkg="$(cd "$WEB" && sha256sum package.json package-lock.json)"
  # 事前に古い zip を置く（3-3 ③: 古い zip を消すこと）
  [ -d "${ROOT}/lambda-artifacts/bff-ssr" ] || stale_created=1
  mkdir -p "${ROOT}/lambda-artifacts/bff-ssr"
  printf 'stale\n' >"${TMP_ROOT}/stale-marker.txt"
  (cd "$TMP_ROOT" && rm -f stale.zip && python3 -m zipfile -c "${zip}" stale-marker.txt)
  # 3-12 の比較の起点
  (make -C "$ROOT" --no-print-directory lint-web >/dev/null 2>&1); lint_b=$?
  (make -C "$ROOT" --no-print-directory test-web >/dev/null 2>&1); test_b=$?
  (make -C "$ROOT" --no-print-directory scan-secrets >/dev/null 2>&1); scan_b=$?

  local log="${TMP_ROOT}/build.log" rc
  (cd "$ROOT" && make --no-print-directory "$T_BUILD" >"$log" 2>&1); rc=$?
  if [ "$rc" -eq 0 ]; then ok "AC-3-2 make ${T_BUILD} を引数なしで実行でき、成功する"; else
    ng "AC-3-2 make ${T_BUILD} を引数なしで実行でき、成功する（RC=${rc}。末尾: $(tail -n 3 "$log" | tr '\n' '|'))"
    if command grep -qE 'ENOTFOUND|EAI_AGAIN|ECONNREFUSED|ETIMEDOUT|getaddrinfo|fetch failed' "$log"; then
      echo "  STOP: AC-3-11 ビルドが通信の失敗で落ちた疑い。allowlist・Dockerfile を変えず、停止して人間へ上げる"
    fi
    rm -f "$zip"
    ng "AC-3 以降の実ビルドに依存する検査は、ビルドが成功しないため評価できない（3-3 ①⑤・3-5・3-6・3-7・3-10・3-12 ②）"
    return
  fi
  [ "$(head -n1 "$log")" = "==> ${T_BUILD}" ] && ok "AC-3-3 ① 最初の行が ==> ${T_BUILD}" || ng "AC-3-3 ① 最初の行が ==> ${T_BUILD}（実測: $(head -n1 "$log")）"
  [ "$(command grep -v '^[[:space:]]*$' "$log" | tail -n1)" = "  -> ${ZIP_REL}" ] && ok "AC-3-3 ⑤ 最後の行が '  -> ${ZIP_REL}'" || ng "AC-3-3 ⑤ 最後の行が '  -> ${ZIP_REL}'（実測: $(command grep -v '^[[:space:]]*$' "$log" | tail -n1)）"
  [ -f "$zip" ] && ok "AC-3-3 ② zip が ${ZIP_REL} にある" || { ng "AC-3-3 ② zip が ${ZIP_REL} に無い"; return; }
  if python3 -m zipfile -l "$zip" 2>/dev/null | command grep -qF 'stale-marker.txt'; then ng "AC-3-3 ③ 古い zip を消していない"; else ok "AC-3-3 ③ 古い zip を消してから作る"; fi
  [ "$(cd "$WEB" && sha256sum package.json package-lock.json)" = "$before_pkg" ] && ok "AC-3-4 package.json・package-lock.json を書き換えない" || ng "AC-3-4 package.json・package-lock.json を書き換えた"

  # 3-5 / 3-6 / 3-7 / 3-10
  local bundle_rel module fn
  bundle_rel="$(node -e 'console.log(JSON.parse(require("fs").readFileSync(process.argv[1],"utf8")).origins.default.bundle)' "${WEB}/${OUT_DIR}/open-next.output.json" 2>/dev/null)"
  module="${HANDLER_SPEC%.*}"; fn="${HANDLER_SPEC##*.}"
  if [ -z "$bundle_rel" ] || [ -z "$HANDLER_SPEC" ]; then ng "AC-3-5 サーバー関数のディレクトリ（output.json）またはハンドラの指定（lambda_bff_ssr.tf）を読めない"; return; fi
  local line
  while IFS= read -r line; do
    case "$line" in ok\ *) ok "AC-${line#ok }" ;; ng\ *) ng "AC-${line#ng }" ;; esac
  done < <(python3 -I -c "$ZIPCHECK_PY" "$zip" "${WEB}/${bundle_rel}" "$bundle_rel" "$module" "$assets" "$LIMIT_ZIP_BYTES" "$LIMIT_UNZIPPED_BYTES" 2>&1)
  # 3-5 ②
  local ex="${TMP_ROOT}/extract" mod_file=""
  mkdir -p "$ex"; python3 -m zipfile -e "$zip" "$ex" >/dev/null 2>&1
  for e in .js .mjs .cjs; do [ -f "${ex}/${module}${e}" ] && mod_file="${ex}/${module}${e}" && break; done
  if [ -n "$mod_file" ] && (cd "$ex" && node -e "$NODE_LOAD_JS" "$mod_file" "$fn" >/dev/null 2>"${TMP_ROOT}/load.err"); then
    ok "AC-3-5 ② 展開して ${module} を読み込むと ${fn} が関数として公開されている（呼ばない）"
  else
    ng "AC-3-5 ② 展開して ${module} を読み込むと ${fn} が関数として公開されている（$(head -c 200 "${TMP_ROOT}/load.err" 2>/dev/null)）"
  fi
  # 3-7 静的アセットの出力
  local nstatic
  nstatic="$(find "${assets}/_next/static" -type f 2>/dev/null | wc -l)"
  if [ "$nstatic" -gt 0 ] && [ -f "${assets}/BUILD_ID" ]; then ok "AC-3-7 同じ実行で静的アセットが出力される（_next/static に ${nstatic} ファイル）"; else ng "AC-3-7 同じ実行で静的アセットが出力される"; fi
  if [ -n "$before_id" ]; then
    [ "$(cat "${assets}/BUILD_ID")" != "$before_id" ] && ok "AC-3-7 今回のビルドで作り直された（BUILD_ID が更新された）" || ng "AC-3-7 BUILD_ID が前回のまま（ビルドが静的アセットを作り直していない）"
  fi
  # 3-12 ②
  local lint_a test_a scan_a
  (make -C "$ROOT" --no-print-directory lint-web >/dev/null 2>&1); lint_a=$?
  (make -C "$ROOT" --no-print-directory test-web >/dev/null 2>&1); test_a=$?
  (make -C "$ROOT" --no-print-directory scan-secrets >/dev/null 2>&1); scan_a=$?
  [ "$lint_a" = "$lint_b" ] && ok "AC-3-12 ビルド後も make lint-web の合否が変わらない（${lint_b}→${lint_a}）" || ng "AC-3-12 make lint-web の合否が変わった（${lint_b}→${lint_a}）"
  [ "$test_a" = "$test_b" ] && ok "AC-3-12 ビルド後も make test-web の合否が変わらない（${test_b}→${test_a}）" || ng "AC-3-12 make test-web の合否が変わった（${test_b}→${test_a}）"
  [ "$scan_a" = "$scan_b" ] && [ "$scan_a" = 0 ] && ok "AC-3-12 ビルド後も make scan-secrets が成功する（${scan_b}→${scan_a}）" || ng "AC-3-12 make scan-secrets の合否が変わった/失敗（${scan_b}→${scan_a}）"
}

ac_3_13() {
  if (make -C "$ROOT" --no-print-directory test-scripts >"${TMP_ROOT}/test-scripts.log" 2>&1); then ok "AC-3-13 make test-scripts が成功する"; else ng "AC-3-13 make test-scripts が失敗する（NG 行: $(command grep -E '^  NG' "${TMP_ROOT}/test-scripts.log" | tr '\n' '|')）"; fi
}

echo "==> test-bff-ssr-artifact"
TMP_ROOT="$(mktemp -d)"
make_fakes
ac_1_6
ac_3_8
ac_3_12
ac_3_1_3_3_static
ac_3_4_sandbox
ac_4_static
ac_4_sandbox
ac_make_graph
ac_workflows_and_forbidden
ac_6
ac_3_build
ac_3_13

echo "pass=${pass} fail=${fail}"
[ "$fail" -eq 0 ]
