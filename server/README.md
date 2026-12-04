# PSVPN server (Ubuntu)

WireGuard + a small enrollment API. Phones register their public key once; the server adds a peer and returns tunnel settings.

## Docker / Coolify (recommended)

```bash
cd server
cp .env.example .env   # set PSVPN_ENDPOINT
docker compose up -d --build
docker compose logs -f
```

Coolify step-by-step: [COOLIFY.md](COOLIFY.md)

## One-shot install on Ubuntu (bare metal)

```bash
curl -fsSL https://raw.githubusercontent.com/NoahWhiteson/PSVPN/main/server/scripts/install.sh | sudo bash
```

Or clone and run locally:

```bash
sudo bash server/scripts/install.sh
```

Optional env vars:

- `PSVPN_PUBLIC_ENDPOINT` — e.g. `vpn.example.com:51820` (auto-detected if unset)
- `PSVPN_WAN_INTERFACE` — outbound NIC for NAT (auto-detected)

After install, copy the **enrollment token** from `/etc/psvpn/env` into the iOS app (Settings).

## API

- `GET /health` — liveness
- `POST /v1/enroll` — header `Authorization: Bearer <PSVPN_ENROLL_TOKEN>`

```json
{ "public_key": "<client WireGuard public key>", "device_name": "iPhone" }
```

Response:

```json
{
  "client_address": "10.66.66.5/32",
  "server_public_key": "...",
  "endpoint": "203.0.113.10:51820",
  "dns": ["1.1.1.1", "1.0.0.1"],
  "allowed_ips": "0.0.0.0/0,::/0"
}
```

## Manual build

```bash
cd server
go build -o psvpn-api ./cmd/psvpn-api
```

Environment: see `internal/config/config.go`.