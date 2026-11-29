output "ecr_repository_urls" {
  value = { for k, r in aws_ecr_repository.service : k => r.repository_url }
}

output "role_arns" {
  value = merge(
    {
      plan     = aws_iam_role.plan.arn
      ecr-push = aws_iam_role.ecr_push.arn
    },
    { for env, r in aws_iam_role.deploy : "deploy-${env}" => r.arn },
    { for env, r in aws_iam_role.terraform : "terraform-${env}" => r.arn },
  )
}
