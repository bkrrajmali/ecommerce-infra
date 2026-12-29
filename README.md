# ecommerce-infra

Terraform for the shop in `ecommerce-app`: network, EKS cluster, PostgreSQL (RDS) and three ECR image repositories. Built from [aws-terraform-modules](https://github.com/bkrrajmali/aws-terraform-modules) `v1.3.0`.

| File | Creates |
|---|---|
| `network.tf` | VPC, 2 public and 2 private subnets, NAT gateway |
| `eks.tf` | Cluster `ecommerce-eks`, two `t3.medium` nodes |
| `rds.tf` | Private PostgreSQL 17. The password is only in Secrets Manager |
| `ecr.tf` | `ecommerce/catalog`, `ecommerce/orders`, `ecommerce/web` |
| `github.tf` | The role that the app's pipeline uses |

## Set up

1. **Create the pipeline's AWS role (once).** Open AWS CloudShell as an administrator, upload `scripts/first-time-setup.sh` and run `bash first-time-setup.sh`.
2. **Add variables** in this repo under Settings > Secrets and variables > Actions > Variables:
   - `AWS_ROLE_ARN`: the value that the script printed.
   - `ADMIN_ARN` (optional): your own IAM user's ARN, so that you can use `kubectl`.
3. **Build it.** Actions > Infrastructure > Run workflow. Choose `plan` and read it, then run it again with `apply`. That takes about 20 minutes.
4. **Connect the app.** The end of the Terraform output shows `app_repo_role_arn`. Save it as the variable `AWS_ROLE_ARN` in the `ecommerce-app` repo, then run its Deploy workflow.

If the app repo has another name, change `app_repo` in `terraform/variables.tf`. If this repo has another name, change `repo` in the setup script.

## Cost

Roughly US$6 to 7 a day in us-east-1 while it is running: cluster $2.40, nodes $2.00, NAT gateway $1.10, load balancer $0.55, database $0.40. These are estimates; check the [AWS calculator](https://calculator.aws/).

**When you finish, run the workflow with `destroy`.** It deletes everything, including the images and all data in the database, with no backup.

## Before real customers use this

- `rds.tf`: keep a final snapshot, and turn on `multi_az` and `deletion_protection`.
- Add a domain and HTTPS.
- Require an approval before `apply` and `destroy`, and give the pipeline's role less than administrator rights.
