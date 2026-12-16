# Bodega's relay

A room's players find each other through a relay: it passes their addresses for hole punching,
and carries their traffic when no direct path works (Starlink's CGNAT, some mobile networks). The
traffic is QUIC, encrypted end to end: the relay sees addresses and encrypted bytes only.

Bodega's builds use n0's public relay until this one exists. n0 allows its relays for development
only, so the release waits for it (`lanRelay` in `packages/engine/lib/lan.dart`).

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
- To try it first, on one computer: write the URL in `<Bodega's data folder>/lan/relay`, or run
  `bodega lan open --relay https://relay.example.org./`. Members take the relay from the code, so
  only whoever opens the room needs it.
