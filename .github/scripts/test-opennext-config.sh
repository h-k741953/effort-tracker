#!/usr/bin/env bash
# OpenNext の導入・設定・README 同期の契約テスト（Issue #192 前半）。
#
# 仕様の単一情報源: docs/specs/bff-ssr-artifact-and-static-assets.md
#   AC-1（1-1・1-2・1-3）・AC-2（2-1〜2-4）・AC-8（8-2・8-3）。
#
# 【make test-scripts に合流させる】
#   AC-1・AC-2-1〜2-4・AC-8 の検査は make test の経路に入れてよい（仕様に禁止条文なし）。
#   AC-1-6（直接依存を1つだけ足す）と AC-1-4・AC-1-7（npm ci を実際に走らせる）は
#   make test に常設しない。前者は test-bff-ssr-artifact.sh（単体実行）、後者は
#   implementer 工程の手での確認と PR 記録に回す。
#
# 【設定ファイル名・設定の形は OpenNext の規約】
#   設定ファイルは apps/web/open-next.config.ts。default.override に
#   wrapper / converter / incrementalCache / tagCache / queue を書く。
#
# 使い方: bash .github/scripts/test-opennext-config.sh [repo_root]
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="${1:-$(cd "${SCRIPT_DIR}/../.." && pwd)}"
WEB="${ROOT}/apps/web"
PKG="${WEB}/package.json"
LOCK="${WEB}/package-lock.json"
README="${ROOT}/README.md"
CONFIG="${WEB}/open-next.config.ts"

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "  ok: $1"; }
ng() { fail=$((fail + 1)); echo "  NG: $1"; }

# check <名前> <コマンド...> : コマンドが 0 なら ok
check() {
  local name="$1"
  shift
  if "$@" >/dev/null 2>&1; then ok "$name"; else ng "$name"; fi
}

# --- AC-1 -------------------------------------------------------------------
# 1-1: devDependencies にあり、dependencies に無い
ac_1_1() {
  node -e '
    const p = require(process.argv[1]);
    const dev = p.devDependencies && p.devDependencies["@opennextjs/aws"];
    const dep = p.dependencies && p.dependencies["@opennextjs/aws"];
    process.exit(typeof dev === "string" && dev !== "" && dep === undefined ? 0 : 1);
  ' "$PKG"
}

# 1-2: 厳密な版（x.y.z、またはプレリリース接尾辞付き）。判定は stdin ではなく引数の値で行う。
exact_version() {
  node -e '
    const v = process.argv[1];
    process.exit(/^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z]+(\.[0-9A-Za-z]+)*)?$/.test(v) ? 0 : 1);
  ' "$1"
}
pkg_opennext_version() {
  node -e '
    const p = require(process.argv[1]);
    process.stdout.write((p.devDependencies && p.devDependencies["@opennextjs/aws"]) || "");
  ' "$PKG"
}
ac_1_2() {
  local v
  v="$(pkg_opennext_version)"
  [ -n "$v" ] && exact_version "$v"
}

# 1-3: lock に記録され、版が 1-2 の値と一致する（root の devDependencies と node_modules の実体の両方）
ac_1_3() {
  node -e '
    const p = require(process.argv[1]);
    const l = require(process.argv[2]);
    const want = p.devDependencies && p.devDependencies["@opennextjs/aws"];
    if (!want) process.exit(1);
    const root = l.packages && l.packages[""];
    const ent = l.packages && l.packages["node_modules/@opennextjs/aws"];
    const rootOk = root && root.devDependencies && root.devDependencies["@opennextjs/aws"] === want;
    process.exit(rootOk && ent && ent.version === want ? 0 : 1);
  ' "$PKG" "$LOCK"
}

