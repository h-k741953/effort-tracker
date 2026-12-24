# AC-10（docs/specs/infra-terraform.md）の検査（10-4-af。AC-4-11・D-28。#190）。
#
# 本ファイルが検査するのは、4本の Lambda（BFF・SSR・ドメイン API・CloudFront 遮断・
# リセット用）の `source_code_hash` が、それぞれ当該 Lambda に与えた成果物の
# 内容から定まることだけである。`terraform apply` で関数のコードが実際に更新される
# ことは検査しない（12-46）。
#
# mock_provider を用い、実際の AWS API を呼ばない（AC-10-2）。
#
# --- ダミーの zip（AC-4-11 ⑧）---
# 置き場所: infra/terraform/testdata/（コミット済み。AC-9-4 の生成物ではなく、
#   `.gitignore` の `/lambda-artifacts/` には巻き込まれない）。
# 相対パスの起点: `make test-tf` は `terraform -chdir=infra/terraform test` で実行され、
#   .tftest.hcl の `variables` に書いた相対パスは **構成のディレクトリ（infra/terraform）
#   を起点**に解決される（tests/ ではない）。実測: tests/testdata/ と testdata/ に
#   内容の違うファイルを置き、`testdata/f.txt` を filebase64sha256 へ与えたところ
#   後者の SHA-256 と一致した（Terraform v1.15.8）。
# 作り方（バイト列は決定的。zip 内のエントリ名・更新時刻 2026-01-01 00:00:00・
#   属性・無圧縮を固定する）:
#   実行ディレクトリ infra/terraform/testdata/ で次を実行する（各 zip に dummy.txt を
#   1本だけ入れる。中身は "dummy artifact for terraform test: <zip のベース名>\n"）。
#   4本（と 10-4-q 用の別名 a-/b-/c-/d- 4本）は互いに中身が異なる。
#   python3 -I -c 'import zipfile,sys
#   for n in sys.argv[1:]:
#       with zipfile.ZipFile(n+".zip","w",zipfile.ZIP_STORED) as z:
#           i=zipfile.ZipInfo("dummy.txt",(2026,1,1,0,0,0)); i.external_attr=0o644<<16
#           z.writestr(i,("dummy artifact for terraform test: %s\n"%n).encode())' \
#     bff-ssr domain-api cloudfront-killswitch demo-data-reset \
#     a-bff-ssr b-domain-api c-cloudfront-killswitch d-demo-data-reset
#   別の作業ディレクトリで再生成した8個が、コミット済みの zip とバイト一致することを
#   cmp で確かめてある。
#
# --- 期待値（Terraform の外で求めたリテラル）---
# 次のコマンドで求めた SHA-256 のダイジェストの base64。
#   openssl dgst -sha256 -binary infra/terraform/testdata/<zip> | base64
#   bff-ssr.zip              Bda0hH71OTE5NN5ke3m9GQdBLgzoPd2AxrVe+bTnnRg=
#   domain-api.zip           dik4lW0ije2pQwA3wgZ64819OSykqdHkiIbPsOrPA+s=
#   cloudfront-killswitch.zip knwhBnWZIuDwjl5ggqD8gzIvPHqkbMpD2idi5xW7ac8=
#   demo-data-reset.zip      uPMN6j1Y/LaxECMgVubx8YYZbFMfdX7KbWcAUoI4szE=
# `filebase64sha256` と `var.*` は期待値に使わない（構成の式の写しになるため）。
# 比較は `"リテラル" == aws_lambda_function.*.source_code_hash` の向きで書く。左右を
#   入れ替えると、gitleaks の generic-api-key が `domain_api` の `api` をキーワードと
#   みなし、期待値のリテラルを誤検知する。
# assert は4本それぞれ別に書く（for 式で束ねない）。
#
# 陽性対照（属性を外した結果）: 構成から source_code_hash を外すと、mock_provider の
#   plan では未設定の source_code_hash は unknown になり、assert が
#   `Unknown condition value` のエラーで落ちる。
#
# 割り当てを入れ替えた run（source_code_hash_follows_artifact_assignment_when_rotated）は、構成がダミーの zip の
# ハッシュ値をリテラルで書いた形を落とす。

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

