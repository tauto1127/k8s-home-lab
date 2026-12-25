# Hindsight runbook

Shared long-term memory for Hermes, Oh My Pi and ChatGPT. Flux deploys it from
`main`. Checked against the live cluster on 2026-12-25.

This repository is public. Keep credentials, Access application identifiers and
research-host connection details out of this file.

## Architecture

```text
Hermes (LAN)         -> 192.168.11.202:8888  hindsight-api, API key
Oh My Pi             -> hindsight-api.takutk.com -> tunnel -> same API, API key
ChatGPT              -> hindsight-mcp.takutk.com -> Cloudflare Access OAuth
                        -> tunnel -> 192.168.11.204:8080 access gateway -> API
Browser              -> hindsight-ui.takutk.com -> Cloudflare Access
                        -> tunnel -> 192.168.11.205:3000 control plane -> API

hindsight-api -> PostgreSQL pg/my-pgsql-cluster, database hindsight (pgvector)
```

DNS, tunnel routes and Access apps are managed in the Cloudflare dashboard. See
[cloudflare-dns.md](cloudflare-dns.md).

| Component | Current state |
| --- | --- |
| Helm chart / API image | `1.3.1` / `images.hindsight.ai/hindsight-api:1.3.1` |
| LLM | `openai-codex` `gpt-6-luna`, failover to OpenRouter `qwen/qwen3-30b-a3b-instruct-2507` |
| Reranker | `local` `hotchpotch/japanese-reranker-tiny-v2`, bucket batching on |
| Embeddings | `paraphrase-multilingual-MiniLM-L12-v2`; do not change it on a bank that already has data |
| Banks | `personal`, `research` |

Keep the API key requirement on `hindsight-api`. The API has a LAN address and
the `hindsight` namespace has no NetworkPolicy, so removing the key would expose
personal memory to the whole LAN.

## Where things are defined

| Path | Contents | Applied by |
| --- | --- | --- |
| `clusters/home/packages/hindsight/` | Namespace, HelmRepository, HelmRelease, gateway ExternalSecret | Flux |
| `apps/hindsight/values.yaml` | Helm values, passed through ConfigMap `hindsight-chart-values` | Flux |
| `apps/hindsight/runtime/` | ExternalSecret `hindsight-runtime`, OAuth PVC | Flux |
| `apps/hindsight/access-gateway/` | MCP gateway Deployment, Service and code | Flux |
| `apps/hindsight/database/` | CNPG role, database and `hindsight-role-auth` ExternalSecret | Manual |
| `apps/hindsight/oauth-proxy/` | Legacy OAuth Worker | `deploy-cloudflare.sh` |

`kubectl` and `helm` run on the controller, `takuto1127@192.168.11.28`.

## Change a setting

Do not run `helm upgrade` or `kubectl apply` for Flux-managed resources. On
2026-12-24 Flux overwrote a manual Helm upgrade after 15 minutes.

1. Branch from the latest `origin/main` and edit `apps/hindsight/values.yaml`.
2. Open a PR and wait for `validate-manifests`.
3. Merge. Flux polls `main` every minute and the ConfigMap label triggers the
   Helm upgrade, so allow a few minutes.
4. Confirm the rollout:

   ```bash
   ssh takuto1127@192.168.11.28
   kubectl -n flux-system get kustomization hindsight
   kubectl -n hindsight get helmrelease hindsight
   kubectl -n hindsight rollout status deployment/hindsight-api
   helm -n hindsight history hindsight --max 3
   ```

   Check that the Kustomization shows the merged commit, and that the changed
   variable is in the pod:

   ```bash
   kubectl -n hindsight exec deploy/hindsight-api -- env | grep '^HINDSIGHT_API_RERANKER'
   ```

The API uses `maxSurge: 0`, so recall is unavailable while the pod restarts.

### Upgrade the chart

Read the release notes for database migrations and confirm a recent backup
first. In the same PR, update:

