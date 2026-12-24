#!/usr/bin/env bash
# make lint-tf・make test-tf の隔離（手元の実値ファイルから切り離すこと）を、
# 偽の terraform を PATH の先頭に差し込んで検査する fixture テスト。
#
# 仕様の単一情報源:
#   docs/specs/infra-terraform.md AC-13（13-1〜13-8）・D-31・12-52
#   docs/adr/0028-keep-deploy-secrets-outside-worktree.md
#
# 判定の中身（(A)〜(I)、偽の terraform がすること、陽性対照の変異 M1〜M18）は
# 13-7 が持つ。ここへ書き写さない。各検査の見出しに 13-7 の記号だけを付ける。
#
# 【実際の make ターゲットを呼ぶ】（13-7 ①）
#   TF_DIR・TF_BOOTSTRAP_DIR を一時のディレクトリへ差し替えて
#   `make lint-tf` / `make test-tf` を呼ぶ。Makefile の写しを検査しない。
#
# 【本物の terraform の振る舞いは確かめない】（12-52）
#
# 単体実行: bash .github/scripts/test-tf-isolation.sh
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

pass=0
fail=0
ok() { pass=$((pass + 1)); printf '  ok   %s\n' "$1"; }
ng() { fail=$((fail + 1)); printf '  FAIL %s\n' "$1"; shift; [ $# -gt 0 ] && printf '       | %s\n' "$@"; }

echo "==> test-tf-isolation"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
WORK="$(cd "$WORK" && pwd -P)"

# 番兵（出力に出てはならない値）と対照（残らなければならない値）
S_FILE='SENTINEL_TFVARS_7f3a91'
S_VAR='SENTINEL_TF_VAR_52c0de'
S_CLI='SENTINEL_TF_CLI_ARGS_9b11e4'
S_CLI_FMT='SENTINEL_TF_CLI_ARGS_FMT_3d8f20'
S_CLI_INIT='SENTINEL_TF_CLI_ARGS_INIT_44aa01'
S_CLI_VALIDATE='SENTINEL_TF_CLI_ARGS_VALIDATE_6e2c77'
S_CLI_TEST='SENTINEL_TF_CLI_ARGS_TEST_81bd35'
S_CLI_PLAN='SENTINEL_TF_CLI_ARGS_PLAN_c05e92'
CONTROL_NAME='TF_CLI_CONFIG_FILE'
CONTROL_VALUE='CONTROL_TF_CLI_CONFIG_FILE_1d9e6a'

AUTOLOAD_FORMS=(terraform.tfvars terraform.tfvars.json prod.auto.tfvars prod.auto.tfvars.json)

# -----------------------------------------------------------------------------
# 偽の terraform（13-7 ②）
#
# 1呼び出しにつき、記録ディレクトリ $FAKE_TF_REC へ1ファイルを書く。
#   dir=<その呼び出しのディレクトリ（-chdir の値、無ければ作業ディレクトリ）>
#   cwd=<呼ばれたときの作業ディレクトリ>
#   arg=<引数>（1引数1行）
#   env=<名前>=<値>（TF_DATA_DIR・TF_VAR_*・TF_CLI_ARGS・TF_CLI_ARGS_*・対照の変数）
# 漏えいを模す: その呼び出しのディレクトリの直下にある自動で読み込まれる変数
# ファイルの中身と、受け取った TF_VAR_*・TF_CLI_ARGS*・の値を標準出力と標準
# エラーの両方へ出す（init の標準出力を捨てる実装でも見えるように）。
# 受け取った TF_DATA_DIR のディレクトリを作り、ファイルを1つ置く。
# FAKE_TF_FAIL_DIR が指す構成について受けた最初の呼び出しで非0を返す。
# -----------------------------------------------------------------------------
mkdir -p "$WORK/bin"
cat > "$WORK/bin/terraform" <<'FAKE'
#!/usr/bin/env bash
set -u
cwd="$(pwd -P)"
dir="$cwd"
for a in "$@"; do
  case "$a" in
    -chdir=*) d="${a#-chdir=}"; case "$d" in /*) dir="$d" ;; *) dir="$cwd/$d" ;; esac ;;
  esac
done
n="$(ls "$FAKE_TF_REC" | wc -l)"
rec="$FAKE_TF_REC/$(printf '%04d' $((n + 1)))"
{
  printf 'dir=%s\n' "$dir"
  printf 'cwd=%s\n' "$cwd"
  for a in "$@"; do printf 'arg=%s\n' "$a"; done
  env | LC_ALL=C sort | while IFS= read -r line; do
    case "$line" in
      TF_DATA_DIR=*|TF_VAR_*|TF_CLI_ARGS=*|TF_CLI_ARGS_*|TF_CLI_CONFIG_FILE=*) printf 'env=%s\n' "$line" ;;
    esac
  done
} > "$rec"
# 漏えいを模す
# 13-4 の4つの形（ドット始まりを含む）を、受け継いだ noglob に依らずに出す
set +f
for f in "$dir"/* "$dir"/.*; do
  [ -f "$f" ] || continue
  case "${f##*/}" in
    terraform.tfvars|terraform.tfvars.json|*.auto.tfvars|*.auto.tfvars.json) cat "$f"; cat "$f" >&2 ;;
  esac
