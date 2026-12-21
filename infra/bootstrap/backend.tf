# bootstrap の state の置き場所（AC-2-4・D-31 ②、ADR 0028）。
#
# local state のままとし、backend "local" を部分設定で置く。state の置き場所
# （path）はここに書かず、`terraform init -backend-config=path=<パス>` で作業
# ツリーの外から与える（置き場所は docs/specs/production-deploy.md D-11）。
#
# この部分設定を置いていることは機械検査されない（12-56。2026-12-21 人間が決定）。
# backend ブロックは plan に現れず terraform test の assert では見えないため。
# 担保はレビューと規律（D-24 と同じ理由）。
terraform {
  backend "local" {}
}
