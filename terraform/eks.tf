module "eks_cluster_role" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/iam-role?ref=v1.3.0"

  name        = "${local.cluster_name}-cluster"
  policy_arns = ["arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"]

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "eks.amazonaws.com" }
      Action    = ["sts:AssumeRole", "sts:TagSession"]
    }]
  })
}

module "eks_node_role" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/iam-role?ref=v1.3.0"

  name = "${local.cluster_name}-node"
  policy_arns = [
    "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy",
    "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy",
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly",
  ]

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

# The API address is public because GitHub's machines have no fixed IP.
# Nobody gets in without an AWS login that is listed in the cluster.
module "eks_cluster" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-cluster?ref=v1.3.0"

  cluster_name       = local.cluster_name
  kubernetes_version = var.kubernetes_version
  cluster_role_arn   = module.eks_cluster_role.role_arn
  subnet_ids         = module.private_subnets.subnet_ids
}

# Before the nodes, so pods get an address straight away
module "eks_network_addons" {
  source   = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-addon?ref=v1.3.0"
  for_each = toset(["vpc-cni", "kube-proxy"])

  cluster_name       = module.eks_cluster.cluster_name
  kubernetes_version = var.kubernetes_version
  addon_name         = each.value
}

module "eks_nodes" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-node-group?ref=v1.3.0"

  cluster_name       = module.eks_cluster.cluster_name
  node_group_name    = "default"
  node_role_arn      = module.eks_node_role.role_arn
  subnet_ids         = module.private_subnets.subnet_ids
  kubernetes_version = var.kubernetes_version
  instance_types     = [var.node_instance_type]
  min_size           = 2
  desired_size       = 2
  max_size           = 3

  # Nodes need the internet to join the cluster
  depends_on = [module.eks_network_addons, module.private_route_table]
}

module "eks_coredns" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-addon?ref=v1.3.0"

  cluster_name       = module.eks_nodes.cluster_name # waits for the nodes
  kubernetes_version = var.kubernetes_version
  addon_name         = "coredns"
}

module "admin_access" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-access-entry?ref=v1.3.0"
  count  = var.admin_arn == "" ? 0 : 1

  cluster_name  = module.eks_cluster.cluster_name
  principal_arn = var.admin_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
}
