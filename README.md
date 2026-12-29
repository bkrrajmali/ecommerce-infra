# ecommerce-infra

Terraform for the shop in `ecommerce-app`: network, EKS cluster, PostgreSQL (RDS) and three ECR image repositories. Built from [aws-terraform-modules](https://github.com/bkrrajmali/aws-terraform-modules) `v1.3.0`.

| File | Creates |
|---|---|
| `network.tf` | VPC, 2 public and 2 private subnets, NAT gateway |
| `eks.tf` | Cluster `ecommerce-eks`, two `t3.medium` nodes |
| `rds.tf` | Private PostgreSQL 17. The password is only in Secrets Manager |
| `ecr.tf` | `ecommerce/catalog`, `ecommerce/orders`, `ecommerce/web` |
| `github.tf` | The role that the app's pipeline uses |

##  How a change goes live

1. Make a branch and push it. The pipeline shows the plan.
2. Open a pull request. A second person reads the plan and approves it, then it can be merged. Nobody can push to `main` directly.
3. The pipeline plans again on `main` and waits. After a second approval it applies exactly that plan.

## Set up (once)

1. **AWS role.** Run `bash scripts/first-time-setup.sh` with an administrator login.
2. **Variables.** Settings > Secrets and variables > Actions > Variables: `AWS_ROLE_ARN` from the script, and optionally `ADMIN_ARN`, your own IAM user's ARN, for `kubectl`.
3. **Approval.** Settings > Environments > New environment, named `production`. Add yourself under Required reviewers, and under Deployment branches allow only `main`.
4. **Protect `main`.** Settings > Rules > Rulesets > New branch ruleset, for the default branch: require a pull request with 1 approval, dismiss old approvals when new commits are pushed, require the status check `plan` with the branch up to date, block force pushes. Leave the bypass list empty.
5. **Connect the app.** After the first apply, save the output `app_repo_role_arn` as the variable `AWS_ROLE_ARN` in the `ecommerce-app` repo and run its Deploy workflow.

On a free GitHub account, steps 3 and 4 need a public repo.

If the app repo has another name, change `app_repo` in `terraform/variables.tf`. If this repo has another name, change `repo` in the setup script.

## Cost

Roughly US$6 to 7 a day in us-east-1 while it is running: cluster $2.40, nodes $2.00, NAT gateway $1.10, load balancer $0.55, database $0.40. These are estimates; check the [AWS calculator](https://calculator.aws/).

**When you finish, run the workflow on `main` with `destroy` and approve it.** It deletes everything, including the images and all data in the database, with no backup.

## Before real customers use this

- `rds.tf`: keep a final snapshot, and turn on `multi_az` and `deletion_protection`.
- Add a domain and HTTPS.
- Use a separate read-only role for the plan. With one administrator role, anyone who can push a branch could change the workflow there and skip the approval.
