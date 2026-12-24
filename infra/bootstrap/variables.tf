variable "aws_region" {
  description = "既定リージョン（AC-3-1・D-3）"
  type        = string
  default     = "ap-northeast-1"
}

variable "aws_account_id" {
  description = "plan / apply を許す AWS アカウント ID（12桁の数字）。既定値を持たない（AC-3-5・3-7・D-29）。実値はコミットされるファイルに置かない（AC-3-6）"
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "aws_account_id は半角数字ちょうど12桁の文字列で指定してください（AC-3-8）。"
  }
}
