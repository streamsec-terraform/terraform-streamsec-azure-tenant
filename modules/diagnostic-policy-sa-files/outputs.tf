output "remediations" {
  description = "With `create_remediations = false`, the remediation to run in each subscription of `subscriptions`, by subscription ID: its name and the policy assignment it remediates. null otherwise."
  value = var.create_remediations ? null : {
    for key, assignment_id in local.remediation_assignment_ids : key => { name = local.remediation_name, policy_assignment_id = assignment_id }
  }
}
