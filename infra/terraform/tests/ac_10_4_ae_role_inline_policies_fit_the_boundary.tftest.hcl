# AC-10-4-ae（docs/specs/infra-terraform.md）の (5)(6)。2026-11-27 追加（#161・ADR 0026）。
#
# (5) AC-7-8 ⑧ (i) の5つのロールに付くインラインポリシー（9本）のそれぞれを名指しして、
#     Allow の文の Action がいずれも boundary の8個のいずれかに一致する（ポリシーごとに別の assert）。
# (6) 9本の Allow の Action の和が8個の集合と一致する（8個のうちどのロールのポリシーにも
#     使われない Action が boundary に残った形を落とす）。
# 8個の持ち主は AC-7-8 ⑧ (ii)（本ファイルは写しを持つが、変更は AC-7-8 が先）。
#
# boundary ポリシーの属性を参照しないため、構成に boundary ポリシーがまだ無くても評価できる
# （(1)〜(4) は ac_10_4_ae_permissions_boundary_policy_body.tftest.hcl）。そのため本ファイルは
# 既存のロールのポリシーが8個に収まっている現況では Green で始まる。判別力（8個から外れた
# Action・使われない Action を落とすこと）は、ポリシーを改めた変異で確かめる。
#
# 各ポリシー本文が参照する ARN（plan 時点で unknown）は override_resource でダミー値に確定させる。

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

override_resource {
  target = aws_lambda_function.domain_api
  values = {
    arn = "arn:aws:lambda:ap-northeast-1:123456789012:function:effort-tracker-domain-api-test"
  }
  override_during = plan
}

override_resource {
  target = aws_lambda_function.demo_data_reset
  values = {
    arn = "arn:aws:lambda:ap-northeast-1:123456789012:function:effort-tracker-demo-data-reset-test"
  }
  override_during = plan
}

override_resource {
  target = aws_cloudfront_distribution.main
  values = {
    arn = "arn:aws:cloudfront::123456789012:distribution/EDUMMY"
  }
  override_during = plan
}

override_resource {
  target = aws_cloudwatch_log_group.bff_ssr
  values = {
    arn = "arn:aws:logs:ap-northeast-1:123456789012:log-group:/aws/lambda/effort-tracker-bff-ssr-test"
  }
  override_during = plan
}

override_resource {
  target = aws_cloudwatch_log_group.domain_api
  values = {
    arn = "arn:aws:logs:ap-northeast-1:123456789012:log-group:/aws/lambda/effort-tracker-domain-api-test"
  }
  override_during = plan
}

override_resource {
  target = aws_cloudwatch_log_group.cloudfront_killswitch
  values = {
    arn = "arn:aws:logs:ap-northeast-1:123456789012:log-group:/aws/lambda/effort-tracker-cloudfront-killswitch-test"
  }
  override_during = plan
}

override_resource {
  target = aws_cloudwatch_log_group.demo_data_reset
  values = {
    arn = "arn:aws:logs:ap-northeast-1:123456789012:log-group:/aws/lambda/effort-tracker-demo-data-reset-test"
  }
  override_during = plan
}

