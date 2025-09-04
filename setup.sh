#!/usr/bin/env bash
# 1. Deploy PostgreSQL pod and service
# 2. Deploy Vault server and Agent Injector
# 3. Confgure Database secrets engine
# 4. Configure Kubernetes auth method
# 5. Deploy App with injected Vault Agent rendering Postgres creds

ymlDir="./yml"
helmDir="./helm"
kx="kubectl exec -it"

# 1. Deploy PostgreSQL pod and service, Agent template_config ConfigMap
kubectl create -f $ymlDir/postgres.yml -f $ymlDir/agent-config.yml
sleep 3

# 2. Deploy Vault server and Agent Injector
helm install vault hashicorp/vault -f $helmDir/vault.yml
sleep 3

# 3. Confgure Database secrets engine
$kx vault-0 -- sh -c 'vault login root ; vault namespace create admin ; vault secrets enable -ns admin database'
$kx vault-0 -- sh -c 'vault write -ns admin database/config/postgres \
  plugin_name=postgresql-database-plugin \
  connection_url=postgresql://{{username}}:{{password}}@postgres.default.svc.cluster.local:5432/postgres?sslmode=disable \
  username=root \
  password=rootpassword \
  allowed_roles="*"'
$kx vault-0 -- vault write -ns admin database/roles/postgres \
  db_name=postgres \
  default_ttl=1m \
  max_ttl=4m \
  creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; GRANT SELECT ON ALL TABLES IN SCHEMA public TO \"{{name}}\";"
#$kx vault-0 -- vault read -ns admin database/creds/postgres

# 4. Configure Kubernetes auth method
$kx vault-0 -- vault policy write -ns admin db - << EOF
path "database/*" { capabilities = ["create", "read", "update", "delete", "list"] }
EOF
$kx vault-0 -- vault auth enable -ns admin kubernetes
# The $KUBERNETES_* env vars are set with the shell profile in the container
$kx vault-0 -- sh -c 'vault write -ns admin auth/kubernetes/config kubernetes_host=https://${KUBERNETES_SERVICE_HOST}:${KUBERNETES_SERVICE_PORT_HTTPS} kubernetes_ca_cert=@/var/run/secrets/kubernetes.io/serviceaccount/ca.crt'
$kx vault-0 -- vault write -ns admin auth/kubernetes/role/vault bound_service_account_names=vault bound_service_account_namespaces="*" policies=default,db ttl=5m
#$kx vault-0 -- vault write -ns admin auth/kubernetes/login jwt=@/var/run/secrets/kubernetes.io/serviceaccount/token role=vault

# 5. Deploy App with injected Vault Agent rendering Postgres creds
sleep 10
kubectl create -f $ymlDir/injected-app.yml

echo 'Complete!  Monitor vault-agent logs on injected-app with:
   kubectl logs -f injected-app -c vault-agent'
