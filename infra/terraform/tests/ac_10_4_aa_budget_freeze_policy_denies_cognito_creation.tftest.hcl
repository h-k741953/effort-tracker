# AC-10（docs/specs/infra-terraform.md）10-4-aa の検査（2026-11-25 追加・#162）。
#
# 本ファイルが検査するのは、凍結ポリシー（aws_iam_policy.budget_freeze_new_resources。
# AC-5-3 の Deny の側）の本文が、AC-5-3 の 2026-11-25 追記の4つ
# （Cognito の作成）をすべて含む Deny の文を持つことである。
# 期待値の持ち主は AC-5-3（本ファイルは写しを持つが、変更は AC-5-3 が先）。
# 射程は Cognito の4つだけで、S3・CloudFront 等の作成が含まれるかは検査しない。
# 10-4-u（実行ロール側のポリシー。凍結側は対象外）とは別の話である。
# 凍結が適用済みのロールで実際に効くことは検査しない（12-3）。
#
# mock_provider を用い、実際の AWS API を呼ばない（AC-10-2）。

mock_provider "aws" {}

variables {
  aws_region                                 = "ap-northeast-1"
  github_oidc_repo_owner                     = "h-k741953"
  github_oidc_repo_name                      = "effort-tracker"
  ssm_parameter_name                         = "/effort-tracker/test/neon-connection-string"
  bff_ssr_lambda_artifact_path               = "testdata/bff-ssr.zip"
  domain_api_lambda_artifact_path            = "testdata/domain-api.zip"
  cloudfront_killswitch_lambda_artifact_path = "testdata/cloudfront-killswitch.zip"
  demo_data_reset_lambda_artifact_path       = "testdata/demo-data-reset.zip"
  bff_ssr_lambda_runtime                     = "nodejs20.x"
  google_client_id                           = "000000000000-dummy.apps.googleusercontent.com"
  google_client_secret                       = "dummy-google-client-secret"
  cognito_callback_urls                      = ["https://example.test/api/auth/callback"]
  cognito_domain_prefix                      = "effort-tracker-dummy"
  role_cookie_signing_key                    = "dummy-role-cookie-signing-key-0123456789"
  public_origin                              = "https://public.example.test"

  # aws_account_id のダミー値。12桁の 0 は作り物であり、実在のアカウント ID ではない
  # （AC-3-6・AC-3-9）。10-4-ag の検証（12桁の数字）を通る形にしてある。
  aws_account_id = "000000000000"
}

# --- AC-10-4-aa: 凍結ポリシーの Cognito の作成 -----------------------------
run "budget_freeze_policy_denies_all_four_cognito_creation_actions" {
  command = plan

  variables {
    cognito_creation_actions = ["cognito-idp:CreateUserPool", "cognito-idp:CreateUserPoolClient", "cognito-idp:CreateUserPoolDomain", "cognito-idp:CreateIdentityProvider"]
  }

  # Deny の文のうち少なくとも1つが4つをすべて含む。Deny の文が無ければ anytrue([]) = false で落ちる
  # （空集合で緑にならない）。1つでも欠ければ落ちる。
  assert {
    condition = anytrue([
      for stmt in [for s in jsondecode(aws_iam_policy.budget_freeze_new_resources.policy).Statement : s if s.Effect == "Deny"] :
      alltrue([for n in var.cognito_creation_actions : contains(try(tolist(stmt.Action), [stmt.Action]), n)])
    ])
    error_message = "凍結ポリシーの Deny の文のうち少なくとも1つが、cognito-idp:CreateUserPool・CreateUserPoolClient・CreateUserPoolDomain・CreateIdentityProvider の4つをすべて含まなければならない（AC-5-3・10-4-aa）"
  }
}
