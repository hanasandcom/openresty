# Hanasand OpenResty

OpenResty is the reverse proxy and network gateway for Hanasand services. It routes web traffic, VM-hosted services, and selected SSH traffic from the server’s public ports.

## Services

- `hanasand.com` serves the main Hanasand website and application API.
- `identity.hanasand.com` serves Identity sign-in, account, and application-selection pages and API.
- `ti.hanasand.com/api` serves the Threat Intelligence API; other requests are closed without an HTTP response. The interface is served at `hanasand.com/ti`.
- `browsers.hanasand.com` provides the Browser API for browser sessions, streams, and WebSockets.
- `scanner.hanasand.com` provides the Scanner API and health check.
- `status.hanasand.com` serves the service status dashboard.
- `/sandbox` on `hanasand.com` opens the Sandbox application.
- `git.hanasand.com` provides Git-over-TLS on port 443 for Forgejo.

## VM routing

VMs are reachable at `<vm-name>.hanasand.com`; owners can publish services under their own hostnames. OpenResty refreshes the published route list from the Hanasand API every five seconds. Port 443 also carries VM TLS and SSH traffic, while arbitrary TCP and UDP services require explicit port routes.

VM route sync requires the same private `VM_PORT_ROUTE_TOKEN` in the Hanasand API and this repository’s `.env`.

## Inspur host ports

Each allocation covers 100 consecutive host ports. The table covers 2100–28999.
Assign new applications the lowest free block starting at 3000. The next available block is 6100–6199.
A port inside an assigned block stays with its owner even when no process listens on it.

The inventory includes host TCP and UDP listeners, OpenResty targets, and known release,
staging and recovery reservations. Container ports on private Docker networks can repeat.
Public protocol ports such as 22, 80 and 443 are separate. VM routes use 32000–45000.
Before assigning a free block, check `ss -Hltun`, Docker publications and pending deployments.
The registry records assignments and does not enforce them in the kernel.

| Host ports | Owner | Use or available capacity |
| --- | --- | --- |
| 2100–2199 | Mail IMAP | 2143 |
| 2200–2299 | SSH and Forgejo transport | 2222, 2223 |
| 2300–2399 | **Free** | 1 block |
| 2400–2499 | Mail SMTPS | 2465 |
| 2500–2599 | Mail submission and SMTP | 2525, 2587 |
| 2600–2699 | Mail relay submission | 2687 |
| 2700–2899 | **Free** | 2 blocks |
| 2900–2999 | Mail IMAPS | 2993 |
| 3000–3099 | Website | 3000 frontend, 3001 API, 3002 PostgreSQL, 3003–3095 frontend releases, 3096 API bridge, 3097 candidate API, 3098 live profile, 3099 candidate frontend |
| 3100–3199 | Mail | 3100 UI, 3101 API, 3103 alternate API, 3121 UI candidate, 3181 Stalwart |
| 3200–3299 | Website staging | 3200 frontend, 3201 API |
| 3300–3399 | VM staging | 3388 frontend, 3390 console |
| 3400–3499 | TURN | 3478 |
| 3500–3599 | Fastify sandbox | 3501 API, 3502 PostgreSQL |
| 3600–3699 | Status | 3600 production, 3681 staging |
| 3700–3799 | Identity | 3700 web, 3701 API, 3703 secondary API, 3704 secondary web |
| 3800–3899 | Browser API | 3801 |
| 3900–3999 | Forgejo | 3900 web and API, 3902 PostgreSQL |
| 4000–4099 | CDN | 4001 combined API and web, 4002 PostgreSQL, 4003 release candidate, 4004 local traffic and health routing, 4051 staging |
| 4100–4199 | Mail ManageSieve | 4191 |
| 4200–4299 | Internal | 4201 |
| 4300–4399 | GeoIP | 4301 |
| 4400–4499 | Logs | 4400 legacy, 4401 API, 4403 migration, 4404–4405 workers, 4406 alternate API |
| 4500–4599 | Threat Intelligence API | 4501 |
| 4600–4699 | TI scraper | 4601 |
| 4700–4799 | Parser | 4701 |
| 4800–4899 | AI API | 4801 |
| 4900–4999 | Support | 4901 |
| 5000–5099 | Minecraft backends | 5000 Cobbleverse, 5001 Create. Keep the existing 67.hanasand.com route on 5000. |
| 5100–5199 | Scanner | 5101 |
| 5200–5299 | Game API | 5201 |
| 5300–5399 | TURN over TLS | 5348 |
| 5400–5499 | PgBouncer | 5402 host, 18505 private Docker network |
| 5500–5599 | Inference servers | 5501 and 5503–5509 model lanes |
| 5600–5699 | AI model clients | 5601 production, 5603 staging |
| 5700–5799 | Greenbone | 5700 HTTPS, 5701 management |
| 5800–5899 | OVH metrics tunnel | 5801 local metrics |
| 5900–5999 | Logs staging | 5901 API, 5904 worker |
| 6000–6099 | Mail relay health | 6001 Inspur |
| 6100–6899 | **Free** | 8 blocks |
| 6900–6999 | Name Pending website | 6969 |
| 7000–8099 | **Free** | 11 blocks |
| 8100–8199 | Name Pending game server | 8100 |
| 8200–8299 | **Free** | 1 block |
| 8300–8399 | Staging and development reservations | 8300–8302 Speedrun, 8388–8389 VM staging |
| 8400–8499 | OpenResty ingress | 8443 HTTPS, 8444 HTTP |
| 8500–8599 | **Free** | 1 block |
| 8600–8699 | IDK | 8600 UI, 8601 API (configured, no active listener observed) |
| 8700–19099 | **Free** | 104 blocks |
| 19100–19199 | Minecraft Bedrock | 19132 TCP and UDP |
| 19200–22399 | **Free** | 32 blocks |
| 22400–22499 | OpenResty SSH and Git over TLS | 22443, 22444 |
| 22500–24399 | **Free** | 19 blocks |
| 24400–24499 | OpenResty VM TLS | 24444 |
| 24500–25499 | **Free** | 10 blocks |
| 25500–25599 | Minecraft routing | 25565–25567 |
| 25600–28999 | **Free** | 34 blocks |

