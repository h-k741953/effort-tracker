# AC-10-4-ah（docs/specs/infra-terraform.md。#214・D-30 ④）の検査。
#
# 本ファイルが検査するのは、ドメイン API を呼ぶためのポリシー
# （aws_iam_role_policy.bff_ssr_invoke_domain_api。10-4-f が読むもの）の
# lambda:InvokeFunction の文と、Allow の文が許す Action の集合だけである（AC-7-1）。
# 期待値の Action 名・演算子（Bool）・キー・値（"true"）は AC-7-1 から写した。
# 10-4-ah の (1)〜(5) を、それぞれ別の assert にしてある。
#
# mock_provider を用い、実際の AWS API を呼ばない（AC-10-2）。
# AWS 上で条件キーが想定どおりに評価されることは検査しない（12-50）。
#
# 既存リソース名（aws_iam_role_policy.bff_ssr_invoke_domain_api）を読むため、
# 新しい名前は作らない。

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

run "bff_ssr_role_invoke_function_is_conditioned_on_function_url" {
  command = plan

  # ドメイン API の ARN は computed 値で plan 時点では unknown になる。ダミー
  # （架空のアカウントID）で確定させる（10-4-f と同じやり方）。
  override_resource {
    target = aws_lambda_function.domain_api
    values = {
      arn = "arn:aws:lambda:ap-northeast-1:123456789012:function:effort-tracker-domain-api-test"
    }
    override_during = plan
  }

  # (1) lambda:InvokeFunction を持つ文があり、Resource が当該関数、
  #     Condition の Bool に lambda:InvokedViaFunctionUrl = "true"。
  assert {
    condition = anytrue([
      for s in jsondecode(aws_iam_role_policy.bff_ssr_invoke_domain_api.policy).Statement :
      contains(try(tolist(s.Action), [s.Action]), "lambda:InvokeFunction")
      && length(try(tolist(s.Resource), [s.Resource])) == 1
      && try(tolist(s.Resource), [s.Resource])[0] == aws_lambda_function.domain_api.arn
      && try(s.Condition.Bool["lambda:InvokedViaFunctionUrl"], null) == "true"
    ])
    error_message = "ドメイン API を呼ぶためのポリシーに、lambda:InvokeFunction を許す文があり、Resource がドメイン API の当該関数 ARN のみで、Condition の Bool に lambda:InvokedViaFunctionUrl = \"true\" を持たなければならない（AC-7-1 (ii)・10-4-ah (1)）"
  }

  # (2) lambda:InvokeFunction を持つ文のうち、(1) の条件を持たないものが無い。
  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_role_policy.bff_ssr_invoke_domain_api.policy).Statement :
      try(s.Condition.Bool["lambda:InvokedViaFunctionUrl"], null) == "true"
      if contains(try(tolist(s.Action), [s.Action]), "lambda:InvokeFunction")
    ])
    error_message = "lambda:InvokeFunction を持つ文は、いずれも Condition の Bool に lambda:InvokedViaFunctionUrl = \"true\" を持たなければならない。条件を持たない文を許さない（AC-7-1・10-4-ah (2)）"
  }

  # (3) Effect = Allow の文の Action の和が、2つと集合として一致する。
  assert {
    condition = toset(flatten([
      for s in jsondecode(aws_iam_role_policy.bff_ssr_invoke_domain_api.policy).Statement :
      try(tolist(s.Action), [s.Action])
      if s.Effect == "Allow"
    ])) == toset(["lambda:InvokeFunctionUrl", "lambda:InvokeFunction"])
    error_message = "ドメイン API を呼ぶためのポリシーの Effect = Allow の文が許す Action の和は、lambda:InvokeFunctionUrl と lambda:InvokeFunction の2つと集合として一致しなければならない（AC-7-1・10-4-ah (3)）"
  }

  # (4) 最初の文（Statement[0]）の Action が lambda:InvokeFunctionUrl の1つだけで、
  #     Condition を持たない（AC-7-1 (i)・(ii) の文の置き方）。
  assert {
    condition = (
      [for a in try(tolist(jsondecode(aws_iam_role_policy.bff_ssr_invoke_domain_api.policy).Statement[0].Action), [jsondecode(aws_iam_role_policy.bff_ssr_invoke_domain_api.policy).Statement[0].Action]) : a] == ["lambda:InvokeFunctionUrl"]
      && try(jsondecode(aws_iam_role_policy.bff_ssr_invoke_domain_api.policy).Statement[0].Condition, null) == null
    )
    error_message = "ドメイン API を呼ぶためのポリシーの最初の文（Statement[0]）は、Action が lambda:InvokeFunctionUrl の1つだけで、Condition を持ってはならない。lambda:InvokeFunction は別の文に置く（AC-7-1 (i)(ii)・10-4-ah (4)）"
  }

  # (5) Effect = Allow の文の Resource が、どれもドメイン API の当該関数1つだけ。
  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_role_policy.bff_ssr_invoke_domain_api.policy).Statement :
      [for r in try(tolist(s.Resource), [s.Resource]) : r] == [aws_lambda_function.domain_api.arn]
      if s.Effect == "Allow"
    ])
    error_message = "ドメイン API を呼ぶためのポリシーの Effect = Allow の文は、いずれも Resource がドメイン API の当該関数 ARN の1つだけでなければならない。\"*\" を許さない（AC-7-1・10-4-ah (5)）"
  }
}