# 陽性対照: 版の指定の形の判定が、不合格の形を実際に落とすこと
self_test_exact_version() {
  local good bad
  for good in 3.1.0 3.1.0-rc.1 10.20.30; do
    exact_version "$good" || { ng "1-2 判定の陽性対照: ${good} が合格にならない"; return; }
  done
  for bad in ^3.1.0 ~3.1.0 '>=3.1.0' '<4.0.0' '=3.1.0' '*' 3.x 3.1.x latest '3.1.0 || 4.0.0' '3.1.0 - 4.0.0' 'https://example.com/a.tgz' 'file:../a' '' 3.1; do
    exact_version "$bad" && { ng "1-2 判定の陽性対照: '${bad}' が不合格にならない"; return; }
  done
  ok "1-2 判定の陽性対照（合格3形・不合格の形を列挙）"
}

# --- AC-2 -------------------------------------------------------------------
# 2-1: apps/web 直下にあり、リポジトリ直下に無い
ac_2_1() {
  [ -f "$CONFIG" ] && [ ! -e "${ROOT}/open-next.config.ts" ] && [ ! -e "${ROOT}/open-next.config.js" ]
}

# 2-2・2-4: default.override の中身を、コメントを除いた本文から読む。
#   $1 = 設定ファイル。違反を1行1件、標準出力へ。
config_violations() {
  node -e '
    const fs = require("fs");
    let src = fs.readFileSync(process.argv[1], "utf8");
    src = src.replace(/\/\*[\s\S]*?\*\//g, "").replace(/(^|[^:])\/\/.*$/gm, "$1");
    // name の直後の { ... } を括弧の対応で切り出す（本文の中の文字列は括弧を含まない前提）
    function block(text, name) {
      const m = new RegExp("(^|[\\s,{])" + name + "\\s*:\\s*\\{").exec(text);
      if (!m) return null;
      let i = m.index + m[0].length, depth = 1;
      const start = i;
      while (i < text.length && depth > 0) {
        if (text[i] === "{") depth++;
        else if (text[i] === "}") depth--;
        i++;
      }
      return depth === 0 ? text.slice(start, i - 1) : null;
    }
    const v = [];
    const def = block(src, "default");
    const ov = def === null ? null : block(def, "override");
    if (def === null) v.push("default（サーバー関数）の設定が無い");
    else if (ov === null) v.push("default.override が無い");
    else {
      const want = {
        wrapper: "aws-lambda",
        converter: "aws-apigw-v2",
        incrementalCache: "dummy",
        tagCache: "dummy",
        queue: "dummy",
      };
      for (const [k, val] of Object.entries(want)) {
        const re = new RegExp("(^|[\\s,{])" + k + "\\s*:\\s*([\"\x27`])([^\"\x27`]*)\\2");
        const m = re.exec(ov);
        if (!m) v.push("default.override." + k + " が文字列で明示されていない（期待 " + val + "）");
        else if (m[3] !== val) v.push("default.override." + k + " が " + m[3] + "（期待 " + val + "）");
      }
    }
    if (/aws-lambda-streaming/.test(src)) v.push("ストリーミングのラッパー aws-lambda-streaming を使っている");
    process.stdout.write(v.join("\n") + (v.length ? "\n" : ""));
  ' "$1"
}

ac_2_config() {
  [ -f "$CONFIG" ] || return 1
  [ -z "$(config_violations "$CONFIG")" ]
}

# 陽性対照: 判定が、各違反の形を実際に落とすこと
self_test_config() {
  local d good
  d="$(mktemp -d)"
  trap 'rm -rf "$d"' RETURN
  good='const config = {
  default: {
    override: {
      wrapper: "aws-lambda",
      converter: "aws-apigw-v2",
      incrementalCache: "dummy",
      tagCache: "dummy",
      queue: "dummy",
    },
  },
};
export default config;'
  printf '%s\n' "$good" >"$d/good.ts"
  [ -z "$(config_violations "$d/good.ts")" ] || { ng "2-2/2-4 判定の陽性対照: 正しい設定が不合格になる"; return; }
  local name from to
  while IFS='|' read -r name from to; do
    printf '%s\n' "${good//"$from"/"$to"}" >"$d/bad.ts"
    if [ -z "$(config_violations "$d/bad.ts")" ]; then
      ng "2-2/2-4 判定の陽性対照: ${name} が不合格にならない"
      return
    fi
  done <<'CASES'
wrapper を省略|      wrapper: "aws-lambda",|
converter を省略|      converter: "aws-apigw-v2",|
incrementalCache を省略|      incrementalCache: "dummy",|
tagCache を省略|      tagCache: "dummy",|
queue を省略|      queue: "dummy",|
incrementalCache を s3|incrementalCache: "dummy"|incrementalCache: "s3"
tagCache を dynamodb|tagCache: "dummy"|tagCache: "dynamodb"
queue を sqs|queue: "dummy"|queue: "sqs"
ストリーミング|wrapper: "aws-lambda"|wrapper: "aws-lambda-streaming"
別の変換器|converter: "aws-apigw-v2"|converter: "aws-apigw"
CASES
  # コメントの中の記述は数えない
  printf '%s\n' "${good//'      queue: "dummy",'/'      // queue: "dummy",'}" >"$d/bad.ts"
  [ -n "$(config_violations "$d/bad.ts")" ] || { ng "2-2/2-4 判定の陽性対照: コメントアウトした queue が合格になる"; return; }
  ok "2-2/2-4 判定の陽性対照（正常・各違反・コメントアウト）"
}

