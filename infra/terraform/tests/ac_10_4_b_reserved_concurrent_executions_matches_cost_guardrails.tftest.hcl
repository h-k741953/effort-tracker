# AC-10（docs/specs/infra-terraform.md）の検査。
#
# 本ファイルが検査するのは、3つの Lambda（BFF/SSR・ドメイン API・CloudFront 遮断）の
# reserved_concurrent_executions だけである。期待値の 5 / 5 / 1 は
# docs/rules/cost-guardrails.md を読んで書いている（AC-10-4）。値を infra 側へ
# 二重に定義しない（AC-5-6）。
#
# mock_provider を用い、実際の AWS API を呼ばない（AC-10-2）。
# 構成（*.tf のリソース定義）は実装済みであり、各 run はその構成に対して実際に
# 評価される（AC-10-3 の Red は解消済み）。
#
# リソース名はこのテストが暫定的に固定するインターフェースである。実装側は
# 同じ名前で作ってよいし、都合が悪ければテストごと見直す。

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

# --- AC-10-4-b: 3本の Lambda の reserved_concurrent_executions --------------
run "reserved_concurrent_executions_matches_cost_guardrails" {
  command = plan

  assert {
    condition     = aws_lambda_function.bff_ssr.reserved_concurrent_executions == 5
    error_message = "BFF/SSR Lambda の reserved_concurrent_executions は 5（cost-guardrails.md）"
  }

  assert {
    condition     = aws_lambda_function.domain_api.reserved_concurrent_executions == 5
    error_message = "ドメイン API Lambda の reserved_concurrent_executions は 5（cost-guardrails.md）"
  }

  assert {
    condition     = aws_lambda_function.cloudfront_killswitch.reserved_concurrent_executions == 1
    error_message = "CloudFront 遮断 Lambda の reserved_concurrent_executions は 1（cost-guardrails.md）"
  }

  # 2026-10-27 改訂（#56・ADR 0022）: リセット用 Lambda（4本目）。値は
  # docs/rules/cost-guardrails.md を読んで書いている。ほかの3本とは個別に assert する
  # （demo-data-reset.md AC-12-4・12-10 ①）。== 1 は「未設定（null）でない」も兼ねる。
  assert {
    condition     = aws_lambda_function.demo_data_reset.reserved_concurrent_executions == 1
    error_message = "リセット用 Lambda の reserved_concurrent_executions は 1（cost-guardrails.md。未設定を残さない＝AC-5-1・demo-data-reset.md AC-12-4）"
  }
}
