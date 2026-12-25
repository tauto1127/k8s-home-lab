# Cloudflare DNS / Tunnel / Access

Last verified: 2026-12-25 (Cloudflare API import + read-only inspection of the connector)

Zones: `takutk.com`, `takutk.shop`
Authoritative NS for `takutk.com`: `ivan.ns.cloudflare.com`, `rita.ns.cloudflare.com`

This page is orientation and a cleanup list, not a copy of the zone. Hostnames,
origins and Access rules are not listed here; read them from the dashboard or
from the import described below.

## Source of truth

The **Cloudflare dashboard** is still the source of truth for DNS records, Tunnel
ingress, Access applications and WAF rules.

The private repository `tauto1127/tofu-house` holds an OpenTofu import of DNS,
remotely managed tunnel ingress and Access (`cloudflare/*.tf`). Its state is in R2, but it
has no write token yet, so editing those files changes nothing, and dashboard
changes are not reflected there automatically. WAF rules are not imported. Its
README lists the remaining steps. This public repo holds no Cloudflare
configuration for them.

| Thing | Location |
|---|---|
| DNS, ingress, Access, WAF | Cloudflare dashboard, team `takuto.cloudflareaccess.com` |
| Imported copy (not applied) | `tauto1127/tofu-house` `cloudflare/` |
| Connector and DDNS host files | `tauto1127/tofu-house` `lxc/cloudflare-gate/` |
| Access CLI tokens | `~/.cloudflared/` (not in repo) |

## Tunnels

| Name | UUID | Managed | Connector |
|---|---|---|---|
| `jitaku` | `5ded1678-b238-4cd4-8b3f-486a97d6774f` | dashboard | Proxmox LXC 131 `cloudflare-gate` |
| `gcp` | `7192765d-…` | dashboard | GCP side |
| `sakura` | `72b4d1fa-…` | dashboard | research host |
| `taskschuter-mcp` | `1685816f-…` | local config | k8s `taskschuter-mcp-cloudflared` |
| `mau-relay` | `e10a6603-…` | local config | k8s `apps/mau-relay/` (sidecar) |

`jitaku` is the main home ingress, for Kubernetes and non-Kubernetes origins.
Do not create a second home tunnel.

### `cloudflare-gate` (LXC 131)

- Reach it through `pve`: `ssh root@192.168.11.9`, then `pct exec 131 -- <cmd>`.
- `cloudflared.service` runs `tunnel run`; ingress is delivered by Cloudflare and
  there is no `config.yml` on the host.
- `cloudflare-ddns.timer` keeps `home.takutk.com` on the home IPv4 every two
  minutes. Names that CNAME to it depend on this timer.
- It has no scheduled backup by choice; rebuild it from
  `tofu-house` `lxc/cloudflare-gate/`.

## Constraints to keep

| Hostname | Constraint |
|---|---|
| `rsshub.takutk.com` | Protected by `ACCESS_KEY`, not Access: RSS readers cannot pass the login |
| `hindsight-api.takutk.com` | Protected by the Bearer API key, not Access |
| `mc-wiki.takutk.com` | Intentionally public, `noindex` |
| `minio.s3.takutk.com` | CNAME `home.takutk.com`; public asset URLs, keep working during any MinIO/RustFS cutover |

## Access

- Team / login host: `takuto.cloudflareaccess.com`
- Reuse the reusable policy `main-root` for owner-only apps.
- Do not create a second Access team.

## Change procedure

1. Change DNS / Tunnel ingress / Access in the dashboard.
2. DNS sanity check:

   ```bash
   dig +short NS takutk.com
   dig +short CNAME <host>.takutk.com
   dig +short A <host>.takutk.com
   ```

3. For subdomain delegation: there is none today. If one is added later,
   record it here with its NS targets.

## MyDNS retirement

`home.takutk.com` moved from MyDNS to the DDNS timer on LXC 131 (2026-11-15).
Before cancelling MyDNS, stop the old updaters (router, VM 105) and watch for at
least a day.

## Open cleanup

- `hindsight.takutk.com` DNS after the OAuth Worker removal on 2026-12-25; it returns 522.
- `blog.takutk.com` DNS and tunnel rule after WordPress retirement.
- `couchdb.takutk.com` DNS after CouchDB removal.
- `nc.takutk.com` has a `jitaku` ingress rule, but its DNS is a direct CNAME to
  `home.takutk.com`, so the rule is unused.
