# The role that the app repo's pipeline uses: push to these three image
# repositories and deploy to one namespace. Nothing else.

data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com" # already in your account
}

module "deploy_role" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/iam-role?ref=v1.3.0"

  name        = "${var.name}-github-deploy"
  description = "GitHub Actions in ${var.app_repo}, main branch only"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = data.aws_iam_openid_connect_provider.github.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = { "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com" }
        # GitHub adds the repo's own ID after the @
        StringLike = { "token.actions.githubusercontent.com:sub" = "repo:${var.app_repo}@*:ref:refs/heads/main" }
      }
    }]
  })
}

resource "aws_iam_role_policy" "deploy" {
  name = "push-images-and-find-cluster"
  role = module.deploy_role.role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:CompleteLayerUpload",
          "ecr:GetDownloadUrlForLayer",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart",
        ]
        Resource = [for repo in module.ecr : repo.ecr_arn]
      },
      {
        Effect   = "Allow"
        Action   = "eks:DescribeCluster"
        Resource = module.eks_cluster.cluster_arn
      },
    ]
  })
}

module "deploy_access" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-access-entry?ref=v1.3.0"

  cluster_name  = module.eks_cluster.cluster_name
  principal_arn = module.deploy_role.role_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy"
  namespaces    = [var.name]
}
