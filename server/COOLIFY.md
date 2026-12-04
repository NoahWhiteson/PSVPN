# Deploy PSVPN on Coolify

WireGuard needs kernel networking, so this stack uses **host network** + **privileged** mode (same as most self-hosted VPN images).

## Setup

1. In Coolify: **New Resource** → your server → **Docker Compose**
2. Source: GitHub `NoahWhiteson/PSVPN`, branch `main`
3. **Base directory**: `server`
4. **Docker Compose file**: `docker-compose.yml`
5. **Environment variables** (required):

   | Variable | Example |
   |----------|---------|
   | `PSVPN_ENDPOINT` | `72.61.3.42:51820` or `vpn.yourdomain.com:51820` |

   Optional: `PSVPN_ENROLL_TOKEN` (leave empty to auto-generate; read from container logs or `/data/enroll.token` on the volume).

6. Deploy.

## Firewall (on the VPS / Coolify host)

- **UDP 51820** — WireGuard
- **TCP 8443** — enrollment API (`http://YOUR_IP:8443/v1/enroll`)

Coolify’s proxy (Traefik) does **not** front UDP 51820; host networking exposes these ports on the machine directly.

## After deploy

1. Open container **Logs** — copy the line `PSVPN enrollment token`.
2. In the iOS app **Settings**:
   - Server URL: `http://YOUR_IP:8443` (or your DNS)
   - Paste the enrollment token
3. Tap **Connect**.

## Persisted data

Volume `psvpn-data` → `/data`:

- WireGuard keys + `wg0.conf`
- `peers.json`
- `enroll.token` (if token was auto-generated)

## Troubleshooting

- **WAN interface wrong** — set `PSVPN_WAN_INTERFACE` to your outbound NIC (`ip route get 1.1.1.1`).
- **Module errors** — host must be Linux with WireGuard kernel module (`modprobe wireguard`). The compose file mounts `/lib/modules` read-only.
- **Health check fails** — confirm nothing else is using `8443` on the host.