# Cloudflare DNS / Tunnel / Access

Last verified: 2026-12-01 (live `dig` + repo inspection)

Zone: `takutk.com`
Authoritative NS: `ivan.ns.cloudflare.com`, `rita.ns.cloudflare.com`

DNS records, Tunnel ingress, Access applications, and WAF rules live in the
Cloudflare dashboard. This repo has **no Terraform / external-dns / zone API
config**; changing DNS is a dashboard or API operation, not a Git operation.
MyDNS is retired and has no NS delegation left under `takutk.com`.

This page is orientation and a cleanup list, not a copy of the zone. Re-run the
verification commands before trusting a row.

## Source of truth

| Thing | Location |
|---|---|
| DNS zone | Cloudflare dashboard |
| Home Tunnel `jitaku` ingress | Cloudflare dashboard (remote-managed) |
| Access apps / policies | Cloudflare dashboard, team `takuto.cloudflareaccess.com` |
| OAuth Worker source + route | `apps/hindsight/oauth-proxy/wrangler.toml` |
| Worker deploy / verify | `apps/hindsight/deploy-cloudflare.sh`, `apps/hindsight/verify-cloudflare.sh` |
| Access CLI tokens | `~/.cloudflared/` (not in repo) |

## Tunnels

| Name | UUID | Connector | Notes |
|---|---|---|---|
| `jitaku` | `5ded1678-b238-4cd4-8b3f-486a97d6774f` | `pve` `192.168.11.9`, `cloudflared tunnel run --token` | Main home ingress. Remotely managed; no `/etc/cloudflared`. |
| `mcp` | `1685816f-…` | k8s `taskschuter-mcp-cloudflared` | MCP-only. |
| `gcp` | `7192765d-…` | GCP side | Per `rdc-controlled-access` handoff. |

Do not create a second home tunnel. `cloudflared` is installed locally on the
k8s workstation but is not running there; the connector is `pve`.

## Hostnames

Live check: proxied names resolve to `104.21.40.119` / `172.67.151.17`;
CNAME-flattened names resolve to the home IP `114.186.120.91`.

| Hostname | Cloudflare side | Origin / notes |
|---|---|---|
| `takutk.com` | NS only, no A record | — |
| `www.takutk.com` | Proxied | Origin undocumented |
| `home.takutk.com` | A `114.186.120.91`, TTL ~60 | Dynamic home IP target; verify the updater before changing DNS |
| `s3.takutk.com` | Proxied | MinIO / S3 path-style endpoint used by Nextcloud |
| `minio.s3.takutk.com` | CNAME `home.takutk.com` | Public asset URLs; keep working during any MinIO/RustFS cutover |
| `nc.takutk.com` | CNAME `home.takutk.com` | CT100 Nginx `192.168.11.15` → Nextcloud |
| `rt.takutk.com` | CNAME `home.takutk.com` | Research host `rt` (SSH port 7000) |
| `rsshub.takutk.com` | Proxied → `jitaku` | Kong `192.168.11.211:80` → RSSHub; `ACCESS_KEY`, not Access (RSS readers cannot pass the login) |
| `hermes.takutk.com` | Proxied → `jitaku` | Hermes Web UI; Cloudflare Access |
| `playground.takutk.com` | Proxied → `jitaku` | SSH to an old IP; public HTTP is 502. Do not hijack |
| `rdc.takutk.com` | Proxied → `jitaku` | `192.168.11.163:1337` (OliveTin); Access app `rdc`, policy `main-root` |
| `hindsight.takutk.com` | Cloudflare Worker | Route in `wrangler.toml`; OAuth proxy in front of `hindsight-origin` |
| `hindsight-origin.takutk.com` | Proxied → `jitaku` | `hindsight-api.hindsight.svc.cluster.local:8888`; WAF blocks requests without `X-Proxy-Secret` (anonymous must be 403) |
| `hindsight-api.takutk.com` | Proxied → `jitaku` | `192.168.11.202:8888`; Bearer API key, not Access |
| `hindsight-mcp.takutk.com` | Proxied → `jitaku` | `192.168.11.204:8080` access-gateway; Access app `Hindsight MCP - staging` |
| `mc-wiki.takutk.com` | Proxied → `jitaku` | CT107 `192.168.11.158:8081` DokuWiki; public, `noindex` |
| `sakura-research.takutk.com` | Proxied | Access app; CLI token in `~/.cloudflared/` |
| `blog.takutk.com` | Proxied | Retired 2026-10-03, WordPress scaled to 0. DNS remains → cleanup candidate |
| `couchdb.takutk.com` | CNAME `home.takutk.com` | CouchDB removed 2026-10-15; DNS remains → cleanup candidate |

## Access

- Team / login host: `takuto.cloudflareaccess.com`
- Reuse the reusable policy `main-root` for owner-only apps.
- Do not create a second Access team.
- Apps documented here: `rdc`, `Hindsight MCP - staging`, `hermes`, `sakura-research`.
- Worker secrets (`SESSION_SECRET`, `PROXY_SECRET`, `HINDSIGHT_API_TOKEN`,
  `ALLOWED_EMAIL`) are set in Cloudflare, not in this repo.

## Change procedure

1. Change DNS / Tunnel ingress / Access in the dashboard.
2. DNS sanity check:

   ```bash
   dig +short NS takutk.com
   dig +short CNAME <host>.takutk.com
   dig +short A <host>.takutk.com
   ```

3. For the Hindsight Worker, publish only through the gated script:

   ```bash
   bash apps/hindsight/deploy-cloudflare.sh
   bash apps/hindsight/verify-cloudflare.sh
   ```

   `deploy-cloudflare.sh` refuses to deploy unless the private origin returns
   403 to an anonymous request.

4. For subdomain delegation: there is none today. If one is added later,
   record it here with its NS targets.

## MyDNS retirement

- No NS delegation for `s3`, `home`, or `couchdb`.
- No current repo or `llm-context` reference to `kawauchi.homeip.mydns.jp`
  (the old MyDNS host still resolves to `153.127.68.70`).
- Before cancelling, confirm what updates `home.takutk.com` (TTL ~60 suggests a
  router or DDNS client). If that updater uses MyDNS, migrate it to the
  Cloudflare API first.

## Open cleanup

- `blog.takutk.com` DNS after WordPress retirement.
- `couchdb.takutk.com` DNS after CouchDB removal.
- `playground.takutk.com` points at an old IP and returns 502.
- `wiki/pages/k8s-home-lab.md` still says a Cloudflare NS delegation needs
  cleanup; live DNS shows none, so that note is stale.
