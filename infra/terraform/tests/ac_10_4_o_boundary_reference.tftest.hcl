# AC-10-4-o の 2026-11-27 追記（#161・ADR 0026）のうち、boundary ポリシーの属性を
# 参照する部分: (5)(iv) の改め・(14)・(15)。
# 期待値の持ち主は AC-7-8 ⑧ (iii)・⑨ (i)（本ファイルは写しを持つが、変更は AC-7-8 が先）。
#
# boundary ポリシーのリソース名は、このテストが暫定的に固定するインターフェース
# aws_iam_policy.permissions_boundary である（AC-7-8 ⑧ (ii) は名前の実体を構成側が持つとする。
# 実装側は同じ名前で作ってよいし、都合が悪ければテストごと見直す）。構成にまだ無い間、
# 本ファイルの全 run は参照エラーで評価不能になる（Red の理由は「構成にまだ無い」こと）。
# ほかの検査を巻き込まないよう、boundary を参照しない検査（(4) の改め・(13)・(16)・(17)）は
# ac_10_4_o_budgets_deny_and_passrole_guards.tftest.hcl に分けてある。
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

override_resource {
  target = aws_iam_policy.permissions_boundary
  values = {
    arn = "arn:aws:iam::123456789012:policy/effort-tracker-permissions-boundary-override-marker"
  }
  override_during = plan
}

# --- (5)(iv) の改め（AC-7-8 ⑨ (i)） ---
run "self_protection_deny_resource_is_exactly_four_arns" {
  command = plan

  variables {
    self_protection_deny_actions = ["iam:PutRolePolicy", "iam:DeleteRolePolicy", "iam:AttachRolePolicy", "iam:DetachRolePolicy", "iam:UpdateAssumeRolePolicy", "iam:DeleteRole", "iam:CreatePolicyVersion", "iam:DeletePolicyVersion", "iam:SetDefaultPolicyVersion", "iam:DeletePolicy"]
  }

  assert {
    condition = anytrue([
      for stmt in [for s in jsondecode(aws_iam_role_policy.github_actions_deploy.policy).Statement : s if s.Effect == "Deny"] :
      alltrue([for n in var.self_protection_deny_actions : contains(try(tolist(stmt.Action), [stmt.Action]), n)])
      && !anytrue([for a in try(tolist(stmt.Action), [stmt.Action]) : startswith(a, "iam:Get") || startswith(a, "iam:List")])
      && !contains(keys(stmt), "Condition")
      && !anytrue([for r in try(tolist(stmt.Resource), [stmt.Resource]) : strcontains(r, "*")])
      && toset(try(tolist(stmt.Resource), [stmt.Resource])) == toset([
        aws_iam_role.github_actions_deploy.arn,
        aws_iam_policy.budget_freeze_new_resources.arn,
        aws_iam_role.budget_action_execution.arn,
        aws_iam_policy.permissions_boundary.arn,
      ])
      && length(try(tolist(stmt.Resource), [stmt.Resource])) == 4
    ])
    error_message = "自己保護の Deny 文（AC-7-8 ⑤の10個を含む文）のうち少なくとも1つが、Resource を * を含まない、デプロイロール・凍結ポリシー・Budget Action の実行ロール・boundary ポリシーの4つの ARN（構成側の属性）だけからなる形でなければならない（10-4-o (5)(iv) の改め・AC-7-8 ⑨ (i)）"
  }
}

# --- (14)(15)（AC-7-8 ⑧ (iii)） ---
run "create_role_and_put_role_policy_require_the_permissions_boundary" {
  command = plan

  assert {
    condition = alltrue([
      for stmt in [for s in jsondecode(aws_iam_role_policy.github_actions_deploy.policy).Statement : s if s.Effect == "Allow" && anytrue([for a in try(tolist(s.Action), [s.Action]) : a == "iam:CreateRole" || a == "iam:PutRolePolicy"])] :
      try(contains(keys(stmt.Condition.StringEquals), "iam:PermissionsBoundary"), false)
    ])
    error_message = "Allow で iam:CreateRole または iam:PutRolePolicy を含む文は、いずれも Condition.StringEquals[\"iam:PermissionsBoundary\"] を持たなければならない（条件を持たない文に残った形を落とす＝10-4-o (14)(i)）"
  }

  assert {
    condition = alltrue([
      for stmt in [for s in jsondecode(aws_iam_role_policy.github_actions_deploy.policy).Statement : s if s.Effect == "Allow" && anytrue([for a in try(tolist(s.Action), [s.Action]) : a == "iam:CreateRole" || a == "iam:PutRolePolicy"])] :
      try(
        length(try(tolist(stmt.Condition.StringEquals["iam:PermissionsBoundary"]), [stmt.Condition.StringEquals["iam:PermissionsBoundary"]])) == 1
        && try(tolist(stmt.Condition.StringEquals["iam:PermissionsBoundary"]), [stmt.Condition.StringEquals["iam:PermissionsBoundary"]])[0] == aws_iam_policy.permissions_boundary.arn
        && !strcontains(try(tolist(stmt.Condition.StringEquals["iam:PermissionsBoundary"]), [stmt.Condition.StringEquals["iam:PermissionsBoundary"]])[0], "*"),
        false
      )
    ])
    error_message = "iam:PermissionsBoundary の値は単一値で、構成側の boundary ポリシーの ARN と一致し、* を含んではならない（10-4-o (14)(ii)）"
  }

  assert {
    condition = alltrue([
      for stmt in [for s in jsondecode(aws_iam_role_policy.github_actions_deploy.policy).Statement : s if s.Effect == "Allow" && anytrue([for a in try(tolist(s.Action), [s.Action]) : a == "iam:CreateRole" || a == "iam:PutRolePolicy"])] :
      !contains(keys(try(stmt.Condition, {})), "StringLike")
    ])
    error_message = "iam:CreateRole・iam:PutRolePolicy を含む Allow の文は Condition.StringLike を持ってはならない（10-4-o (14)(iii)）"
  }

  assert {
    condition = alltrue([
      for stmt in [for s in jsondecode(aws_iam_role_policy.github_actions_deploy.policy).Statement : s if s.Effect == "Allow" && anytrue([for a in try(tolist(s.Action), [s.Action]) : a == "iam:CreateRole" || a == "iam:PutRolePolicy"])] :
      toset(try(tolist(stmt.Resource), [stmt.Resource])) == toset([format("arn:aws:iam::%s:role/effort-tracker-*", data.aws_caller_identity.current.account_id)])
    ])
    error_message = "iam:CreateRole・iam:PutRolePolicy を含む Allow の文の Resource は arn:aws:iam::<account>:role/effort-tracker-* の形だけでなければならない（10-4-o (14)(iv)）"
  }

  # (15) 空集合で緑にならない
  assert {
    condition     = length([for s in jsondecode(aws_iam_role_policy.github_actions_deploy.policy).Statement : s if s.Effect == "Allow" && contains(try(tolist(s.Action), [s.Action]), "iam:CreateRole")]) >= 1
    error_message = "Effect が Allow で iam:CreateRole を含む文が1つ以上なければならない（10-4-o (15)）"
  }

  assert {
    condition     = length([for s in jsondecode(aws_iam_role_policy.github_actions_deploy.policy).Statement : s if s.Effect == "Allow" && contains(try(tolist(s.Action), [s.Action]), "iam:PutRolePolicy")]) >= 1
    error_message = "Effect が Allow で iam:PutRolePolicy を含む文が1つ以上なければならない（10-4-o (15)）"
  }
}