- `spec.chart.spec.version` in `clusters/home/packages/hindsight/helmrelease.yaml`
- the chart version, artifact URL and SHA-256 in `.github/manifest-policy.yaml`

### Change the MCP gateway

```bash
node --test apps/hindsight/access-gateway/gateway.test.cjs
tar -C apps/hindsight -cf - access-gateway | ssh takuto1127@192.168.11.28 \
  'd=$(mktemp -d) && tar -xf - -C "$d" && kubectl kustomize "$d/access-gateway"; rm -rf "$d"' \
  | grep 'name: hindsight-access-gateway-code'
```

Changing `gateway.cjs` changes the generated ConfigMap name. Put the new name in
the inventory in `.github/manifest-policy.yaml` in the same PR.

### Change the database definitions

`apps/hindsight/database/` is not reconciled by Flux. After merging, copy the
directory to the controller and apply it:

```bash
kubectl apply --dry-run=server -k <dir>
kubectl apply -k <dir>
```

Both reclaim policies are `retain`, so deleting these resources keeps the data.

## Roll back

Revert the PR and merge the revert. Flux overwrites `helm rollback`.

The HelmRelease has `retries: 0` and does not roll back a failed upgrade by
itself. Read the cause, then fix it with a new commit:

```bash
kubectl -n hindsight describe helmrelease hindsight
kubectl -n hindsight logs deploy/hindsight-api --tail=100
```

Do not downgrade the chart after a database migration without checking that the
older version supports the new schema. Never uninstall the release or enable
`prune` to recover.

## Secrets

External Secrets reads 1Password through ClusterSecretStore `onepassword` and
refreshes every 24 hours.

| 1Password item | Used for |
| --- | --- |
| `hindsight-postgres-password` | Database password, in both `pg` and `hindsight` |
| `hindsight-openrouter-api-key` | OpenRouter fallback |
| `hindsight-api-auth-key` | API key for all clients, the gateway and the control plane |
| `hindsight-cp-access-key` | Control plane login |
| `flux-hindsight-gateway` | Cloudflare Access audience, issuer and JWKS URL |

Pods read these as environment variables, so restart the consumers after a
rotation has synced:

```bash
kubectl -n hindsight get externalsecret
kubectl -n hindsight rollout restart deployment/hindsight-api \
  deployment/hindsight-control-plane deployment/hindsight-access-gateway
```

Rotating `hindsight-api-auth-key` also requires updating Hermes, Oh My Pi and the
legacy Worker.

Each indexed LLM provider needs its own key. The fallback reads
`HINDSIGHT_API_LLM_1_API_KEY`, not the primary key.

## Codex sign-in

The primary LLM uses its own Codex OAuth credential on PVC
`hindsight-chatgpt-oauth`, separate from any other Codex CLI login. Use only a
personal account that is allowed to authorize this. Never copy another
`auth.json` into the PVC.

Check the file without printing it. Expected: `600 1000:1000`.

```bash
kubectl -n hindsight exec deploy/hindsight-api -- stat -c '%a %u:%g %n' \
  /home/hindsight/.hindsight/chatgpt/private/codex/auth.json
kubectl -n hindsight logs deploy/hindsight-api | grep -E 'LLM verified|Connection verified'
```

To sign in again, first rename the existing `auth.json` inside the pod, because
the helper refuses to overwrite it. Then copy
`apps/hindsight/login-codex.sh` to the controller and run it from a terminal:

```bash
scp apps/hindsight/login-codex.sh takuto1127@192.168.11.28:/tmp/
ssh -t takuto1127@192.168.11.28 'bash /tmp/login-codex.sh'
```

The helper's closing messages about OpenRouter being active predate the switch to
Codex. Restart `hindsight-api`, check the log lines above, then delete the renamed
file.

## Clients

### Hermes

Each profile has its own `~/.hermes/profiles/<profile>/hindsight/config.json`.
The API key is `HINDSIGHT_API_KEY` in that profile's `.env`.

