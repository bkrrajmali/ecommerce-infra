#!/usr/bin/env bash
# Makes the app's namespace and gives it the database login. The pipeline runs this after apply.
set -euo pipefail
cd "$(dirname "$0")/../terraform"

aws eks update-kubeconfig --name "$(terraform output -raw cluster_name)"

login=$(aws secretsmanager get-secret-value --secret-id "$(terraform output -raw db_secret)" --query SecretString --output text)
password=$(jq -r .password <<<"$login")
if [ -n "${GITHUB_ACTIONS:-}" ]; then echo "::add-mask::$password"; fi

kubectl create namespace ecommerce --dry-run=client -o yaml | kubectl apply -f -
kubectl create secret generic db --namespace ecommerce --dry-run=client -o yaml \
  --from-literal=PGHOST="$(terraform output -raw db_host)" \
  --from-literal=PGDATABASE="$(terraform output -raw db_name)" \
  --from-literal=PGUSER="$(jq -r .username <<<"$login")" \
  --from-literal=PGPASSWORD="$password" | kubectl apply -f -
