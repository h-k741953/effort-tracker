# AC-10（docs/specs/infra-terraform.md）の検査。10-4-ae（#161・ADR 0026）の (1)〜(4)。
#
# 本ファイルが検査するのは、boundary ポリシー（AC-7-8 ⑧ (ii)）の本文である。
# 期待値の8個は AC-7-8 ⑧ (ii) が持つ（本ファイルは写しを持つが、変更は AC-7-8 が先）。
# boundary の文の Resource は assert しない（"*" であることも求めない＝D-15 の
# 2026-11-30 追記①）。(5)(6) は ac_10_4_ae_role_inline_policies_fit_the_boundary.tftest.hcl。
#
# boundary ポリシーのリソース名は、このテストが暫定的に固定するインターフェース
# aws_iam_policy.permissions_boundary である（AC-7-8 ⑧ (ii) は名前の実体を構成側が持つとする。
# 実装側は同じ名前で作ってよいし、都合が悪ければテストごと見直す）。構成にまだ無い間、
# 本ファイルの run は参照エラーで評価不能になる。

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

# (1)〜(4): boundary ポリシーの本文
run "boundary_policy_body_is_allow_only_and_matches_the_eight_actions" {
  command = plan

  variables {
    boundary_actions = ["lambda:InvokeFunctionUrl", "lambda:InvokeFunction", "cloudfront:GetDistributionConfig", "cloudfront:UpdateDistribution", "ssm:GetParameter", "kms:Decrypt", "logs:CreateLogStream", "logs:PutLogEvents"]
  }

  # (1) 文がある
  assert {
    condition     = length([for s in jsondecode(aws_iam_policy.permissions_boundary.policy).Statement : s if s.Effect == "Allow"]) >= 1
    error_message = "boundary ポリシーの本文に Effect が Allow の文が1つ以上なければならない（10-4-ae (1)）"
  }

  # (2) Allow だけで書く
  assert {
    condition     = alltrue([for s in jsondecode(aws_iam_policy.permissions_boundary.policy).Statement : s.Effect == "Allow" && !contains(keys(s), "NotAction") && !contains(keys(s), "NotResource")])
    error_message = "boundary ポリシーのいずれの文も Effect が Allow であり、NotAction・NotResource を持ってはならない（10-4-ae (2)）"
  }

  # (3) Action の集合の一致（Allow の文の Action の和が8個と一致。欠けも余りも落とす）
  assert {
    condition     = toset(flatten([for s in jsondecode(aws_iam_policy.permissions_boundary.policy).Statement : try(tolist(s.Action), [s.Action]) if s.Effect == "Allow"])) == toset(var.boundary_actions)
    error_message = "boundary ポリシーの Allow の文の Action の和は、AC-7-8 ⑧ (ii) の8個の集合と一致しなければならない（欠けも余りも許さない＝10-4-ae (3)）"
  }

  # (4) iam:・budgets: の不在と裸の "*" の不在
  assert {
    condition     = alltrue([for s in jsondecode(aws_iam_policy.permissions_boundary.policy).Statement : alltrue([for a in try(tolist(s.Action), [s.Action]) : !startswith(a, "iam:") && !startswith(a, "budgets:") && a != "*"])])
    error_message = "boundary ポリシーのいずれの文の Action も、iam:・budgets: で始まるもの（iam:*・budgets:* を含む）と裸の \"*\" を持ってはならない（10-4-ae (4)）"
  }
}
