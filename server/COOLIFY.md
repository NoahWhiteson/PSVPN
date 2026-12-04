# Deploy PSVPN on Coolify

Your deploy logs say **“Dockerfile or Docker Image based deployment”** — Coolify is **not** applying `docker-compose.yml` (`privileged`, `network_mode: host`). Fix that OR use Custom Docker Options below.

## Stale Docker cache (important)

Older `server/Dockerfile` versions **cloned git inside the image** with `SOURCE_COMMIT=main`, so BuildKit kept **CACHED** layers and shipped the wrong entrypoint/API.

Current Dockerfiles **only `COPY server/…` from the repo Coolify already checked out** — cache tracks real file content.

After each deploy, open **Runtime logs** and confirm:

```text
PSVPN image id (line 1 must match Coolify deployment commit):
  <full git sha>
```

and:

```text
psvpn-api listening on ... (commit <same sha>)
```

If line 1 is `unknown` or an old sha while Coolify shows a new commit:

1. **General** → **Build** → enable **Build without cache** / disable build cache (wording varies by Coolify version), redeploy.
2. **General** → **Build** → **Dockerfile location:** `server/Dockerfile`, base directory **`.`** (repo root, not `server/`).
3. **Build arguments** (add if missing):
   - `SOURCE_COMMIT` = `${{ commitSha }}` or `${CI_COMMIT_SHA}` — use Coolify’s **commit hash** variable from the UI picker (not the literal string `main`).
4. Or use **Option C** (GHCR image built on GitHub Actions — no Coolify layer cache).

## Option A — Docker Compose (best for VPN)

1. **General** → **Build pipeline** → **Build strategy** → **Docker Compose**
2. Compose file: `docker-compose.yml` (repo root), base directory **empty**
3. Uses `server/Dockerfile` with `no_cache: true` in compose
4. Env: `PSVPN_ENDPOINT=72.61.3.42:51820`
5. Deploy

## Option C — Prebuilt GHCR image (no Coolify build cache)

After the GitHub Action runs on `main`:

1. **Build strategy** → **Docker Image**
2. Image: `ghcr.io/noahwhiteson/psvpn:latest` or `ghcr.io/noahwhiteson/psvpn:<sha>`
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

Redeploy. Build should run **`COPY server/cmd`** / **`go build`** (not a single **CACHED** `git clone` step). Runtime logs should include either:

- `WireGuard interface wg0 is up`, or  
- `Starting enrollment API only` (health still passes; enable options above for real VPN)

`RTNETLINK: Operation not permitted` = missing **Custom Docker Options** above.

## Firewall

- **UDP 51820** — WireGuard  
- **TCP 8443** — `http://YOUR_IP:8443/v1/enroll`

## App setup

**Runtime logs** (not Deployment logs): search `PSVPN setup JSON` or `PSVPN setup QR` — scan the ASCII QR or copy the JSON into the PSVPN app. Set `PSVPN_PUBLIC_API_URL=http://72.61.3.42:8443` if the QR shows the wrong API host.

WireGuard import: use the **tunnel** QR from PSVPN after **Connect**, not the server setup JSON QR.

## Host WireGuard fallback

```bash
curl -fsSL https://raw.githubusercontent.com/NoahWhiteson/PSVPN/main/server/scripts/install.sh | sudo bash
```

Env: `PSVPN_SKIP_WG_START=1` (API container only; still need caps for `wg set` unless API runs on host too).