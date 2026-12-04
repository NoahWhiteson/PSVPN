# Deploy PSVPN on Coolify

WireGuard needs kernel networking, so this stack uses **host network** + **privileged** mode (same as most self-hosted VPN images).

## Setup

1. In Coolify: **New Resource** → your server → **Docker Compose**
2. Source: GitHub `NoahWhiteson/PSVPN`, branch `main`
3. **Base directory**: leave **empty** (repository root).  
   Do **not** set `server` — Coolify will look for `server/server` and the build fails.
4. **Docker Compose file**: `docker-compose.yml` (repo root)
5. **Advanced** → **Dockerfile Location**: leave default / empty, or set to `Dockerfile` at repo root.  
   If it says `server/Dockerfile`, clear it — Coolify builds with repo-root context and that path breaks `COPY`.
6. **Environment variables** (required):

   | Variable | Example |
   |----------|---------|
   | `PSVPN_ENDPOINT` | `72.61.3.42:51820` or `vpn.yourdomain.com:51820` |

   Optional: `PSVPN_ENROLL_TOKEN` (leave empty to auto-generate; read from container logs or `/data/enroll.token` on the volume).

7. Deploy.

Coolify injects `SOURCE_COMMIT` on deploy so the image builds that git revision (Dockerfile clones from GitHub when the build context is empty).

Local / SSH testing from repo root:

```bash
PSVPN_ENDPOINT=72.61.3.42:51820 docker compose up -d --build
```

(`server/docker-compose.yml` is for `cd server && docker compose` only.)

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

- **`lstat .../server/server: no such file`** — Base directory must be repo root; use root `docker-compose.yml`.
- **`COPY go.mod` / `entrypoint.sh: not found`** — Use root `Dockerfile`; remove `server/Dockerfile` from Coolify’s Dockerfile Location.
- **WAN interface wrong** — set `PSVPN_WAN_INTERFACE` to your outbound NIC (`ip route get 1.1.1.1`).
- **Module errors** — host must be Linux with WireGuard kernel module (`modprobe wireguard`). The compose file mounts `/lib/modules` read-only.
- **Health check fails** — confirm nothing else is using `8443` on the host.