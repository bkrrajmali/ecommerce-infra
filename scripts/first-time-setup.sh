#!/usr/bin/env bash
# Run once, with an AWS administrator login. Safe to run again.
# Creates the two roles that this repo's pipeline uses, without stored AWS keys:
#   plan   any branch, can only read
#   apply  only jobs in the "production" environment, which wait for an approval
set -euo pipefail

repo='bkrrajmali@24952643/ecommerce-infra' # the number is GitHub's fixed ID for your account
bucket=aws-terraform-eks-3245

account=$(aws sts get-caller-identity --query Account --output text | tr -d '\r')
provider="arn:aws:iam::$account:oidc-provider/token.actions.githubusercontent.com"

aws s3api head-bucket --bucket "$bucket" >/dev/null || { echo "Can't open the state bucket $bucket. Check that you are in the right AWS account."; exit 1; }
aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$provider" >/dev/null ||
  aws iam create-open-id-connect-provider --url https://token.actions.githubusercontent.com --client-id-list sts.amazonaws.com >/dev/null

# make_role NAME WHO: only GitHub jobs that match WHO can use the role
make_role() {
  local trust
  trust=$(cat <<JSON
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Federated": "$provider" },
    "Action": "sts:AssumeRoleWithWebIdentity",
    "Condition": {
      "StringEquals": { "token.actions.githubusercontent.com:aud": "sts.amazonaws.com" },
      "StringLike": { "token.actions.githubusercontent.com:sub": "repo:$repo@*:$2" }
    }
  }]
}
JSON
)
  if aws iam get-role --role-name "$1" >/dev/null 2>&1; then
    aws iam update-assume-role-policy --role-name "$1" --policy-document "$trust"
  else
    aws iam create-role --role-name "$1" --assume-role-policy-document "$trust" >/dev/null
  fi
}

make_role ecommerce-infra-plan 'ref:refs/heads/*'
aws iam attach-role-policy --role-name ecommerce-infra-plan --policy-arn arn:aws:iam::aws:policy/ReadOnlyAccess
# Terraform reads the database login back while it plans
aws iam put-role-policy --role-name ecommerce-infra-plan --policy-name read-db-login --policy-document "{
  \"Version\": \"2012-10-17\",
  \"Statement\": [{
    \"Effect\": \"Allow\",
    \"Action\": \"secretsmanager:GetSecretValue\",
    \"Resource\": \"arn:aws:secretsmanager:us-east-1:$account:secret:ecommerce-db-login-*\"
  }]
}"

make_role ecommerce-infra-apply 'environment:production'
# It creates networks, clusters, databases and other roles, so it needs administrator rights
aws iam attach-role-policy --role-name ecommerce-infra-apply --policy-arn arn:aws:iam::aws:policy/AdministratorAccess

echo "Done. In the ecommerce-infra repo, save these two variables:"
echo "  AWS_PLAN_ROLE_ARN  = arn:aws:iam::$account:role/ecommerce-infra-plan"
echo "  AWS_APPLY_ROLE_ARN = arn:aws:iam::$account:role/ecommerce-infra-apply"
if aws iam get-role --role-name ecommerce-github-infra >/dev/null 2>&1; then
  echo "The role ecommerce-github-infra from the earlier version of this script is no longer used. You can delete it."
fi
