#!/usr/bin/env bash
# BFF/SSR の成果物（OpenNext）の検査のうち、単体で実行するもの（Issue #192 前半）。
#
# 仕様の単一情報源: docs/specs/bff-ssr-artifact-and-static-assets.md
#   AC-1-6（直接依存を1つだけ足す）・AC-3-8（OpenNext のビルドの出力先の無視のみ）・
#   AC-3-12 ①（lint と型検査が出力先を検査の対象に取らない）。
#
# 【単体で実行する。Makefile のどのターゲットからも、.github/workflows/ からも呼ばない】
#   AC-3-14 ③（D-9 が退けた形にしないため）。AC-1-6 は make test に常設すると、後の
#   正当な依存追加まで落ちる。使い方:  bash .github/scripts/test-bff-ssr-artifact.sh
#   後半の AC-3（zip の形など）の検査は、このスクリプトへ足す。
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
  if [ "$added" = "@opennextjs/aws" ]; then
    ok "AC-1-6 足した直接依存は @opennextjs/aws の1つだけ"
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
cleanup() {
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
}

echo "==> test-bff-ssr-artifact"
ac_1_6
ac_3_8
ac_3_12

echo "pass=${pass} fail=${fail}"
[ "$fail" -eq 0 ]