# --- 通常の割り当て: 各 Lambda に自分の zip を与える ---
run "source_code_hash_matches_each_artifact_content" {
  command = plan

  assert {
    condition     = "Bda0hH71OTE5NN5ke3m9GQdBLgzoPd2AxrVe+bTnnRg=" == aws_lambda_function.bff_ssr.source_code_hash
    error_message = "BFF・SSR Lambdaの source_code_hash は、与えた成果物（testdata/bff-ssr.zip）の内容の SHA-256 の base64 と一致しなければならない（AC-4-11・D-28。未設定・null・unknown・パスから定まる値・別の Lambda の成果物から求めた値では落ちる）"
  }

  assert {
    condition     = "dik4lW0ije2pQwA3wgZ64819OSykqdHkiIbPsOrPA+s=" == aws_lambda_function.domain_api.source_code_hash
    error_message = "ドメイン API Lambdaの source_code_hash は、与えた成果物（testdata/domain-api.zip）の内容の SHA-256 の base64 と一致しなければならない（AC-4-11・D-28。未設定・null・unknown・パスから定まる値・別の Lambda の成果物から求めた値では落ちる）"
  }

  assert {
    condition     = "knwhBnWZIuDwjl5ggqD8gzIvPHqkbMpD2idi5xW7ac8=" == aws_lambda_function.cloudfront_killswitch.source_code_hash
    error_message = "CloudFront 遮断 Lambdaの source_code_hash は、与えた成果物（testdata/cloudfront-killswitch.zip）の内容の SHA-256 の base64 と一致しなければならない（AC-4-11・D-28。未設定・null・unknown・パスから定まる値・別の Lambda の成果物から求めた値では落ちる）"
  }

  assert {
    condition     = "uPMN6j1Y/LaxECMgVubx8YYZbFMfdX7KbWcAUoI4szE=" == aws_lambda_function.demo_data_reset.source_code_hash
    error_message = "リセット用 Lambdaの source_code_hash は、与えた成果物（testdata/demo-data-reset.zip）の内容の SHA-256 の base64 と一致しなければならない（AC-4-11・D-28。未設定・null・unknown・パスから定まる値・別の Lambda の成果物から求めた値では落ちる）"
  }
}

# --- 割り当てを入れ替えた割り当て: BFF<-domain-api, ドメイン API<-遮断, 遮断<-リセット, リセット<-BFF ---
run "source_code_hash_follows_artifact_assignment_when_rotated" {
  command = plan

  variables {
    bff_ssr_lambda_artifact_path               = "testdata/domain-api.zip"
    domain_api_lambda_artifact_path            = "testdata/cloudfront-killswitch.zip"
    cloudfront_killswitch_lambda_artifact_path = "testdata/demo-data-reset.zip"
    demo_data_reset_lambda_artifact_path       = "testdata/bff-ssr.zip"
  }

  assert {
    condition     = "dik4lW0ije2pQwA3wgZ64819OSykqdHkiIbPsOrPA+s=" == aws_lambda_function.bff_ssr.source_code_hash
    error_message = "BFF・SSR Lambdaの source_code_hash は、与えた成果物（testdata/domain-api.zip）の内容の SHA-256 の base64 と一致しなければならない（AC-4-11・D-28。未設定・null・unknown・パスから定まる値・別の Lambda の成果物から求めた値では落ちる）"
  }

  assert {
    condition     = "knwhBnWZIuDwjl5ggqD8gzIvPHqkbMpD2idi5xW7ac8=" == aws_lambda_function.domain_api.source_code_hash
    error_message = "ドメイン API Lambdaの source_code_hash は、与えた成果物（testdata/cloudfront-killswitch.zip）の内容の SHA-256 の base64 と一致しなければならない（AC-4-11・D-28。未設定・null・unknown・パスから定まる値・別の Lambda の成果物から求めた値では落ちる）"
  }

  assert {
    condition     = "uPMN6j1Y/LaxECMgVubx8YYZbFMfdX7KbWcAUoI4szE=" == aws_lambda_function.cloudfront_killswitch.source_code_hash
    error_message = "CloudFront 遮断 Lambdaの source_code_hash は、与えた成果物（testdata/demo-data-reset.zip）の内容の SHA-256 の base64 と一致しなければならない（AC-4-11・D-28。未設定・null・unknown・パスから定まる値・別の Lambda の成果物から求めた値では落ちる）"
  }

  assert {
    condition     = "Bda0hH71OTE5NN5ke3m9GQdBLgzoPd2AxrVe+bTnnRg=" == aws_lambda_function.demo_data_reset.source_code_hash
    error_message = "リセット用 Lambdaの source_code_hash は、与えた成果物（testdata/bff-ssr.zip）の内容の SHA-256 の base64 と一致しなければならない（AC-4-11・D-28。未設定・null・unknown・パスから定まる値・別の Lambda の成果物から求めた値では落ちる）"
  }
}
