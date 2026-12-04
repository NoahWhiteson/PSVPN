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

## iOS app (one tap)

1. Open `PSVPN.xcodeproj` in Xcode.
2. **File → Add Package Dependencies** → `https://github.com/WireGuard/wireguard-apple` → add **WireGuardKit** to both **PSVPN** and **PSVPNTunnel** targets.
3. **File → New → Target → Network Extension → Packet Tunnel Provider**, name it **PSVPNTunnel**, bundle ID `com.noahwhiteson.PSVPN.tunnel`. Delete the generated Swift file and add `PSVPNTunnel/PacketTunnelProvider.swift` and `PSVPNTunnel/PSVPNConstants.swift` to the target. Set Info.plist to `PSVPNTunnel/Info.plist`.
4. Signing: enable **Network Extensions** and **App Groups** (`group.com.noahwhiteson.PSVPN`) on app + extension. Use `PSVPN.entitlements` and `PSVPNTunnel.entitlements`.
5. Set app bundle ID to `com.noahwhiteson.PSVPN`.
6. Run on a device (VPN does not work in Simulator). In **Settings**, enter `https://YOUR_SERVER:8443` and the enrollment token from `/etc/psvpn/env`.
7. Tap **Connect**.

Apple requires a paid Developer account to enable the Network Extension capability.