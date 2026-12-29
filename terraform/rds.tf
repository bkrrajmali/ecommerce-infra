# PostgreSQL that only the EKS nodes can reach. The app creates its tables and seed data.
module "rds" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/rds?ref=v1.3.0"

  name                      = "${var.name}-db"
  db_name                   = "shop"
  username                  = "shop"
  engine_version            = "17"
  instance_class            = var.db_instance_class
  vpc_id                    = module.vpc.vpc_id
  subnet_ids                = module.private_subnets.subnet_ids
  allowed_security_group_id = module.eks_cluster.cluster_security_group_id

  # Practice settings: destroy deletes the data for good, with no backup copy.
  skip_final_snapshot  = true
  secret_recovery_days = 0
}