# (5): 5つのロールのインラインポリシーのそれぞれが、8個に収まる（ポリシーごとに別の assert）
run "role_inline_policies_stay_within_the_eight_actions" {
  command = plan

  variables {
    boundary_actions = ["lambda:InvokeFunctionUrl", "lambda:InvokeFunction", "cloudfront:GetDistributionConfig", "cloudfront:UpdateDistribution", "ssm:GetParameter", "kms:Decrypt", "logs:CreateLogStream", "logs:PutLogEvents"]
  }

  assert {
    condition     = alltrue([for s in jsondecode(aws_iam_role_policy.bff_ssr_invoke_domain_api.policy).Statement : s.Effect != "Allow" || alltrue([for a in try(tolist(s.Action), [s.Action]) : contains(var.boundary_actions, a)])])
    error_message = "aws_iam_role_policy.bff_ssr_invoke_domain_api の Allow の文の Action は、いずれも boundary の8個のいずれかに一致しなければならない（10-4-ae (5)）"
  }

  assert {
    condition     = alltrue([for s in jsondecode(aws_iam_role_policy.bff_ssr_logs.policy).Statement : s.Effect != "Allow" || alltrue([for a in try(tolist(s.Action), [s.Action]) : contains(var.boundary_actions, a)])])
    error_message = "aws_iam_role_policy.bff_ssr_logs の Allow の文の Action は、いずれも boundary の8個のいずれかに一致しなければならない（10-4-ae (5)）"
  }

  assert {
    condition     = alltrue([for s in jsondecode(aws_iam_role_policy.domain_api_ssm.policy).Statement : s.Effect != "Allow" || alltrue([for a in try(tolist(s.Action), [s.Action]) : contains(var.boundary_actions, a)])])
    error_message = "aws_iam_role_policy.domain_api_ssm の Allow の文の Action は、いずれも boundary の8個のいずれかに一致しなければならない（10-4-ae (5)）"
  }

  assert {
    condition     = alltrue([for s in jsondecode(aws_iam_role_policy.domain_api_logs.policy).Statement : s.Effect != "Allow" || alltrue([for a in try(tolist(s.Action), [s.Action]) : contains(var.boundary_actions, a)])])
    error_message = "aws_iam_role_policy.domain_api_logs の Allow の文の Action は、いずれも boundary の8個のいずれかに一致しなければならない（10-4-ae (5)）"
  }

  assert {
    condition     = alltrue([for s in jsondecode(aws_iam_role_policy.cloudfront_killswitch_cloudfront.policy).Statement : s.Effect != "Allow" || alltrue([for a in try(tolist(s.Action), [s.Action]) : contains(var.boundary_actions, a)])])
    error_message = "aws_iam_role_policy.cloudfront_killswitch_cloudfront の Allow の文の Action は、いずれも boundary の8個のいずれかに一致しなければならない（10-4-ae (5)）"
  }

  assert {
    condition     = alltrue([for s in jsondecode(aws_iam_role_policy.cloudfront_killswitch_logs.policy).Statement : s.Effect != "Allow" || alltrue([for a in try(tolist(s.Action), [s.Action]) : contains(var.boundary_actions, a)])])
    error_message = "aws_iam_role_policy.cloudfront_killswitch_logs の Allow の文の Action は、いずれも boundary の8個のいずれかに一致しなければならない（10-4-ae (5)）"
  }

  assert {
    condition     = alltrue([for s in jsondecode(aws_iam_role_policy.demo_data_reset_logs.policy).Statement : s.Effect != "Allow" || alltrue([for a in try(tolist(s.Action), [s.Action]) : contains(var.boundary_actions, a)])])
    error_message = "aws_iam_role_policy.demo_data_reset_logs の Allow の文の Action は、いずれも boundary の8個のいずれかに一致しなければならない（10-4-ae (5)）"
  }

  assert {
    condition     = alltrue([for s in jsondecode(aws_iam_role_policy.demo_data_reset_ssm.policy).Statement : s.Effect != "Allow" || alltrue([for a in try(tolist(s.Action), [s.Action]) : contains(var.boundary_actions, a)])])
    error_message = "aws_iam_role_policy.demo_data_reset_ssm の Allow の文の Action は、いずれも boundary の8個のいずれかに一致しなければならない（10-4-ae (5)）"
  }

  assert {
    condition     = alltrue([for s in jsondecode(aws_iam_role_policy.demo_data_reset_scheduler_invoke.policy).Statement : s.Effect != "Allow" || alltrue([for a in try(tolist(s.Action), [s.Action]) : contains(var.boundary_actions, a)])])
    error_message = "aws_iam_role_policy.demo_data_reset_scheduler_invoke の Allow の文の Action は、いずれも boundary の8個のいずれかに一致しなければならない（10-4-ae (5)）"
  }
}

# (6): 上限が和を超えない（9本のインラインポリシーの Allow の Action の和が8個と一致）
run "role_inline_policies_union_equals_the_eight_actions" {
  command = plan

  variables {
    boundary_actions = ["lambda:InvokeFunctionUrl", "lambda:InvokeFunction", "cloudfront:GetDistributionConfig", "cloudfront:UpdateDistribution", "ssm:GetParameter", "kms:Decrypt", "logs:CreateLogStream", "logs:PutLogEvents"]
  }

  assert {
    condition = toset(flatten([
      for p in [
        aws_iam_role_policy.bff_ssr_invoke_domain_api.policy,
        aws_iam_role_policy.bff_ssr_logs.policy,
        aws_iam_role_policy.domain_api_ssm.policy,
        aws_iam_role_policy.domain_api_logs.policy,
        aws_iam_role_policy.cloudfront_killswitch_cloudfront.policy,
        aws_iam_role_policy.cloudfront_killswitch_logs.policy,
        aws_iam_role_policy.demo_data_reset_logs.policy,
        aws_iam_role_policy.demo_data_reset_ssm.policy,
        aws_iam_role_policy.demo_data_reset_scheduler_invoke.policy,
      ] :
      [for s in jsondecode(p).Statement : try(tolist(s.Action), [s.Action]) if s.Effect == "Allow"]
    ])) == toset(var.boundary_actions)
    error_message = "5つのロールのインラインポリシーの Allow の文の Action の和は、AC-7-8 ⑧ (ii) の8個の集合と一致しなければならない（8個のうちどのロールのポリシーにも使われない Action が boundary に残った形を落とす＝10-4-ae (6)）"
  }
}
