# PSVPN

Self-hosted WireGuard VPN — no ads, your 5TB server.

## Server

**Coolify / Docker:** root `docker-compose.yml` — [server/COOLIFY.md](server/COOLIFY.md) (base dir = repo root)

**Bare metal Ubuntu:**

```bash
curl -fsSL https://raw.githubusercontent.com/NoahWhiteson/PSVPN/main/server/scripts/install.sh | sudo bash
```

Details: [server/README.md](server/README.md)

Open **UDP 51820** (WireGuard) and **TCP 8443** (enrollment API) on your firewall.

## iOS app

**Personal (free) Apple team:** in-app VPN tunnel is not allowed. Default build uses `PSVPN.entitlements` (App Group only). Tap **Connect** → enroll → QR/share config → import in the official **WireGuard** app (free on App Store). Toggle VPN there.

**Paid Apple Developer Program ($99/yr) — true one-tap in PSVPN:**

1. **Build Settings** → Swift Active Compilation Conditions → add `PSVPN_BUILTIN_TUNNEL`
2. **Signing** → entitlements file → `PSVPN-BuiltinTunnel.entitlements`
3. Add **WireGuardKit** SPM + **PSVPNTunnel** packet-tunnel target (`PSVPNTunnel/`, bundle `com.noahwhiteson.PSVPN.tunnel`, `PSVPNTunnel.entitlements`)

Run on a **physical device**. **Settings** → `http://YOUR_SERVER:8443` + enrollment token → **Connect**.