# AC-10（docs/specs/infra-terraform.md）の検査。10-4-ad（#161・ADR 0026）。
#
# 本ファイルが検査するのは、AC-7-8 ⑧ (i) の5つのロール（BFF・SSR Lambda の実行ロール・
# ドメイン API Lambda の実行ロール・CloudFront 遮断 Lambda の実行ロール・リセット用
# Lambda の実行ロール・Scheduler 用ロール）が、それぞれ permissions_boundary を持ち、
# その値が構成側の boundary ポリシーの属性と一致することである。
# 5つそれぞれ別の run で確かめる（for 式で束ねない）。未設定（null）・空文字は落ちる。
# デプロイロールと Budget Action の実行ロールは対象外（AC-7-8 ⑧ (i)）。
#
# 構成側の名前（このテストが暫定的に固定するインターフェース）:
# - aws_iam_policy.permissions_boundary  … boundary ポリシー（AC-7-8 ⑧ (ii)）
# - aws_iam_role.{bff_ssr,domain_api,cloudfront_killswitch,demo_data_reset,demo_data_reset_scheduler} … 既存
#
# boundary の arn は plan 時点で unknown になるため、override_resource で目印付きの
# ダミー値に確定させる。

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
  target = aws_iam_policy.permissions_boundary
  values = {
    arn = "arn:aws:iam::123456789012:policy/effort-tracker-permissions-boundary-override-marker"
  }
  override_during = plan
}

run "bff_ssr_role_has_the_permissions_boundary" {
  command = plan

  assert {
    condition     = aws_iam_role.bff_ssr.permissions_boundary != null && aws_iam_role.bff_ssr.permissions_boundary != "" && aws_iam_role.bff_ssr.permissions_boundary == aws_iam_policy.permissions_boundary.arn
    error_message = "aws_iam_role.bff_ssr は permissions_boundary を持ち、その値が構成側の boundary ポリシーの ARN と一致しなければならない（未設定・空文字・別のポリシーを指す値を落とす＝10-4-ad・AC-7-8 ⑧ (i)）"
  }
}

run "domain_api_role_has_the_permissions_boundary" {
  command = plan

  assert {
    condition     = aws_iam_role.domain_api.permissions_boundary != null && aws_iam_role.domain_api.permissions_boundary != "" && aws_iam_role.domain_api.permissions_boundary == aws_iam_policy.permissions_boundary.arn
    error_message = "aws_iam_role.domain_api は permissions_boundary を持ち、その値が構成側の boundary ポリシーの ARN と一致しなければならない（未設定・空文字・別のポリシーを指す値を落とす＝10-4-ad・AC-7-8 ⑧ (i)）"
  }
}

run "cloudfront_killswitch_role_has_the_permissions_boundary" {
  command = plan

  assert {
    condition     = aws_iam_role.cloudfront_killswitch.permissions_boundary != null && aws_iam_role.cloudfront_killswitch.permissions_boundary != "" && aws_iam_role.cloudfront_killswitch.permissions_boundary == aws_iam_policy.permissions_boundary.arn
    error_message = "aws_iam_role.cloudfront_killswitch は permissions_boundary を持ち、その値が構成側の boundary ポリシーの ARN と一致しなければならない（未設定・空文字・別のポリシーを指す値を落とす＝10-4-ad・AC-7-8 ⑧ (i)）"
  }
}

run "demo_data_reset_role_has_the_permissions_boundary" {
  command = plan

  assert {
    condition     = aws_iam_role.demo_data_reset.permissions_boundary != null && aws_iam_role.demo_data_reset.permissions_boundary != "" && aws_iam_role.demo_data_reset.permissions_boundary == aws_iam_policy.permissions_boundary.arn
    error_message = "aws_iam_role.demo_data_reset は permissions_boundary を持ち、その値が構成側の boundary ポリシーの ARN と一致しなければならない（未設定・空文字・別のポリシーを指す値を落とす＝10-4-ad・AC-7-8 ⑧ (i)）"
  }
}

run "demo_data_reset_scheduler_role_has_the_permissions_boundary" {
  command = plan

  assert {
    condition     = aws_iam_role.demo_data_reset_scheduler.permissions_boundary != null && aws_iam_role.demo_data_reset_scheduler.permissions_boundary != "" && aws_iam_role.demo_data_reset_scheduler.permissions_boundary == aws_iam_policy.permissions_boundary.arn
    error_message = "aws_iam_role.demo_data_reset_scheduler は permissions_boundary を持ち、その値が構成側の boundary ポリシーの ARN と一致しなければならない（未設定・空文字・別のポリシーを指す値を落とす＝10-4-ad・AC-7-8 ⑧ (i)）"
  }
}
