# Bodega's relay

A room's players find each other through a relay: it passes their addresses for hole punching,
and carries their traffic when no direct path works (Starlink's CGNAT, some mobile networks). The
traffic is QUIC, encrypted end to end: the relay sees addresses and encrypted bytes only.

Bodega's relay is `https://bodega-relay.duckdns.org./` (`lanRelay` in
`packages/engine/lib/lan.dart`) from 1.22.1. Bodega 1.22.0 used n0's public relay, which n0
recommends for development and hobby use only. A member uses the relay in the room's code, so
players on either version still join each other's rooms.

It runs on a server that also runs Dokploy, set up as in "Beside Dokploy" below.

## The server

- A small Linux server (1 vCPU, 1 GB RAM is plenty for rooms of 8) with a public IPv4 address.
- A domain name pointing at it, such as `relay.example.org`.
- Before choosing a provider, check that players in Cuba reach it: some providers block Cuban
  addresses. Ask a friend on ETECSA to join a room through it before paying for a year.

Open these ports:

| Port | Protocol | For |
|---|---|---|
| 80 | TCP | Let's Encrypt's challenge, and the captive portal check |
| 443 | TCP | The relay (HTTPS and WebSocket) |
| 7842 | UDP | QUIC address discovery (iroh-relay 1.7.0's `DEFAULT_RELAY_QUIC_PORT`) |

## Install

Use the same iroh version as the helper (`lan/Cargo.toml`), 1.7.0 today:

```
sudo apt-get install -y build-essential
curl https://sh.rustup.rs -sSf | sh
cargo install iroh-relay --version 1.7.0 --features server --locked
sudo install -m 755 ~/.cargo/bin/iroh-relay /usr/local/bin/iroh-relay
sudo useradd --system --home /var/lib/iroh-relay --create-home iroh-relay
```

`/etc/iroh-relay.toml`:

```toml
enable_relay = true
http_bind_addr = "[::]:80"
enable_quic_addr_discovery = true

[tls]
hostname = "relay.example.org"
cert_mode = "LetsEncrypt"
prod_tls = true
contact = "you@example.org"
cert_dir = "/var/lib/iroh-relay/certs"
```

`/etc/systemd/system/iroh-relay.service`:

```ini
[Unit]
Description=iroh relay for Bodega's rooms
After=network-online.target
Wants=network-online.target

[Service]
User=iroh-relay
ExecStart=/usr/local/bin/iroh-relay --config-path /etc/iroh-relay.toml
AmbientCapabilities=CAP_NET_BIND_SERVICE
Restart=always

[Install]
WantedBy=multi-user.target
```

```
sudo systemctl daemon-reload
sudo systemctl enable --now iroh-relay
curl -I https://relay.example.org/      # answers once the certificate is issued
```

## Point Bodega at it

- For a release: set `lanRelay` in `packages/engine/lib/lan.dart` to `https://relay.example.org./`.
- Check it from the repository: `cd lan && BODEGA_TEST_RELAY=https://relay.example.org./ cargo
  test -- --ignored the_mtu_fits_a_relayed_datagram` passes datagrams through it.
- To try it first, on one computer: write the URL in `<Bodega's data folder>/lan/relay`, or run
  `bodega lan open --relay https://relay.example.org./`. Members take the relay from the code, so
  only whoever opens the room needs it.

## Beside Dokploy

How Bodega's own relay runs, on a server where Dokploy's Traefik already owns ports 80 and 443.
Traefik passes the relay's name through untouched, so the relay keeps its own Let's Encrypt
certificate (TLS-ALPN-01 through the passthrough), and Dokploy's apps and certificates are not
touched. Its HTTP and HTTPS ports listen only on `docker_gwbridge`'s address, which Traefik's
container reaches; QUIC address discovery listens publicly.

- Build as in Install, in a scratch folder, then remove what the build added. iroh-relay 1.7.0
  needs a `contact` for Let's Encrypt.
- `/etc/iroh-relay.toml`:

  ```toml
  enable_relay = true
  enable_metrics = false
  enable_quic_addr_discovery = true
  http_bind_addr = "172.18.0.1:3340"
  # The URL clients dial: without it, iroh-relay derives one with port 3443 and the
  # handshake of relay protocol v3 does not match.
  relay_urls = ["https://relay.example.org/"]

  [tls]
  hostname = "relay.example.org"
  https_bind_addr = "172.18.0.1:3443"
  quic_bind_addr = "[::]:7842"
  cert_mode = "LetsEncrypt"
  prod_tls = true
  contact = "you@example.org"
  cert_dir = "/var/lib/iroh-relay/certs"
  ```

- The service as in Install, with `After=network-online.target docker.service` (Docker creates
  `docker_gwbridge`), without `AmbientCapabilities`, and with `ProtectSystem=strict`,
  `ReadWritePaths=/var/lib/iroh-relay`. Add `StartLimitIntervalSec=0` to `[Unit]`: at boot the
  relay may start before `docker_gwbridge` exists, fail to bind and be retried, and systemd
  must not give up.
- A relay that hangs without exiting is not restarted by `Restart=always`, so a timer checks it
  every minute. `/etc/systemd/system/iroh-relay-check.service`:

  ```ini
  [Service]
  Type=oneshot
  ExecStart=/bin/sh -c "systemctl is-active -q iroh-relay || exit 0; curl -fsS -m 10 -o /dev/null http://172.18.0.1:3340/generate_204 || curl -fsS -m 10 -o /dev/null http://172.18.0.1:3340/generate_204 || systemctl restart iroh-relay"
  ```

  and `iroh-relay-check.timer`, enabled with `systemctl enable --now iroh-relay-check.timer`:

  ```ini
  [Timer]
  OnBootSec=3min
  OnUnitActiveSec=1min

  [Install]
  WantedBy=timers.target
  ```
- `/etc/dokploy/traefik/dynamic/bodega-relay.yml`, which Traefik's file provider picks up:

  ```yaml
  tcp:
    routers:
      bodega-relay:
        entryPoints: [websecure]
        rule: "HostSNI(`relay.example.org`)"
        service: bodega-relay
        tls:
          passthrough: true
    services:
      bodega-relay:
        loadBalancer:
          servers:
            - address: "172.18.0.1:3443"
  http:
    routers:
      bodega-relay-http:
        entryPoints: [web]
        rule: "Host(`relay.example.org`)"
        service: bodega-relay-http
    services:
      bodega-relay-http:
        loadBalancer:
          servers:
            - url: "http://172.18.0.1:3340"
  ```

- With a firewall that drops what it does not allow, as `ufw` does, open 7842/udp, and let
  Traefik's container reach the relay: to the host, its traffic comes in on `docker_gwbridge`,
  and without this rule `relay.example.org` stops answering while Dokploy's apps still do.

  ```sh
  ufw allow in on docker_gwbridge from 172.18.0.0/16 to 172.18.0.1 port 3340,3443 proto tcp
  ufw allow 7842/udp
  ```
