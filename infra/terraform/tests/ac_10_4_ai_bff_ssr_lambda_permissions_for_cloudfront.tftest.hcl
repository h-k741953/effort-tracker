# AC-10-4-ai（docs/specs/infra-terraform.md。#214・D-30 ⑤）の検査。
#
# 本ファイルが検査するのは、CloudFront から BFF・SSR Lambda への2つの
# aws_lambda_permission だけである（AC-4-12）。期待値の主体・Action 名・属性の値は
# AC-4-12 から写した。(3) の function_url_auth_type は assert しない（AC-4-12 が
# 求めず、禁じないため）。
#
# mock_provider を用い、実際の AWS API を呼ばない（AC-10-2）。
# AWS 上で2つが揃って呼び出しが通ることは検査しない（12-50）。
#
# リソース名はこのテストが暫定的に固定するインターフェースである。
#   - (i)  lambda:InvokeFunctionUrl: aws_lambda_permission.bff_ssr_cloudfront（既存）
#   - (ii) lambda:InvokeFunction   : aws_lambda_permission.bff_ssr_cloudfront_invoke_function（新規）
# 実装側は同じ名前で作ってよいし、都合が悪ければテストごと見直す。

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

# --- (1)(2): lambda:InvokeFunctionUrl の許可 -------------------------------
run "bff_ssr_cloudfront_invoke_function_url_permission" {
  command = plan

  # ディストリビューションの ARN は computed 値で plan 時点では unknown になる。
  # ダミー（架空の ID・ARN）で確定させる（10-4-s と同じやり方）。
  override_resource {
    target = aws_cloudfront_distribution.main
    values = {
      id  = "EDFDVBD6EXAMPLE"
      arn = "arn:aws:cloudfront::123456789012:distribution/EDFDVBD6EXAMPLE"
    }
    override_during = plan
  }

  assert {
    condition     = aws_lambda_permission.bff_ssr_cloudfront.function_name == aws_lambda_function.bff_ssr.function_name && aws_lambda_permission.bff_ssr_cloudfront.function_name != aws_lambda_function.domain_api.function_name
    error_message = "lambda:InvokeFunctionUrl の許可の対象の関数は BFF・SSR Lambda でなければならない（ドメイン API Lambda でない。AC-4-12・10-4-ai (1)）"
  }

  assert {
    condition     = aws_lambda_permission.bff_ssr_cloudfront.principal == "cloudfront.amazonaws.com"
    error_message = "lambda:InvokeFunctionUrl の許可の主体は cloudfront.amazonaws.com でなければならない（AC-4-12・10-4-ai (1)）"
  }

  assert {
    condition     = aws_lambda_permission.bff_ssr_cloudfront.source_arn == aws_cloudfront_distribution.main.arn
    error_message = "lambda:InvokeFunctionUrl の許可の source_arn はこの構成のディストリビューションの ARN と一致しなければならない（暫定値・無関係な値・別のリソースを指す値でない。AC-4-12・10-4-ai (1)）"
  }

  assert {
    condition     = aws_lambda_permission.bff_ssr_cloudfront.action == "lambda:InvokeFunctionUrl"
    error_message = "lambda:InvokeFunctionUrl の許可の action は lambda:InvokeFunctionUrl でなければならない（AC-4-12 (i)・10-4-ai (2)）"
  }

  assert {
    condition     = aws_lambda_permission.bff_ssr_cloudfront.function_url_auth_type == "AWS_IAM"
    error_message = "lambda:InvokeFunctionUrl の許可の function_url_auth_type は \"AWS_IAM\" でなければならない（AC-4-12 (i)・10-4-ai (2)）"
  }
}

# --- (1)(3): lambda:InvokeFunction の許可 ----------------------------------
run "bff_ssr_cloudfront_invoke_function_permission" {
  command = plan

  override_resource {
    target = aws_cloudfront_distribution.main
    values = {
      id  = "EDFDVBD6EXAMPLE"
      arn = "arn:aws:cloudfront::123456789012:distribution/EDFDVBD6EXAMPLE"
    }
    override_during = plan
  }

  assert {
    condition     = aws_lambda_permission.bff_ssr_cloudfront_invoke_function.function_name == aws_lambda_function.bff_ssr.function_name && aws_lambda_permission.bff_ssr_cloudfront_invoke_function.function_name != aws_lambda_function.domain_api.function_name
    error_message = "lambda:InvokeFunction の許可の対象の関数は BFF・SSR Lambda でなければならない（ドメイン API Lambda でない。AC-4-12・10-4-ai (1)）"
  }

  assert {
    condition     = aws_lambda_permission.bff_ssr_cloudfront_invoke_function.principal == "cloudfront.amazonaws.com"
    error_message = "lambda:InvokeFunction の許可の主体は cloudfront.amazonaws.com でなければならない（AC-4-12・10-4-ai (1)）"
  }

  assert {
    condition     = aws_lambda_permission.bff_ssr_cloudfront_invoke_function.source_arn == aws_cloudfront_distribution.main.arn
    error_message = "lambda:InvokeFunction の許可の source_arn はこの構成のディストリビューションの ARN と一致しなければならない（暫定値・無関係な値・別のリソースを指す値でない。AC-4-12・10-4-ai (1)）"
  }

  assert {
    condition     = aws_lambda_permission.bff_ssr_cloudfront_invoke_function.action == "lambda:InvokeFunction"
    error_message = "lambda:InvokeFunction の許可の action は lambda:InvokeFunction でなければならない（AC-4-12 (ii)・10-4-ai (3)）"
  }

  assert {
    condition     = aws_lambda_permission.bff_ssr_cloudfront_invoke_function.invoked_via_function_url == true
    error_message = "lambda:InvokeFunction の許可は invoked_via_function_url = true を持たなければならない（Function URL 経由の呼び出しに限る。AC-4-12 (ii)・10-4-ai (3)）"
  }
}