done
env | while IFS= read -r line; do
  case "$line" in
    TF_VAR_*|TF_CLI_ARGS=*|TF_CLI_ARGS_*) printf '%s\n' "$line"; printf '%s\n' "$line" >&2 ;;
  esac
done
# TF_DATA_DIR を作る（本物の init が書き込むことを模す）
if [ -n "${TF_DATA_DIR:-}" ]; then
  case "$TF_DATA_DIR" in /*) dd="$TF_DATA_DIR" ;; *) dd="$dir/$TF_DATA_DIR" ;; esac
  mkdir -p "$dd" && : > "$dd/fake-terraform-was-here"
fi
# 失敗の注入
if [ -n "${FAKE_TF_FAIL_DIR:-}" ]; then
  rd="$(cd "$dir" 2>/dev/null && pwd -P)"
  if [ "$rd" = "$FAKE_TF_FAIL_DIR" ] && [ ! -e "$FAKE_TF_REC.failed" ]; then
    : > "$FAKE_TF_REC.failed"
    exit 1
  fi
fi
exit 0
FAKE
chmod +x "$WORK/bin/terraform"

# -----------------------------------------------------------------------------
# 実行の補助
# -----------------------------------------------------------------------------
CFG_TF=""
CFG_BS=""
REC=""
OUT=""
RC=0

# 構成を用意する。$1: with-tf | empty | absent
setup_cfgs() {
  local mode="$1" base
  base="$(mktemp -d "$WORK/run.XXXXXX")"
  CFG_TF="$base/cfg/terraform"
  CFG_BS="$base/cfg/bootstrap"
  REC="$base/rec"
  OUT="$base/out"
  mkdir -p "$REC" "$OUT"
  case "$mode" in
    with-tf)
      mkdir -p "$CFG_TF" "$CFG_BS"
      echo 'terraform {}' > "$CFG_TF/main.tf"
      echo 'terraform {}' > "$CFG_BS/main.tf"
      CFG_TF="$(cd "$CFG_TF" && pwd -P)"; CFG_BS="$(cd "$CFG_BS" && pwd -P)" ;;
    empty)
      mkdir -p "$CFG_TF" "$CFG_BS"
      echo 'not tf' > "$CFG_TF/README.md"
      CFG_TF="$(cd "$CFG_TF" && pwd -P)"; CFG_BS="$(cd "$CFG_BS" && pwd -P)" ;;
    absent) ;;
  esac
}

# make を呼ぶ。$1: ターゲット。残りは env に渡す追加の NAME=VALUE。
run_target() {
  local target="$1"; shift
  env -u TF_DATA_DIR -u TF_CLI_CONFIG_FILE \
    PATH="$WORK/bin:$PATH" FAKE_TF_REC="$REC" "$@" \
    make --no-print-directory -C "$REPO_ROOT" "$target" \
      TF_DIR="$CFG_TF" TF_BOOTSTRAP_DIR="$CFG_BS" \
      > "$OUT/stdout" 2> "$OUT/stderr"
  RC=$?
}

recs() { ls "$REC" 2>/dev/null | command grep -E '^[0-9]{4}$' | sort | sed "s|^|$REC/|"; }

# 呼び出しの構成。tf / bs / other
rec_cfg() {
  local d rd
  d="$(sed -n 's/^dir=//p' "$1" | head -1)"
  rd="$(cd "$d" 2>/dev/null && pwd -P)" || rd="$d"
  if [ "$rd" = "$CFG_TF" ]; then echo tf
  elif [ "$rd" = "$CFG_BS" ]; then echo bs
  else echo other
  fi
}
rec_dir() { local d; d="$(sed -n 's/^dir=//p' "$1" | head -1)"; (cd "$d" 2>/dev/null && pwd -P) || echo "$d"; }
# サブコマンド（- で始まらない最初の引数）
rec_sub() { sed -n 's/^arg=//p' "$1" | command grep -v '^-' | head -1; }
rec_has_arg() { command grep -qxF "arg=$2" "$1"; }
rec_env() { sed -n "s/^env=$2=//p" "$1" | head -1; }
rec_has_env_prefix() { command grep -q "^env=$2" "$1"; }
# 記録された TF_DATA_DIR を、その呼び出しのディレクトリを基点に絶対パスへ解く
rec_datadir_abs() {
  local v; v="$(rec_env "$1" TF_DATA_DIR)"
  [ -z "$v" ] && return 1
  case "$v" in /*) echo "$v" ;; *) echo "$(rec_dir "$1")/$v" ;; esac
}

# 構成ごとのサブコマンドの並び（空白区切り）
seq_for() {
  local cfg="$1" r out=""
  while IFS= read -r r; do
    [ -z "$r" ] && continue
    [ "$(rec_cfg "$r")" = "$cfg" ] && out="$out $(rec_sub "$r")"
  done < <(recs)
  echo "${out# }"
}

expected_seq() { case "$1" in lint-tf) echo "fmt init validate" ;; test-tf) echo "init test" ;; esac; }

output_contains() { command grep -qF -- "$1" "$OUT/stdout" "$OUT/stderr"; }

# どちらの構成にも一致しない呼び出しがあれば落とす（13-7 ②）
check_no_other() {
  local label="$1" r bad=""
  while IFS= read -r r; do
    [ -z "$r" ] && continue
    [ "$(rec_cfg "$r")" = other ] && bad="$bad $(rec_dir "$r")"
  done < <(recs)
  if [ -z "$bad" ]; then ok "$label: すべての呼び出しが TF_DIR か TF_BOOTSTRAP_DIR の構成のもの"
  else ng "$label: どちらの構成にも一致しない呼び出しがある" "dirs:$bad"; fi
}

# (H) の前提: 構成ごとに期待どおりの並びで呼ばれていること。成り立てば 0
check_h_precondition() {
  local label="$1" target="$2" exp tf bs
  exp="$(expected_seq "$target")"
  tf="$(seq_for tf)"; bs="$(seq_for bs)"
  if [ "$tf" = "$exp" ] && [ "$bs" = "$exp" ]; then
    ok "$label: (H) 構成ごとに $exp の順で呼ばれた"
    return 0
  fi
  ng "$label: (H) 構成ごとの呼び出しが期待と違う" "expected: $exp" "TF_DIR: [$tf]" "TF_BOOTSTRAP_DIR: [$bs]"
  return 1
}

# (C) TF_DATA_DIR がすべての呼び出しにあり、構成の外を指し、構成間で異なる
check_c_values() {
  local label="$1" r dd cfgdir missing="" inside="" tfvals="" bsvals=""
  while IFS= read -r r; do
    [ -z "$r" ] && continue
    if ! dd="$(rec_datadir_abs "$r")"; then missing="$missing $(basename "$r")"; continue; fi
    cfgdir="$(rec_dir "$r")"
    dd="$(realpath -m "$dd")"
    case "$dd/" in "$cfgdir"/*) inside="$inside $dd" ;; esac
    case "$(rec_cfg "$r")" in
      tf) tfvals="$tfvals"$'\n'"$dd" ;;
      bs) bsvals="$bsvals"$'\n'"$dd" ;;
    esac
  done < <(recs)
  if [ -z "$missing" ]; then ok "$label: (C) すべての呼び出しに TF_DATA_DIR がある"
  else ng "$label: (C) TF_DATA_DIR が無い呼び出しがある" "records:$missing"; fi
  if [ -z "$inside" ]; then ok "$label: (C) TF_DATA_DIR が構成のディレクトリの外を指す"
  else ng "$label: (C) TF_DATA_DIR が構成のディレクトリの中を指す" "values:$inside"; fi
  local common
  common="$(comm -12 <(printf '%s\n' "$tfvals" | sed '/^$/d' | sort -u) <(printf '%s\n' "$bsvals" | sed '/^$/d' | sort -u))"
  if [ -z "$common" ]; then ok "$label: (C) TF_DIR と TF_BOOTSTRAP_DIR とで TF_DATA_DIR が異なる"
  else ng "$label: (C) 両構成で同じ TF_DATA_DIR を使っている" "common: $common"; fi
}

# 記録されたすべての TF_DATA_DIR が終了後に存在しない
check_datadirs_removed() {
  local label="$1" r dd left="" count=0
  while IFS= read -r r; do
    [ -z "$r" ] && continue
    dd="$(rec_datadir_abs "$r")" || continue
    count=$((count + 1))
    [ -e "$dd" ] && left="$left $dd"
  done < <(recs)
  if [ -z "$left" ]; then ok "$label: 終了後に記録された TF_DATA_DIR（${count} 件）が残っていない"
  else ng "$label: 終了後に TF_DATA_DIR が残っている" "left:$left"; fi
}

check_all_recs() {
  # $1 label, $2 説明, $3 述語関数（記録ファイルを受け、成り立てば 0）
  local label="$1" desc="$2" pred="$3" r bad=""
  while IFS= read -r r; do
    [ -z "$r" ] && continue
    "$pred" "$r" || bad="$bad $(basename "$r")"
  done < <(recs)
  if [ -z "$bad" ]; then ok "$label: $desc"
  else ng "$label: $desc が成り立たない呼び出しがある" "records:$bad"; fi
}

pred_no_tf_var() { ! rec_has_env_prefix "$1" 'TF_VAR_'; }
pred_no_cli_args() { ! rec_has_env_prefix "$1" 'TF_CLI_ARGS=' && ! rec_has_env_prefix "$1" 'TF_CLI_ARGS_'; }
pred_control_kept() { [ "$(rec_env "$1" "$CONTROL_NAME")" = "$CONTROL_VALUE" ]; }

# =============================================================================
# (H) 呼び出しが実際に起きること・(C) 成功時の値と削除
#   番兵の環境変数も自動で読み込まれる変数ファイルも無い状態
# =============================================================================
for target in lint-tf test-tf; do
  setup_cfgs with-tf
  run_target "$target"
  label="$target 素の実行"
  if [ "$RC" -eq 0 ]; then ok "$label: 0 で終わる"
  else ng "$label: 0 で終わらない" "exit: $RC" "stderr: $(tail -5 "$OUT/stderr" | tr '\n' ' ')"; fi
  check_no_other "$label"
  if check_h_precondition "$label" "$target"; then
    check_c_values "$label"
    [ "$RC" -eq 0 ] && check_datadirs_removed "$label (C)"
    if [ "$target" = lint-tf ]; then
      # (A) fmt に -diff が無く、-check と -recursive が有る
      for cfg in tf bs; do
        while IFS= read -r r; do
          [ -z "$r" ] && continue
          [ "$(rec_cfg "$r")" = "$cfg" ] && [ "$(rec_sub "$r")" = fmt ] || continue
          if rec_has_arg "$r" -diff; then ng "$label: (A) $cfg の fmt に -diff がある"
          else ok "$label: (A) $cfg の fmt に -diff が無い"; fi
          if rec_has_arg "$r" -check && rec_has_arg "$r" -recursive; then ok "$label: (A) $cfg の fmt に -check と -recursive がある"
          else ng "$label: (A) $cfg の fmt に -check か -recursive が無い" "args: $(sed -n 's/^arg=//p' "$r" | tr '\n' ' ')"; fi
        done < <(recs)
      done
    fi
  else
    ng "$label: (A)(C) は (H) の前提が成り立たないため評価しない"
  fi
done

# =============================================================================
# (B)(F)(G) 環境変数 — 番兵と対照を与えて呼ぶ
# =============================================================================
for target in lint-tf test-tf; do
  setup_cfgs with-tf
  run_target "$target" \
    "TF_VAR_secret_value=$S_VAR" \
    "TF_CLI_ARGS=$S_CLI" \
    "TF_CLI_ARGS_fmt=$S_CLI_FMT" \
    "TF_CLI_ARGS_init=$S_CLI_INIT" \
    "TF_CLI_ARGS_validate=$S_CLI_VALIDATE" \
    "TF_CLI_ARGS_test=$S_CLI_TEST" \
    "TF_CLI_ARGS_plan=$S_CLI_PLAN" \
    "$CONTROL_NAME=$CONTROL_VALUE"
  label="$target 番兵の環境変数"
  if [ "$RC" -eq 0 ]; then ok "$label: 0 で終わる"
  else ng "$label: 0 で終わらない" "exit: $RC"; fi
  check_no_other "$label"
  if check_h_precondition "$label" "$target"; then
    check_all_recs "$label" "(B) TF_VAR_ で始まる変数が無い" pred_no_tf_var
    check_all_recs "$label" "(F) TF_CLI_ARGS・TF_CLI_ARGS_* が無い" pred_no_cli_args
    check_all_recs "$label" "(G) $CONTROL_NAME が残っている" pred_control_kept
    check_c_values "$label"
    check_datadirs_removed "$label (C)"
  else
    ng "$label: (B)(C)(F)(G) は (H) の前提が成り立たないため評価しない"
  fi
  for s in "$S_VAR" "$S_CLI" "$S_CLI_FMT" "$S_CLI_INIT" "$S_CLI_VALIDATE" "$S_CLI_TEST" "$S_CLI_PLAN"; do
    if output_contains "$s"; then ng "$label: (B)(F) 番兵 $s が出力に出た"
    else ok "$label: (B)(F) 番兵 $s が出力に出ない"; fi
  done
done

# =============================================================================
# (D) 自動で読み込まれる変数ファイルでの停止 — 4つの形 × 両構成 × 両ターゲット
# =============================================================================
for target in lint-tf test-tf; do
  for cfg in tf bs; do
    for form in "${AUTOLOAD_FORMS[@]}"; do
      setup_cfgs with-tf
      if [ "$cfg" = tf ]; then cdir="$CFG_TF"; else cdir="$CFG_BS"; fi
      printf 'secret = "%s"\n' "$S_FILE" > "$cdir/$form"
      run_target "$target"
      label="$target (D) $cfg/$form"
      if [ "$RC" -ne 0 ]; then ok "$label: 非0で終わる"
      else ng "$label: 0 で終わった"; fi
      calls="$(seq_for "$cfg")"
      if [ -z "$calls" ]; then ok "$label: その構成について terraform を呼ばない"
      else ng "$label: その構成について terraform を呼んだ" "calls: $calls"; fi
      if output_contains "$S_FILE"; then ng "$label: 番兵が出力に出た"
      else ok "$label: 番兵が出力に出ない"; fi
    done
  done
done

# =============================================================================
# (D-1) 名前がドットで始まるファイル — 2つの形 × 両構成 × 両ターゲット
# =============================================================================
DOT_FORMS=(.prod.auto.tfvars .prod.auto.tfvars.json)
for target in lint-tf test-tf; do
  for cfg in tf bs; do
    for form in "${DOT_FORMS[@]}"; do
      setup_cfgs with-tf
      if [ "$cfg" = tf ]; then cdir="$CFG_TF"; else cdir="$CFG_BS"; fi
      printf 'secret = "%s"\n' "$S_FILE" > "$cdir/$form"
      run_target "$target"
      label="$target (D-1) $cfg/$form"
      if [ "$RC" -ne 0 ]; then ok "$label: 非0で終わる"
      else ng "$label: 0 で終わった"; fi
      calls="$(seq_for "$cfg")"
      if [ -z "$calls" ]; then ok "$label: その構成について terraform を呼ばない"
      else ng "$label: その構成について terraform を呼んだ" "calls: $calls"; fi
      if output_contains "$S_FILE"; then ng "$label: 番兵が出力に出た"
      else ok "$label: 番兵が出力に出ない"; fi
    done
  done
done

# =============================================================================
# (D-2) 受け継いだ noglob — 両構成 × 両ターゲット
# =============================================================================
for target in lint-tf test-tf; do
  for cfg in tf bs; do
    setup_cfgs with-tf
    if [ "$cfg" = tf ]; then cdir="$CFG_TF"; else cdir="$CFG_BS"; fi
    printf 'secret = "%s"\n' "$S_FILE" > "$cdir/prod.auto.tfvars"
    run_target "$target" SHELLOPTS=noglob
    label="$target (D-2) $cfg/prod.auto.tfvars + SHELLOPTS=noglob"
    if [ "$RC" -ne 0 ]; then ok "$label: 非0で終わる"
    else ng "$label: 0 で終わった"; fi
    calls="$(seq_for "$cfg")"
    if [ -z "$calls" ]; then ok "$label: その構成について terraform を呼ばない"
    else ng "$label: その構成について terraform を呼んだ" "calls: $calls"; fi
    if output_contains "$S_FILE"; then ng "$label: 番兵が出力に出た"
    else ok "$label: 番兵が出力に出ない"; fi
  done
done

# =============================================================================
# (E) SKIP の分岐 — ディレクトリが無い形 / *.tf が無い形
# =============================================================================
for target in lint-tf test-tf; do
  for mode in absent empty; do
    setup_cfgs "$mode"
    run_target "$target"
    label="$target (E) $mode"
    if [ "$RC" -eq 0 ]; then ok "$label: 0 で終わる"
    else ng "$label: 0 で終わらない" "exit: $RC"; fi
    nskip="$(command grep -c 'SKIP' "$OUT/stdout" "$OUT/stderr" | awk -F: '{s+=$2} END {print s+0}')"
    if [ "$nskip" -ge 2 ]; then ok "$label: 両構成で SKIP を出す"
    else ng "$label: SKIP が両構成分出ない" "count: $nskip"; fi
    n="$(recs | sed '/^$/d' | wc -l)"
    if [ "$n" -eq 0 ]; then ok "$label: terraform を呼ばない"
    else ng "$label: terraform を呼んだ" "count: $n"; fi
  done
done

# =============================================================================
# (I) 失敗したときも一時のディレクトリを消す — 構成のそれぞれで失敗させる
# =============================================================================
for target in lint-tf test-tf; do
  for cfg in tf bs; do
    setup_cfgs with-tf
    if [ "$cfg" = tf ]; then fdir="$CFG_TF"; else fdir="$CFG_BS"; fi
    run_target "$target" "FAKE_TF_FAIL_DIR=$fdir"
    label="$target (I) $cfg で失敗"
    if [ "$RC" -ne 0 ]; then ok "$label: 非0で終わる"
    else ng "$label: 0 で終わった"; fi
    first=""
    while IFS= read -r r; do
      [ -z "$r" ] && continue
      if [ "$(rec_cfg "$r")" = "$cfg" ]; then first="$r"; break; fi
    done < <(recs)
    if [ -n "$first" ] && [ -n "$(rec_env "$first" TF_DATA_DIR)" ]; then
      ok "$label: 前提 — その構成の最初の呼び出しが記録され、TF_DATA_DIR を持つ"
      check_datadirs_removed "$label"
    else
      ng "$label: 前提が成り立たない（その構成の呼び出しが無いか、TF_DATA_DIR が無い）"
    fi
  done
done

echo ""
if [ "$fail" -eq 0 ]; then
  echo "  OK: $pass 件"
  exit 0
fi
echo "  NG: $fail 件失敗 / $((pass + fail)) 件中"
exit 1
