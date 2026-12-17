# AC-10-4-o の 2026-11-27 追記・2026-11-30 追記（#161・ADR 0026）のうち、boundary ポリシーの
# 属性を参照しない部分: (13)・(16)・(17)。（(4) の改め＝PassedToService を2つにする assert は、
# 既存の ac_10_4_o_deploy_role_policy_has_no_wildcard_action の (4) の run を改めた。）
# 期待値の持ち主は AC-7-8 ⑨ (ii)(iii)・⑧ (iii)（本ファイルは写しを持つが、変更は AC-7-8 が先）。
#
# boundary を参照する (5)(iv) の改め・(14)・(15) は ac_10_4_o_boundary_reference.tftest.hcl。
# 構成にまだ無いリソースを参照するとそのファイルの全 run が評価不能になるため、
# 参照しない検査をここへ分け、Red の理由を run ごとに読めるようにしてある。
#
# plan 時点で unknown になる ARN は override_resource で、実在の命名と食い違う目印付きの
# 互いに異なるダミー値に確定させる（別のリソースを指す値との区別を失わない）。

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
  target = aws_iam_role.github_actions_deploy
  values = {
    arn = "arn:aws:iam::123456789012:role/effort-tracker-github-actions-deploy-override-marker"
  }
  override_during = plan
}

override_resource {
  target = aws_iam_policy.budget_freeze_new_resources
  values = {
    arn = "arn:aws:iam::123456789012:policy/effort-tracker-budget-freeze-new-resources-override-marker"
  }
  override_during = plan
}

override_resource {
  target = aws_iam_role.budget_action_execution
  values = {
    arn = "arn:aws:iam::123456789012:role/effort-tracker-budget-action-execution-override-marker"
  }
  override_during = plan
}

override_resource {
  target = aws_budgets_budget.actual
  values = {
    arn = "arn:aws:budgets::123456789012:budget/effort-tracker-actual-override-marker"
  }
  override_during = plan
}

override_resource {
  target = aws_budgets_budget.forecasted
  values = {
    arn = "arn:aws:budgets::123456789012:budget/effort-tracker-forecasted-override-marker"
  }
  override_during = plan
}

override_resource {
  target = aws_budgets_budget_action.freeze_on_forecast
  values = {
    arn = "arn:aws:budgets::123456789012:budget/effort-tracker-forecasted-override-marker/action/00000000-0000-0000-0000-000000000000"
  }
  override_during = plan
}

# 実装はデプロイロールのポリシー（(14) の条件）から boundary ポリシーの ARN を参照する。plan 下で
# 本文が unknown にならないよう、構成にまだ無い間は「無効な override 対象」の警告が出るが、
# boundary を参照しないこのファイルの Red の理由には影響しない。
override_resource {
  target = aws_iam_policy.permissions_boundary
  values = {
    arn = "arn:aws:iam::123456789012:policy/effort-tracker-permissions-boundary-override-marker"
  }
  override_during = plan
}

