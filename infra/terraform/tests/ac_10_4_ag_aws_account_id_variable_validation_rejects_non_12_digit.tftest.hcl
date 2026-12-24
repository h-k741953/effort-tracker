# AC-10-4-ag（docs/specs/infra-terraform.md。#210・D-29 ③④⑤⑦）の検査。
#
# 本ファイルが検査するのは、変数 aws_account_id に12桁の数字でない値を与えると、
# 変数の検証が拒否して plan が失敗することだけである（AC-3-8）。各 run は1つの
# 形だけを与える（1つの形の検証が骨抜きになったことを、ほかの形の run と区別して
# 落とすため。束ねない）。拒否の文言は検査しない（10-4-w と同型）。
#
# 本ファイルが検査しないもの: provider の allowed_account_ids そのもの、
# aws_account_id が既定値を持たないこと（いずれも 12-47）、照合で実際に止まること
# （12-48 ①）、照合を無効にしうる provider の設定を持たないこと（11-36・12-49）。
# 受け入れる側の対照は、12桁の数字のダミー値を与える既存の run（AC-3-9）が
# 緑であることが担う。
#
# 12桁の数字の値はすべてダミーであり、実在のアカウント ID ではない（AC-3-6）。
# 実値から作った値は1つも含まない。
#
# mock_provider を用い、実際の AWS API を呼ばない（AC-10-2）。

# 本ファイルは infra/terraform 側。infra/bootstrap 側にも同名の検査がある
# （両構成で変数を別々に持つため＝D-29 ③。互いを参照しない＝AC-2-4）。

mock_provider "aws" {}

# 他の変数は plan を成立させるための入力であり、期待値ではない。
# 受け入れられる値（ダミー）を既定にし、各 run が拒否される値で上書きする。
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

  # ダミー値であり、実在のアカウント ID ではない（AC-3-6）。
  aws_account_id = "000000000000"
}

# --- AC-10-4-ag (1): 11桁の数字 -----------------------------------------------
# 桁の下限を欠いた・緩めた検証を落とす。値はダミー（AC-3-6）。
run "eleven_digits_is_rejected" {
  command = plan

  variables {
    aws_account_id = "00000000000"
  }

  expect_failures = [
    var.aws_account_id,
  ]
}

# --- AC-10-4-ag (2): 13桁の数字 -----------------------------------------------
# 桁の上限を欠いた検証と、先頭・末尾の固定を欠いた検証を落とす（固定を欠くと、13桁の中の12桁の連なりに一致して通る）。値はダミー（AC-3-6）。
run "thirteen_digits_is_rejected" {
  command = plan

  variables {
    aws_account_id = "0000000000000"
  }

  expect_failures = [
    var.aws_account_id,
  ]
}

# --- AC-10-4-ag (3): 空文字 -----------------------------------------------
# 長さを見ない検証・数字の0回以上の繰り返しで書いた検証を落とす。値はダミー（AC-3-6）。
run "empty_string_is_rejected" {
  command = plan

  variables {
    aws_account_id = ""
  }

  expect_failures = [
    var.aws_account_id,
  ]
}

# --- AC-10-4-ag (4): 12文字で、数字以外の文字（英字）を1つ含む値 -----------------------------------------------
# 長さだけを見る検証を落とす。値はダミー（AC-3-6）。
run "twelve_chars_with_a_letter_is_rejected" {
  command = plan

  variables {
    aws_account_id = "00000000000a"
  }

  expect_failures = [
    var.aws_account_id,
  ]
}

# --- AC-10-4-ag (5): 12桁の数字の先頭と末尾に半角空白を1つずつ付けた値 -----------------------------------------------
# 空白を除いてから形を見る検証を落とす（provider へ渡るのは除く前の値である）。値はダミー（AC-3-6）。
run "digits_padded_with_spaces_is_rejected" {
  command = plan

  variables {
    aws_account_id = " 000000000000 "
  }

  expect_failures = [
    var.aws_account_id,
  ]
}

# --- AC-10-4-ag (6): 明示的な null -----------------------------------------------
# null のときに真を返す分岐を持つ検証（null を素通しする検証）を落とす（D-29 ⑦）。値はダミー（AC-3-6）。
run "explicit_null_is_rejected" {
  command = plan

  variables {
    aws_account_id = null
  }

  expect_failures = [
    var.aws_account_id,
  ]
}

# --- AC-10-4-ag (7): ARN の形の値 -----------------------------------------------
# ARN を受け入れる検証（arn: で始まる値を通す分岐、ARN からアカウント ID の部分を取り出してから形を見る検証）を落とす。
# 値はダミーであり、アカウント ID の部分は全桁 0 のダミー（AC-3-6）。
run "arn_form_is_rejected" {
  command = plan

  variables {
    aws_account_id = "arn:aws:iam::000000000000:root"
  }

  expect_failures = [
    var.aws_account_id,
  ]
}

# --- AC-10-4-ag (8): アカウントの別名の形の値 -----------------------------------------------
# 英字の別名を受け入れる検証（英小文字とハイフンからなる値を通す分岐）を落とす。
# 値はダミーであり、実在の別名ではない（AC-3-6）。
run "account_alias_form_is_rejected" {
  command = plan

  variables {
    aws_account_id = "dummy-account-alias"
  }

  expect_failures = [
    var.aws_account_id,
  ]
}