OVH-only bindings do not reserve Inspur blocks. These include the standby database
bridge and replication tunnel (15432–15433), relay health (19262), host metrics (19901)
and the reverse Mail API tunnel (19911). Preserve fixed protocol and ingress ports.

Within each application block, reserve `00` for the frontend, `01` for its API and
`02` for PostgreSQL. Leave absent roles reserved. Keep private container ports internal.
The table lists fixed protocol ports, infrastructure and alternate release slots separately.
There are 223 unassigned blocks in the interval above.

Frontend-only releases temporarily serve the previous image on 3003 while replacing
3000. The deploy script toggles `/run/hanasand-frontend-standby` in OpenResty
without reloading workers. If a replacement fails, retry the frontend deployment
while the standby remains active. A full deployment
uses 3099 and 3097. Check active upstreams before reusing a slot. The API-only
handoff bridge uses 3096 so it cannot occupy the full deployment's API port.

## Deploy

On a host with the required environment and certificate mounts configured:

```sh
docker compose up -d --build
docker exec openresty openresty -t
curl -I https://hanasand.com
curl -fsS https://identity.hanasand.com/ready
```

The container reads TLS certificates from `/etc/letsencrypt`. Set `LETSENCRYPT_HOST_DIR` and `CERTBOT_CREDENTIALS_HOST_DIR` in `.env` when certificates or DNS credentials live elsewhere. OVH deployments use `docker-compose.ovh.yml` to relay traffic through the encrypted tunnel at `127.0.0.1:18443`.

## Customer HTTPS domains

Start the isolated certificate service with `docker compose -f compose.domains.yml up -d --build application-domains`.
The service listens only on loopback port 24445. It reads the same authenticated inventory as the stream router.
The gateway sends verified custom TLS names through its existing PROXY-header stripping listener.
The service uses ACME TLS-ALPN-01 and keeps keys in the application-certificates volume. Preserve that volume during upgrades.
Only direct DNS pointing at the gateway is supported. Use the Applications page to add the TXT proof and verify the domain.
An unavailable inventory closes access after 60 seconds. An unlisted SNI or a mismatched Host header cannot reach a guest.
To roll back, restore the previous stream route module and reload OpenResty before stopping the certificate service.