### Oh My Pi

Set `hindsight.apiUrl` to `https://hindsight-api.takutk.com`, the bank to
`personal`, `HINDSIGHT_API_TOKEN` to the API key, and
`hindsight.recallTimeoutMs` to `90000`. This hostname relies on the API key, not
Cloudflare Access. `/openapi.json` and the health endpoints are public.

### ChatGPT

| Connector URL | Bank |
| --- | --- |
| `https://hindsight-mcp.takutk.com/mcp` | `personal` by default; a tool call may name another bank |
| `https://hindsight-mcp.takutk.com/mcp/research/` | `research`; requests naming another `bank_id` get 403 |

The gateway verifies the Cloudflare Access JWT, then adds the API key itself.
ChatGPT never holds the key. The connection from ChatGPT is confirmed working as
of 2026-12-25. Before treating the research path as a strict security boundary,
check the upstream MCP tools for other ways to select a bank.

### Control plane

Sign in to Cloudflare Access, then enter the access key on Hindsight's own login
page. Copy the key to a Mac clipboard without printing it:

```bash
ssh takuto1127@192.168.11.28 \
  "kubectl -n hindsight get secret hindsight-runtime -o jsonpath='{.data.HINDSIGHT_CP_ACCESS_KEY}' | base64 -d" | pbcopy
```

Copy it from Kubernetes, not from the secret store: the ExternalSecret trims a
trailing newline that would make the login fail.

### Research bridge

The user services `hindsight-research-proxy` and `hindsight-research-tunnel` on
`playground` were stopped and disabled on purpose on 2026-12-23. Do not restart
them as part of incident recovery.

### Legacy OAuth Worker

`hindsight.takutk.com` and `hindsight-origin.takutk.com` still respond, but the
current ChatGPT path does not use them. They were kept as a fallback until ChatGPT
worked through `hindsight-mcp.takutk.com`, so they are now candidates for removal.
Check that no other client uses them first.

## Health checks

```bash
curl -s http://192.168.11.202:8888/health
curl -s -o /dev/null -w '%{http_code}\n' <url>
```

| URL, without credentials | Expected |
| --- | ---: |
| `https://hindsight-api.takutk.com/health/live` | 200 |
| `https://hindsight-api.takutk.com/v1/default/banks/personal/config` | 401 |
| `https://hindsight-mcp.takutk.com/mcp` | 401 |
| `https://hindsight-mcp.takutk.com/mcp/research/` | 401 |
| `https://hindsight-ui.takutk.com/` | 302 |
| `https://hindsight-origin.takutk.com/health` | 403 |
| `http://192.168.11.204:8080/healthz` | 200 |

A 200 from a URL that should return 401, 302 or 403 means personal memory may be
exposed. Remove its tunnel route first, then investigate.

## Troubleshooting

| Symptom | Check |
| --- | --- |
| A setting disappeared | It was applied by hand. Put it in `values.yaml` on `main`. |
| Slow recall | `Reranking [cross-encoder]: N candidates scored in Xs` in the API log. Queries near 800 characters take about 5 s, short ones 1 to 2 s. |
| Control plane says `Invalid API key` | `HINDSIGHT_CP_DATAPLANE_API_KEY` must match the API key. Restart the control plane after a rotation. |
| Gateway returns 401 to a signed-in client | The audience, issuer and JWKS URL in `flux-hindsight-gateway` must match the Access app. |
| API restarts on first boot | Migrations and model loading are slow. Keep the 300 s liveness delay. |
| New pod stays `Pending` | Check CPU requests on the worker. |

## Backups

CloudNativePG backs up the whole `my-pgsql-cluster` daily, including the
`hindsight` database:

```bash
kubectl -n pg get scheduledbackup
kubectl -n pg get backup --sort-by=.metadata.creationTimestamp | tail
```

A restore of the Hindsight database has not been recorded as tested. The Codex
credential is on the OAuth PVC, not in this backup; if it is lost, sign in again.
