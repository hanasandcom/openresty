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

## Deploy

On a host with the required environment and certificate mounts configured:

```sh
docker compose up -d --build
docker exec openresty openresty -t
curl -I https://hanasand.com
curl -fsS https://identity.hanasand.com/ready
```

The container reads TLS certificates from `/etc/letsencrypt`. Set `LETSENCRYPT_HOST_DIR` and `CERTBOT_CREDENTIALS_HOST_DIR` in `.env` when certificates or DNS credentials live elsewhere. OVH deployments use `docker-compose.ovh.yml` to relay traffic through the encrypted tunnel at `127.0.0.1:18443`.
