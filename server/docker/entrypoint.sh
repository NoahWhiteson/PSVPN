#!/usr/bin/env bash
set -euo pipefail

DATA_DIR="${PSVPN_DATA_DIR:-/data}"
WG_DIR="${DATA_DIR}/wireguard"
WG_IF="${PSVPN_WG_INTERFACE:-wg0}"
WG_CONF="${PSVPN_WG_CONFIG:-${WG_DIR}/wg0.conf}"
PEERS_DB="${PSVPN_PEERS_DB:-${DATA_DIR}/peers.json}"
LISTEN_ADDR="${PSVPN_LISTEN:-:8443}"
ENDPOINT="${PSVPN_ENDPOINT:-}"
ENROLL_TOKEN="${PSVPN_ENROLL_TOKEN:-}"
WAN_IF="${PSVPN_WAN_INTERFACE:-}"

if [[ -f /etc/psvpn-image-id ]]; then
  echo "PSVPN image id (line 1 must match Coolify deployment commit):"
  sed 's/^/  /' /etc/psvpn-image-id
fi

mkdir -p "${WG_DIR}" "$(dirname "${PEERS_DB}")" /etc/wireguard
chmod 700 "${WG_DIR}"

sysctl -w net.ipv4.ip_forward=1 >/dev/null 2>&1 || true
sysctl -w net.ipv4.conf.all.src_valid_mark=1 >/dev/null 2>&1 || true

if [[ -z "${WAN_IF}" ]]; then
  WAN_IF="$(ip route get 1.1.1.1 2>/dev/null | awk '{for (i=1;i<=NF;i++) if ($i=="dev") {print $(i+1); exit}}')"
fi
WAN_IF="${WAN_IF:-eth0}"

umask 077
if [[ ! -f "${WG_DIR}/server.key" ]]; then
  wg genkey | tee "${WG_DIR}/server.key" | wg pubkey >"${WG_DIR}/server.pub"
fi
SERVER_PRIV="$(<"${WG_DIR}/server.key")"
SERVER_PUB="$(<"${WG_DIR}/server.pub")"

if [[ -z "${ENROLL_TOKEN}" ]]; then
  if [[ -f "${DATA_DIR}/enroll.token" ]]; then
    ENROLL_TOKEN="$(<"${DATA_DIR}/enroll.token")"
  else
    ENROLL_TOKEN="$(openssl rand -hex 24)"
    echo -n "${ENROLL_TOKEN}" >"${DATA_DIR}/enroll.token"
    chmod 600 "${DATA_DIR}/enroll.token"
    echo "PSVPN enrollment token (save for the app): ${ENROLL_TOKEN}"
  fi
fi

if [[ -z "${ENDPOINT}" ]]; then
  echo "PSVPN_ENDPOINT is required (e.g. vpn.example.com:51820 or 72.61.3.42:51820)"
  exit 1
fi

if [[ ! -f "${WG_CONF}" ]]; then
  cat >"${WG_CONF}" <<EOF
[Interface]
Address = 10.66.66.1/24
ListenPort = 51820
PrivateKey = ${SERVER_PRIV}
PostUp = iptables -A FORWARD -i %i -j ACCEPT; iptables -A FORWARD -o %i -j ACCEPT; iptables -t nat -A POSTROUTING -o ${WAN_IF} -j MASQUERADE
PostDown = iptables -D FORWARD -i %i -j ACCEPT; iptables -D FORWARD -o %i -j ACCEPT; iptables -t nat -D POSTROUTING -o ${WAN_IF} -j MASQUERADE

EOF
  chmod 600 "${WG_CONF}"
fi

# wg-quick defaults to /etc/wireguard/<iface>.conf — keep symlink in sync
ln -sf "${WG_CONF}" "/etc/wireguard/${WG_IF}.conf"

start_wireguard() {
  modprobe wireguard 2>/dev/null || true
  wg-quick down "${WG_CONF}" 2>/dev/null || wg-quick down "${WG_IF}" 2>/dev/null || true
  wg-quick up "${WG_CONF}"
}

if [[ "${PSVPN_SKIP_WG_START:-}" == "1" ]]; then
  echo "PSVPN_SKIP_WG_START=1 — assuming WireGuard is already up on the host"
elif start_wireguard; then
  echo "WireGuard interface ${WG_IF} is up"
else
  echo "========================================"
  echo "WireGuard could not start inside the container."
  echo "Coolify: Advanced → enable Privileged mode + host network."
  echo "Custom Docker Options (if needed):"
  echo "  --privileged --network host --cap-add NET_ADMIN --device /dev/net/tun"
  echo "Or on the VPS host: bash server/scripts/install.sh then set PSVPN_SKIP_WG_START=1"
  echo "Starting enrollment API only (VPN enroll will fail until WireGuard works)."
  echo "========================================"
  export PSVPN_WG_DISABLED=1
fi

export PSVPN_ENROLL_TOKEN="${ENROLL_TOKEN}"
export PSVPN_ENDPOINT="${ENDPOINT}"
export PSVPN_LISTEN="${LISTEN_ADDR}"
export PSVPN_WG_INTERFACE="${WG_IF}"
export PSVPN_WG_CONFIG="${WG_CONF}"
export PSVPN_PEERS_DB="${PEERS_DB}"

if [[ -f /usr/local/lib/psvpn/print-setup-qr.sh ]]; then
  # shellcheck source=/dev/null
  source /usr/local/lib/psvpn/print-setup-qr.sh
  print_setup_qr
else
  HOST="${ENDPOINT%%:*}"
  API="${PSVPN_PUBLIC_API_URL:-http://${HOST}:8443}"
  PAYLOAD=$(printf '{"v":1,"api":"%s","token":"%s"}' "${API}" "${ENROLL_TOKEN}")
  echo "============== PSVPN setup QR =============="
  echo "${PAYLOAD}"
  if command -v qrencode >/dev/null 2>&1; then
    qrencode -t ANSIUTF8 "${PAYLOAD}" || true
  fi
  echo "============================================"
fi

echo "PSVPN WireGuard public key: ${SERVER_PUB}"
echo "PSVPN endpoint: ${ENDPOINT}"
echo "PSVPN API listening on ${LISTEN_ADDR}"

trap 'wg-quick down "${WG_CONF}" 2>/dev/null || true; exit 0' SIGTERM SIGINT

exec psvpn-api