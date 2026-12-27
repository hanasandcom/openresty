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
Adjacent free blocks are grouped. For example, 3100–3199 is one free block.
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
| 3000–3099 | Website | 3000 main, 3001–3098 frontend releases, 3099 full release candidate |
| 3100–3199 | **Free** | 1 block |
| 3200–3299 | Website staging | 3280 frontend, 3282 API |
| 3300–3399 | VM staging | 3388 frontend, 3390 console |
| 3400–3499 | TURN | 3478 |
| 3500–4099 | **Free** | 6 blocks |
| 4100–4199 | Mail ManageSieve | 4191 |
| 4200–4999 | **Free** | 8 blocks |
| 5000–5099 | Minecraft backends | 5000 Cobbleverse, 5001 Create. Keep the existing 67.hanasand.com route on 5000. |
| 5100–5299 | **Free** | 2 blocks |
| 5300–5399 | TURN over TLS | 5348 |
| 5400–6899 | **Free** | 15 blocks |
| 6900–6999 | Name Pending website | 6969 |
| 7000–7999 | **Free** | 10 blocks |
| 8000–8099 | Hanasand API | 8080 direct, 8082 main, 8083 candidate or handoff bridge |
| 8100–8199 | Name Pending game server | 8100 |
| 8200–8299 | **Free** | 1 block |
| 8300–8399 | Staging and development reservations | 8300–8302 Speedrun, 8388–8389 VM staging |
| 8400–8499 | OpenResty ingress | 8443 HTTPS, 8444 HTTP |
| 8500–8599 | Website PostgreSQL | 8503 |
| 8600–8699 | IDK | 8600 UI, 8601 API (configured, no active listener observed) |
| 8700–9899 | **Free** | 12 blocks |
| 9900–9999 | Logs | 9900–9903 APIs, 9904–9905 workers |
| 10000–10099 | Mail | 10010 UI, 10021 UI candidate, 10081 Stalwart, 10085–10086 API |
| 10100–10999 | **Free** | 9 blocks |
| 11000–11099 | Fastify sandbox | 11001 API |
| 11100–11499 | **Free** | 4 blocks |
| 11500–11599 | Sandbox PostgreSQL | 11543 |
| 11600–12099 | **Free** | 5 blocks |
| 12100–12199 | Status | 12180 production, 12181 staging |
| 12200–13099 | **Free** | 9 blocks |
| 13100–13199 | Identity | 13183–13184 API, 13190–13191 web |
| 13200–14099 | **Free** | 9 blocks |
| 14100–14199 | Browser API | 14185 |
| 14200–14999 | **Free** | 8 blocks |
| 15000–15099 | Forgejo HTTP | 15000 |
| 15100–15399 | **Free** | 3 blocks |
| 15400–15499 | Forgejo PostgreSQL | 15432, 15433 standby tunnel |
| 15500–16499 | **Free** | 10 blocks |
| 16500–16599 | CDN | 16501 HTTP, 16502 PostgreSQL, 16551 staging |
| 16600–17199 | **Free** | 6 blocks |
| 17200–17299 | Internal | 17200 |
| 17300–17999 | **Free** | 7 blocks |
| 18000–18099 | Inference servers | 18081–18088 model lanes |
| 18100–18199 | AI model clients | 18182 production, 18183 staging |
| 18200–18299 | **Free** | 1 block |
| 18300–18399 | GeoIP | 18300 |
| 18400–18499 | OVH proxy tunnel | 18422 SSH, 18443 HTTPS |
| 18500–18599 | PgBouncer | 18505 |
| 18600–18699 | Threat Intelligence API | 18680 |
| 18700–18799 | TI scraper | 18797 |
| 18800–18899 | Parser | 18881 |
| 18900–19099 | **Free** | 2 blocks |
| 19100–19199 | AI API | 19182. Exclude Minecraft Bedrock’s fixed TCP and UDP port 19132. |
| 19200–19299 | Mail relay health | 19261 Inspur, 19262 OVH |
| 19300–19399 | Greenbone management | 19392 |
| 19400–19499 | Greenbone HTTPS | 19443 |
| 19500–19899 | **Free** | 4 blocks |
| 19900–19999 | Host monitoring tunnel | 19901, 19911 |
| 20000–20099 | **Free** | 1 block |
| 20100–20199 | Support | 20181 |
| 20200–21199 | **Free** | 10 blocks |
| 21200–21299 | Scanner | 21200 |
| 21300–22399 | **Free** | 11 blocks |
| 22400–22499 | OpenResty SSH and Git over TLS | 22443, 22444 |
| 22500–23099 | **Free** | 6 blocks |
| 23100–23199 | Game API | 23180 |
| 23200–24399 | **Free** | 12 blocks |
| 24400–24499 | OpenResty VM TLS | 24444 |
| 24500–25499 | **Free** | 10 blocks |
| 25500–25599 | Minecraft routing | 25565–25567 |
| 25600–27999 | **Free** | 24 blocks |
| 28000–28099 | Logs staging API | 28090 |
| 28100–28899 | **Free** | 8 blocks |
| 28900–28999 | Logs staging worker | 28999 |

The website uses 3000 for normal traffic. A frontend release selects an available port
from 3001–3098. The optional frontend-live profile defaults to 3098. A full release requires
3099 and 8083. An API handoff bridge can still be serving live traffic on 8083, so check
the active upstreams before a full release. A healthy bridge must finish its handoff first.

## Deploy

On a host with the required environment and certificate mounts configured:

```sh
docker compose up -d --build
docker exec openresty openresty -t
curl -I https://hanasand.com
curl -fsS https://identity.hanasand.com/ready
```

The container reads TLS certificates from `/etc/letsencrypt`. Set `LETSENCRYPT_HOST_DIR` and `CERTBOT_CREDENTIALS_HOST_DIR` in `.env` when certificates or DNS credentials live elsewhere. OVH deployments use `docker-compose.ovh.yml` to relay traffic through the encrypted tunnel at `127.0.0.1:18443`.
