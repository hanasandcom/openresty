# Hanasand OpenResty

Dockerized OpenResty reverse proxy for `hanasand.com` and related services.

The Docker build uses OpenResty 1.31.8.1 with the upstream Nginx source changes
from 1.31.8 to 1.31.9 applied to its bundled Nginx. OpenResty has not yet
released a build containing the November 2026 Nginx security fixes. The patch
at `nginx/patches/nginx-1.31.9-security.patch` is the diff between the official
Nginx 1.31.8 and 1.31.9 `src` trees, excluding `nginx.h` (whose version macros
are updated in the Dockerfile). The build pins the OpenResty tarball SHA-256 and
requires the patch to apply without fuzz. Replace this backport with an
official fixed OpenResty release once one is available; verify the bundled
Nginx version before removing it.

`identity.hanasand.com` serves Identity Next.js pages from the Identity web workers (`hanasand_identity_web`). Its `/api/*` and `/ready` paths route directly to the Fastify Identity workers (`hanasand_auth`); browser sign-in and app selection use this host and do not go through the Hanasand application API.

`ti.hanasand.com` serves the standalone Threat Intelligence web application and public API through the host reverse proxy at `127.0.0.1:18080`.

The Sandbox page at `/sandbox` is part of Hanasand's existing Next.js frontend and uses the normal site shell. OpenResty sends the main host to that frontend through its standard route. Browser data, streams, and WebSockets use the Browser API at `https://browsers.hanasand.com/api`, sign-in calls Identity directly at `identity.hanasand.com`, and Browser records stay in the Browser-owned database. The Browser subdomain serves only the API and redirects other website paths to the standard Hanasand UI.

The Scanner page calls the Scanner-owned API at `https://scanner.hanasand.com/api`. OpenResty preserves the `/api/` prefix when forwarding requests to loopback port `18200`; `/health` is also forwarded on the Scanner host, and other paths return 404. Scanner keeps its own API and database, separate from Hanasand's API.

Shared HTTP error responses use the template in `nginx/errors/` and its Lua renderer in `nginx/lua/`. Retryable errors show a live countdown and retry up to five times, after 5, 10, 20, 40, and 80 seconds. The retry count is stored in a short-lived cookie; it is not added to the page URL. The countdown uses elapsed time so it catches up when a paused tab resumes. Run `node --test tests/error-countdown.test.mjs` to check retry timing and limits.

The service uses host networking so the existing upstreams such as `localhost:3000`, `localhost:8080`, and `localhost:8501` keep the same meaning they had in the host-level OpenResty service. Its shared port 443 listener routes TLS by SNI, `SSH-` greetings to the VM SSH gateway, HTTP signaling to Name Pending, and Minecraft Java by the hostname in its handshake. VM services route to the selected guest port on the VM's private address. The API feed supplies VM identities and published service metadata; OpenResty keeps route maps in shared memory and updates mc-router through its loopback API. The VM guest does not need access to the route token, Docker networks, LXD socket, or Minecraft seed route file. The internal SSH relay consumes the PROXY header before forwarding the SSH stream to the gateway on port 22.

Git SSH also shares port 443. Clients wrap SSH in verified TLS with SNI
`git.hanasand.com` and ALPN `hanasand-git-ssh/1`; the stream listener terminates
that TLS on loopback and forwards SSH to Forgejo on `127.0.0.1:2222`. Raw SSH
on port 443 remains reserved for the VM gateway. A client can use this OpenSSH
entry, then keep ordinary `ssh://git@git.hanasand.com/...` remotes:

```sshconfig
Host git.hanasand.com
    User git
    Port 443
    HostKeyAlias forgejo-git-443
    ProxyCommand openssl s_client -quiet -connect %h:443 -servername %h -alpn hanasand-git-ssh/1 -verify_return_error -verify_hostname %h
```

Pin Forgejo's SSH host key under the `forgejo-git-443` alias after checking it
against `/data/ssh/ssh_host_ed25519_key.pub` in `git_ui`. The Git SSH key differs
from the host's VM gateway key.

VM names provide their public hostname (`<vm-name>.hanasand.com`). Owners can
also publish a typed service hostname (`<service-name>.hanasand.com`) in the
Hanasand VM details page. HTTP routes terminate TLS at the wildcard HTTPS
listener and proxy to the selected guest port; TLS routes use SNI to pass the
encrypted stream through; Minecraft Java routes use the handshake hostname.
The gateway checks each hostname against its route type before connecting to
the VM's private address. Existing numeric aliases such as
`8080-test3.hanasand.com` remain supported for legacy routes. Set the same
private `VM_PORT_ROUTE_TOKEN` in the Hanasand API and this repository's `.env`;
the gateway reads the route list from `127.0.0.1:8080` every five seconds.
Arbitrary plain TCP and UDP services cannot be selected by hostname alone.

The route dictionaries are sized for the previously observed 71-VM inventory
at the product limit of 1,000 published services per VM. With 40-character
service names, the stream map is budgeted at about 256 bytes per route
(17.4 MiB for 71,000 routes); the HTTP map stores two entries per HTTP route
and is budgeted at about 512 bytes per route (34.7 MiB). The configured 32 MiB
stream and 64 MiB HTTP dictionaries leave room for slab metadata and growth.
These are host-wide upper planning figures, not a claim that 71,000 services
are currently configured. Route refreshes use non-evicting writes. If a write
fails, OpenResty logs the failure, attempts to roll back keys changed by that
snapshot, and skips stale-key cleanup. Rollback is best-effort and can also
fail, so the active map may be partially updated until a later successful
five-second refresh.

## Deploy

```sh
docker compose up -d --build
docker exec openresty openresty -t
curl -I https://hanasand.com
curl -fsS https://identity.hanasand.com/ready
```

TLS certificates are read from `/etc/letsencrypt` in the container.
On a host that keeps certificates outside this checkout, set
`LETSENCRYPT_HOST_DIR` and `CERTBOT_CREDENTIALS_HOST_DIR` in the checkout's
`.env` so the container mounts the existing certificate archive and DNS
credential directory. For example, OVH uses `/etc/letsencrypt` for both.
OVH also sets `COMPOSE_FILE=docker-compose.yml:docker-compose.ovh.yml`; the
override uses `nginx-ovh.conf` to relay HTTP(S) to the existing encrypted
`127.0.0.1:18443` tunnel. The upstream TLS certificate is verified against
the requested hostname. OVH has no local application frontend or API ports.

Requests sent directly to `128.39.142.218` redirect to the canonical Hanasand URL
while preserving the path and query. HTTPS uses a separate Let's Encrypt IP
certificate because the domain certificate does not identify the numeric address.
Requests to `hanasand.com/status` and its subpaths redirect to
`status.hanasand.com`; the `/status` prefix is stripped and query strings are
preserved. The standalone monitoring application serves the destination.
IP certificates use the `shortlived` profile and expire after six days. Inspur's
certificate renewal job runs twice daily for the IP certificate and both domain
certificates. It reloads OpenResty after a successful renewal and copies domain
certificates to OVH. OVH runs the same domain renewal job at different times and
copies successful renewals back to Inspur. See the operations repository's
`scripts/certificates/README.md` for the commands and private host configuration.
The HTTP-01 challenge path remains available on port 80 on both hosts.

To issue or replace the IP certificate from the OpenResty container, use:

```sh
docker exec openresty certbot certonly --preferred-profile shortlived \
  --webroot --webroot-path /etc/letsencrypt \
  --ip-address 128.39.142.218
```

The renewal configuration created by Certbot is picked up by the operations
repository's `cert-sync.py` job for `128.39.142.218`.
