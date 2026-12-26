# Cloudflare DNS / Tunnel / Access

Last verified: 2026-12-25 (Cloudflare API import + read-only inspection of the connector)
Change procedure updated 2026-12-26 for the `tofu-house` CI.

Zones: `takutk.com`, `takutk.shop`
Authoritative NS for `takutk.com`: `ivan.ns.cloudflare.com`, `rita.ns.cloudflare.com`

This page is orientation and a cleanup list, not a copy of the zone. Hostnames,
origins and Access rules are not listed here; read them from `tofu-house` or the
dashboard.

## Source of truth

DNS records, ingress of the remotely managed tunnels and Access applications and
policies are defined in the private repository `tauto1127/tofu-house`
(`cloudflare/*.tf`, OpenTofu, state in R2). GitHub Actions plans pull requests and
applies `main`, so a dashboard edit to a managed resource is reverted by the next
apply.

Not managed there, so still dashboard-only: WAF rules, locally configured
tunnels, identity providers, service tokens and read-only DNS records. A resource
newly created in the dashboard is not tracked until it is imported. This public
repo holds no configuration for the managed resources.

| Thing | Location |
|---|---|
| DNS, ingress, Access | `tauto1127/tofu-house` `cloudflare/` |
| WAF, team `takuto.cloudflareaccess.com` | Cloudflare dashboard |
| Connector and DDNS host files | `tauto1127/tofu-house` `lxc/cloudflare-gate/` |
| Access CLI tokens | `~/.cloudflared/` (not in repo) |

## Tunnels

| Name | UUID | Managed | Connector |
|---|---|---|---|
| `jitaku` | `5ded1678-b238-4cd4-8b3f-486a97d6774f` | `tofu-house` | Proxmox LXC 131 `cloudflare-gate` |
| `gcp` | `7192765d-…` | `tofu-house` | GCP side |
| `sakura` | `72b4d1fa-…` | `tofu-house` | research host |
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

1. Change `cloudflare/*.tf` in `tofu-house` and open a pull request; check the
   `plan` output.
2. Merge; `main` applies it. An apply that deletes or replaces a resource, or
   removes an ingress rule, stops; if intended, run the `tofu` workflow manually
   with `allow_delete`. An apply with actual changes has not been exercised yet
   (2026-12-26), so check the result.
3. DNS sanity check:

   ```bash
   dig +short NS takutk.com
   dig +short CNAME <host>.takutk.com
   dig +short A <host>.takutk.com
   ```

4. For subdomain delegation: there is none today. If one is added later,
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