# --- (13) Budgets の Deny 文（AC-7-8 ⑨ (ii)） ---
run "budgets_deny_statement_has_the_five_actions_and_three_resources" {
  command = plan

  variables {
    budgets_deny_actions = ["budgets:ModifyBudget", "budgets:CreateBudgetAction", "budgets:UpdateBudgetAction", "budgets:DeleteBudgetAction", "budgets:ExecuteBudgetAction"]
  }

  # (13)(i)
  assert {
    condition     = length([for s in jsondecode(aws_iam_role_policy.github_actions_deploy.policy).Statement : s if s.Effect == "Deny" && alltrue([for n in var.budgets_deny_actions : contains(try(tolist(s.Action), [s.Action]), n)])]) >= 1
    error_message = "Effect が Deny の文のうち少なくとも1つが、AC-7-8 ⑨ (ii) の5つの Action をすべて含まなければならない（10-4-o (13)(i)）"
  }

  # (13)(i)〜(vi) を同じ1つの文が満たすこと
  assert {
    condition = anytrue([
      for stmt in [for s in jsondecode(aws_iam_role_policy.github_actions_deploy.policy).Statement : s if s.Effect == "Deny"] :
      alltrue([for n in var.budgets_deny_actions : contains(try(tolist(stmt.Action), [stmt.Action]), n)])
      && !anytrue([for a in try(tolist(stmt.Action), [stmt.Action]) : startswith(a, "budgets:View") || startswith(a, "budgets:Describe")])
      && !anytrue([for a in try(tolist(stmt.Action), [stmt.Action]) : strcontains(a, "*")])
      && !anytrue([for a in try(tolist(stmt.Action), [stmt.Action]) : startswith(a, "iam:")])
      && !contains(keys(stmt), "Condition")
      && !anytrue([for r in try(tolist(stmt.Resource), [stmt.Resource]) : strcontains(r, "*")])
      && length(try(tolist(stmt.Resource), [stmt.Resource])) == 3
      && toset(try(tolist(stmt.Resource), [stmt.Resource])) == toset([aws_budgets_budget.actual.arn, aws_budgets_budget.forecasted.arn, aws_budgets_budget_action.freeze_on_forecast.arn])
    ])
    error_message = "Deny の文のうち少なくとも1つが、(i) 5つの Budgets の Action を含み (ii) budgets:View・Describe で始まる Action を含まず (iii) * を含む Action を含まず (iv) iam: の Action を含まず (v) Condition を持たず (vi) Resource が * を含まず、実績の Budget・予測の Budget・Budget Action の ARN（構成側の属性）の3つだけでなければならない（10-4-o (13)）"
  }
}

# --- (16) boundary を外す・付け替える Action を Allow しない（AC-7-8 ⑧ (iii)） ---
run "no_allow_statement_can_remove_or_replace_the_permissions_boundary" {
  command = plan

  assert {
    condition     = alltrue([for s in jsondecode(aws_iam_role_policy.github_actions_deploy.policy).Statement : s.Effect != "Allow" || !contains(try(tolist(s.Action), [s.Action]), "iam:DeleteRolePermissionsBoundary")])
    error_message = "Effect が Allow の文は iam:DeleteRolePermissionsBoundary を含んではならない（10-4-o (16)・AC-7-8 ⑧ (iii)）"
  }

  assert {
    condition     = alltrue([for s in jsondecode(aws_iam_role_policy.github_actions_deploy.policy).Statement : s.Effect != "Allow" || !contains(try(tolist(s.Action), [s.Action]), "iam:PutRolePermissionsBoundary")])
    error_message = "Effect が Allow の文は iam:PutRolePermissionsBoundary を含んではならない（10-4-o (16)・AC-7-8 ⑧ (iii)・D-15 2026-11-27 追記④）"
  }
}

# --- (17) 実行ロールを渡すことの Deny 文（AC-7-8 ⑨ (iii)） ---
run "deny_passrole_of_the_budget_action_execution_role" {
  command = plan

  # (17)(i)(ii)(iii) を同じ1つの Deny 文が満たすこと。Deny の文が無い形・iam:PassRole を拒む文が無い形は、
  # anytrue が空を回って false になり落ちる。
  assert {
    condition = anytrue([
      for stmt in [for s in jsondecode(aws_iam_role_policy.github_actions_deploy.policy).Statement : s if s.Effect == "Deny"] :
      tolist(try(tolist(stmt.Action), [stmt.Action])) == tolist(["iam:PassRole"])
      && !contains(keys(stmt), "Condition")
      && length(try(tolist(stmt.Resource), [stmt.Resource])) == 1
      && try(tolist(stmt.Resource), [stmt.Resource])[0] == aws_iam_role.budget_action_execution.arn
    ])
    error_message = "Deny の文のうち少なくとも1つが、(i) Action が iam:PassRole の1つだけで (ii) Condition を持たず (iii) Resource が Budget Action の実行ロールの ARN（構成側の属性）ただ1つでなければならない（* や role/effort-tracker-* を含む形・2つ以上の形を落とす＝10-4-o (17)）"
  }
}
