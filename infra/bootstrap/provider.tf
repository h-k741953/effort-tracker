# 想定外のアカウントでの plan / apply を止める（AC-3-5・D-29）。
# 照合を無効にしうる設定は足さない（11-36）。alias 付き provider は置かない（AC-3-2）。
provider "aws" {
  region              = var.aws_region
  allowed_account_ids = [var.aws_account_id]
}
