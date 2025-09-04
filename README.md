# VAULT-35159 Reproduction 

## Overview

* __Symptom__: Vault Agent intermittently fails to renew a managed lease before it expires.
* __Workarounds__:
  * Reducing the `lease_renewal_threshold` in the Vault Agent configuration appears to reduce the occurrence of the symptom
  * Reducing the TTL of the managed lease reduces the interval of time before a new lease is generated

## Prerequesites

* A Vault Enterprise license is needed for the Vault Server.  This can be created from a file (`/path/to/vault.hclic`) with the following:

```
kubectl create secret generic vault-license --from-literal="vault.chlic=$(cat /path/to/vault.hclic)"
```

## Reproduction

* `setup.sh`:  This script uses Helm aimed at a Kubernetes cluster (tested with Minikube) to deploy a PostgreSQL container, a Vault Dev Server container, the Vault Agent Injector, and a sample application annotated to have a Vault Agent injected.  The Vault Server is then configured with a Database Secrets Engine using a PostgreSQL connection and a role configured with a 4m `max_ttl` and 1m `ttl`.
* `cleanup.sh`: Tears down the environment.
* `watch-injected-leases.sh`: After running `setup.sh`, queries the `sys/raw` API of the Vault server to list leases managed by the Database Secrets Engine.
  * _Note: This attempts to query the Vault server via the service endpoint; may need to port-forward the Vault service endpoint or run `minikube tunnel` for it to work._

The Vault Agent is configured via Annotations in `yml/injected-app.yml`.

The symptom can be observed from outpout from `watch-injected-lease.sh` when the lease ID changes, and the `issued` timestamp occurs after the previous lease ID's `expires` timestamp.

Example of the symptom occurring:

```
{"id":"database/creds/postgres/3w7AXdePzcnqVZVwNSp4qrLU.orgsH","ttl":7000000000,"max_ttl":240000000000,"issued":"2025-09-04T18:04:18.658466712Z","renewed":"2025-09-04T18:08:11.027804008Z","expires":"2025-09-04T18:08:18.027803962Z"}
{"id":"database/creds/postgres/Nd4Ooat526QB74gRCp0AteQ3.orgsH","ttl":60000000000,"max_ttl":240000000000,"issued":"2025-09-04T18:08:38.95296795Z","renewed":"2025-09-04T18:08:38.960144578Z","expires":"2025-09-04T18:09:38.960144505Z"}
```

Example of the symptom failing to occur:

```
{"id":"database/creds/postgres/s3lnuVonPS937fU1nZJtBM7e.orgsH","ttl":27000000000,"max_ttl":240000000000,"issued":"2025-09-04T17:43:34.561245752Z","renewed":"2025-09-04T17:47:07.005113278Z","expires":"2025-09-04T17:47:34.005113101Z"}
{"id":"database/creds/postgres/hdgY48enP3wjaX5nRERxIxX5.orgsH","ttl":60000000000,"max_ttl":240000000000,"issued":"2025-09-04T17:47:10.288261392Z","renewed":"2025-09-04T17:47:10.298891185Z","expires":"2025-09-04T17:48:10.298890975Z"}
```

