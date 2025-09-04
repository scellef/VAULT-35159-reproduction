#!/usr/bin/env bash
export VAULT_ADDR="http://$(kubectl get svc vault -o jsonpath='{.spec.clusterIP}'):8200"
export VAULT_TOKEN="root"
clear
ns=$(vault read -field=id sys/namespaces/admin)
while : ; do 
  for i in $(vault list -format=json sys/raw/namespaces/${ns}/sys/expire/id/database/creds/postgres/ | jq '.[]' -r) ; do 
    vault read -field=value sys/raw/namespaces/${ns}/sys/expire/id/database/creds/postgres/$i | 
      jq -cM ' .| if has ("lease_id") then {"id": .lease_id, "ttl": .secret.lease, "max_ttl": .secret.max_ttl, "issued": .issue_time, "renewed": .last_renewal_time, "expires": .expire_time} else "missing lease" end'
    done
  sleep 3
done
