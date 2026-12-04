# Deploy PSVPN on Coolify

Your deploy logs say **“Dockerfile or Docker Image based deployment”** — Coolify is **not** applying `docker-compose.yml` (`privileged`, `network_mode: host`). Fix that OR use Custom Docker Options below.

## Option A — Docker Compose (best for VPN)

1. **General** → **Build pipeline** → **Build strategy** → **Docker Compose**
2. Compose file: `docker-compose.yml` (repo root), base directory **empty**
3. Env: `PSVPN_ENDPOINT=72.61.3.42:51820`
4. Deploy

## Option C — Prebuilt GHCR image (no Coolify build cache)

After the GitHub Action runs on `main`:

1. **Build strategy** → **Docker Image**
2. Image: `ghcr.io/noahwhiteson/psvpn:latest`
3. Same **Custom Docker Options** and `PSVPN_ENDPOINT` as below
4. Deploy

## Option B — Dockerfile (what you have now)

Coolify **does not** apply `--network host` via Custom Docker Options. You **must** add capabilities:

**General → Custom Docker Options** (exactly):

```text
--privileged --cap-add NET_ADMIN --cap-add SYS_MODULE --device /dev/net/tun
```

**General → Ports Exposes:** `8443`

**Environment:** `PSVPN_ENDPOINT=72.61.3.42:51820`

Redeploy. Build should take **~1 minute** (not ~2 seconds). Runtime logs should include either:

- `WireGuard interface wg0 is up`, or  
- `Starting enrollment API only` (health still passes; enable options above for real VPN)

`RTNETLINK: Operation not permitted` = missing **Custom Docker Options** above.

## Firewall

- **UDP 51820** — WireGuard  
- **TCP 8443** — `http://YOUR_IP:8443/v1/enroll`

## App setup

**Runtime logs** (not Deployment logs): search `PSVPN setup JSON` or `PSVPN setup QR` — scan the ASCII QR or copy the JSON into the app. Set `PSVPN_PUBLIC_API_URL=http://72.61.3.42:8443` if the QR shows the wrong API host.

If the image build finishes in **~2s with all CACHED layers**, force rebuild: **Advanced → disable build cache** or bump deploy; `server/Dockerfile` now **COPY**s from the repo instead of cloning `main` inside the image (stale cache bug).

## Host WireGuard fallback

```bash
curl -fsSL https://raw.githubusercontent.com/NoahWhiteson/PSVPN/main/server/scripts/install.sh | sudo bash
```

Env: `PSVPN_SKIP_WG_START=1` (API container only; still need caps for `wg set` unless API runs on host too).