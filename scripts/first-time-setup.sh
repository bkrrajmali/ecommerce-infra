#!/usr/bin/env bash
# Run once, with an AWS administrator login (AWS CloudShell is easiest).
# Creates the role that lets this repo's pipeline build the infrastructure, without stored AWS keys.
set -euo pipefail

role=ecommerce-github-infra
repo='bkrrajmali@24952643/ecommerce-infra' # the number is GitHub's fixed ID for your account
bucket=aws-terraform-eks-3245

account=$(aws sts get-caller-identity --query Account --output text)
provider="arn:aws:iam::$account:oidc-provider/token.actions.githubusercontent.com"

aws s3api head-bucket --bucket "$bucket" >/dev/null || { echo "Can't open the state bucket $bucket. Check that you are in the right AWS account."; exit 1; }
aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$provider" >/dev/null ||
  aws iam create-open-id-connect-provider --url https://token.actions.githubusercontent.com --client-id-list sts.amazonaws.com >/dev/null

# Only the main branch of this one repo can use the role
trust=$(cat <<JSON
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Federated": "$provider" },
    "Action": "sts:AssumeRoleWithWebIdentity",
    "Condition": {
      "StringEquals": { "token.actions.githubusercontent.com:aud": "sts.amazonaws.com" },
      "StringLike": { "token.actions.githubusercontent.com:sub": "repo:$repo@*:ref:refs/heads/main" }
    }
  }]
}
JSON
)
if aws iam get-role --role-name "$role" >/dev/null 2>&1; then
  aws iam update-assume-role-policy --role-name "$role" --policy-document "$trust"
else
  aws iam create-role --role-name "$role" --assume-role-policy-document "$trust" >/dev/null
fi
# It creates networks, clusters, databases and other roles, so it needs administrator rights
aws iam attach-role-policy --role-name "$role" --policy-arn arn:aws:iam::aws:policy/AdministratorAccess

echo "Done. In the ecommerce-infra repo, save this variable:"
echo "  AWS_ROLE_ARN = arn:aws:iam::$account:role/$role"