# --- AC-8 -------------------------------------------------------------------
# README の表の行の列を取り出す: row_col <名前> <列番号(1始まり)>
row_col() {
  node -e '
    const fs = require("fs");
    const name = process.argv[1], idx = Number(process.argv[2]);
    for (const line of fs.readFileSync(process.argv[3], "utf8").split("\n")) {
      if (!line.startsWith("|")) continue;
      const cols = line.split("|").slice(1, -1).map((s) => s.trim());
      if (cols[0].replace(/`/g, "") === name) { process.stdout.write(cols[idx - 1] || ""); process.exit(0); }
    }
    process.exit(1);
  ' "$1" "$2" "$README"
}

# 8-2: README の表の @opennextjs/aws の行（1つだけ）
ac_8_2() {
  local n v loc
  n="$(node -e '
    const fs = require("fs");
    let n = 0;
    for (const line of fs.readFileSync(process.argv[1], "utf8").split("\n")) {
      if (!line.startsWith("|")) continue;
      if (line.split("|")[1].trim().replace(/`/g, "") === "@opennextjs/aws") n++;
    }
    process.stdout.write(String(n));
  ' "$README")"
  [ "$n" = "1" ] || return 1
  v="$(row_col '@opennextjs/aws' 2)"
  loc="$(row_col '@opennextjs/aws' 3)"
  [ -n "$v" ] && [ "$v" = "$(pkg_opennext_version)" ] || return 1
  [ "$loc" = '`apps/web/package.json` / `apps/web/package-lock.json`' ]
}

# 8-3: Next.js の行の版が package.json の next の指定と一致（範囲指定なら lock の実体を併記）
ac_8_3() {
  local v spec actual
  v="$(row_col 'Next.js' 2)" || return 1
  spec="$(node -e 'process.stdout.write(require(process.argv[1]).dependencies.next)' "$PKG")"
  actual="$(node -e 'process.stdout.write(require(process.argv[1]).packages["node_modules/next"].version)' "$LOCK")"
  if exact_version "$spec"; then
    [ "$v" = "$spec" ]
  else
    case "$v" in
      "$spec"*"$actual"*) return 0 ;;
      *) return 1 ;;
    esac
  fi
}

echo "==> test-opennext-config"
check "AC-1-1 @opennextjs/aws が devDependencies にあり dependencies に無い" ac_1_1
check "AC-1-2 版の指定が厳密な版である" ac_1_2
self_test_exact_version
check "AC-1-3 lock に記録され版が package.json と一致する" ac_1_3
check "AC-2-1 設定が apps/web 直下にあり、リポジトリ直下に無い" ac_2_1
check "AC-2-2/2-4 default.override が3つの dummy とラッパー・変換器を明示している" ac_2_config
self_test_config
check "AC-8-2 README の表に @opennextjs/aws の行が1つあり、版・固定箇所が一致する" ac_8_2
check "AC-8-3 README の Next.js の行の版が package.json の next と一致する" ac_8_3

echo "pass=${pass} fail=${fail}"
[ "$fail" -eq 0 ]
