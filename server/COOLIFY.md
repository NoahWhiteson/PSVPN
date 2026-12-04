# Deploy PSVPN on Coolify

WireGuard needs **NET_ADMIN** (create `wg0`). Without **privileged / host network**, you get:

`RTNETLINK answers: Operation not permitted`

## Required Coolify settings

1. **General** → Build pack: **Docker Compose** (not “Dockerfile” only).
2. **Compose file**: `docker-compose.yml` at repo root; **base directory** empty.
3. **Advanced** → turn **Privileged** ON for this resource.  
   If the toggle is missing, set **Custom Docker Options** to:
   ```text
   --privileged --network host --cap-add NET_ADMIN --cap-add SYS_MODULE --device /dev/net/tun
   ```
4. **Environment**: `PSVPN_ENDPOINT=72.61.3.42:51820` (your public IP:51820).

Then **Redeploy**. Runtime logs should show `WireGuard interface wg0 is up`, not `Operation not permitted`.

## Setup checklist

1. **New Resource** → server → **Docker Compose**
2. GitHub `NoahWhiteson/PSVPN`, branch `main`
3. Env: `PSVPN_ENDPOINT` (required); `PSVPN_ENROLL_TOKEN` optional
4. **Privileged** enabled (see above)
5. Deploy

## Firewall

- **UDP 51820** — WireGuard  
- **TCP 8443** — enrollment API (`http://YOUR_IP:8443`)

## After deploy

1. **Runtime logs** → `PSVPN enrollment token`
2. iOS **Settings** → `http://YOUR_IP:8443` + token → **Connect**

## Fallback: WireGuard on the host

If Coolify will not run privileged containers:

```bash
# on the VPS (SSH)
curl -fsSL https://raw.githubusercontent.com/NoahWhiteson/PSVPN/main/server/scripts/install.sh | sudo bash
```

In Coolify env add: `PSVPN_SKIP_WG_START=1` (container API only; host runs `wg0`). You still need **NET_ADMIN** on the container for `wg set` peer updates, or run the API on the host too.

## Troubleshooting

| Symptom | Fix |
|--------|-----|
| `Operation not permitted` / `wg-quick failed` | Enable **Privileged** + host network |
| `enroll` returns 503 wireguard not running | Same — WG never came up |
| Health OK but no VPN | Open UDP 51820 on firewall |
| Build `server/server` missing | Base dir = repo root |
| Stale Docker cache | `no_cache: true` is in compose (redeploy pulls new commit) |

Volume `psvpn-data` → `/data` (keys, peers, token).