# permissions boundary ポリシー(AC-7-8 ⑧ (ii)・10-4-ae・ADR 0026)。
# デプロイロールを除く Lambda 系の5つのロール(BFF/SSR・ドメイン API・
# CloudFront 遮断・リセット用 Lambda の実行ロール・Scheduler 用ロール)に課す
# 実効権限の上限。iam: と budgets: で始まる Action を含めない。
#
# 許す Action は、5つのロールのインラインポリシーが許す Action の和(8個)に
# 限り、ワイルドカードなしで列挙する。Allow だけで書き、Deny・NotAction・
# NotResource を使わない。Resource は "*" とし、Action の列挙だけで限る
# (D-15 の 2026-11-30 追記①)。ロールのポリシーに Action を足す・外すときは、
# 同じ変更でこの列挙も改める。boundary を変える apply は人間が行う(⑩)。
resource "aws_iam_policy" "permissions_boundary" {
  name = "effort-tracker-permissions-boundary"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowBoundedActions"
        Effect = "Allow"
        Action = [
          "lambda:InvokeFunctionUrl",
          "lambda:InvokeFunction",
          "cloudfront:GetDistributionConfig",
          "cloudfront:UpdateDistribution",
          "ssm:GetParameter",
          "kms:Decrypt",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
        ]
        Resource = "*"
      }
    ]
  })
}
