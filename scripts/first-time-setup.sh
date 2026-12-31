#!/usr/bin/env bash
# Run once, with an AWS administrator login. Safe to run again.
# Creates the S3 bucket for Terraform's state, and the role that this repo's
# pipeline uses for plan and apply, without stored AWS keys.
set -euo pipefail

region=us-east-1
role=ecommerce-github-infra
repo='bkrrajmali@24952643/ecommerce-infra' # the number is GitHub's fixed ID for your account

account=$(aws sts get-caller-identity --query Account --output text | tr -d '\r')
provider="arn:aws:iam::$account:oidc-provider/token.actions.githubusercontent.com"

# Bucket names are shared by all AWS customers. Your account number makes this one unique,
# and it stays the same every time you run the script.
bucket="ecommerce-tfstate-$account"

if aws s3api head-bucket --bucket "$bucket" --expected-bucket-owner "$account" >/dev/null 2>&1; then
  echo "The bucket $bucket is already there."
else
  echo "Creating the bucket $bucket"
  aws s3api create-bucket --bucket "$bucket" --region "$region" >/dev/null
  aws s3api wait bucket-exists --bucket "$bucket"
fi
# Keep older copies of the state, so a mistake can be undone
aws s3api put-bucket-versioning --bucket "$bucket" --versioning-configuration Status=Enabled
# The state must never be public
aws s3api put-public-access-block --bucket "$bucket" --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$provider" >/dev/null 2>&1 ||
  aws iam create-open-id-connect-provider --url https://token.actions.githubusercontent.com --client-id-list sts.amazonaws.com >/dev/null

# Only this repo can use the role: its branches (plan) and its "production" environment (apply)
trust=$(cat <<JSON
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Federated": "$provider" },
    "Action": "sts:AssumeRoleWithWebIdentity",
    "Condition": {
      "StringEquals": { "token.actions.githubusercontent.com:aud": "sts.amazonaws.com" },
      "StringLike": { "token.actions.githubusercontent.com:sub": [
        "repo:$repo@*:ref:refs/heads/*",
        "repo:$repo@*:environment:production"
      ] }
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

echo
echo "Done. Two things to do in the ecommerce-infra repo:"
echo "1. Save this variable:"
echo "     AWS_ROLE_ARN = arn:aws:iam::$account:role/$role"
echo "2. Set the bucket in terraform/versions.tf:"
echo "     bucket = \"$bucket\""