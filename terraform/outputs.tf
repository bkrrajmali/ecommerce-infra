output "app_repo_role_arn" {
  description = "Save this as the variable AWS_ROLE_ARN in the app repo."
  value       = module.deploy_role.role_arn
}

output "cluster_name" {
  value = module.eks_cluster.cluster_name
}

output "ecr_repositories" {
  value = { for name, repo in module.ecr : name => repo.repository_url }
}

output "db_host" {
  value = module.rds.host
}

output "db_name" {
  value = module.rds.db_name
}

output "db_secret" {
  value = module.rds.secret_name
}
