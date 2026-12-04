#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo bash install.sh"
  exit 1
fi

REPO_URL="${PSVPN_REPO_URL:-https://github.com/NoahWhiteson/PSVPN.git}"
INSTALL_DIR="${PSVPN_INSTALL_DIR:-/opt/psvpn}"
WG_CONF="/etc/wireguard/wg0.conf"
WG_IF="wg0"
PUBLIC_ENDPOINT="${PSVPN_PUBLIC_ENDPOINT:-}"

detect_wan() {
  ip route get 1.1.1.1 2>/dev/null | awk '{for (i=1;i<=NF;i++) if ($i=="dev") {print $(i+1); exit}}'
}

WAN_IF="${PSVPN_WAN_INTERFACE:-$(detect_wan)}"
if [[ -z "${WAN_IF}" ]]; then
  echo "Could not detect WAN interface. Set PSVPN_WAN_INTERFACE=eth0"
  exit 1
fi

echo "==> Installing packages"
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y wireguard wireguard-tools iptables curl git ca-certificates qrencode

echo "==> Server keys"
umask 077
mkdir -p /etc/wireguard /var/lib/psvpn
if [[ ! -f /etc/wireguard/server.key ]]; then
  wg genkey | tee /etc/wireguard/server.key | wg pubkey > /etc/wireguard/server.pub
fi
SERVER_PRIV="$(cat /etc/wireguard/server.key)"
SERVER_PUB="$(cat /etc/wireguard/server.pub)"

if [[ -z "${PUBLIC_ENDPOINT}" ]]; then
  PUBLIC_IP="$(curl -4 -s --max-time 5 https://ifconfig.me || true)"
  if [[ -z "${PUBLIC_IP}" ]]; then
    read -r -p "Enter your server's public IP or DNS name: " PUBLIC_IP
  fi
  PUBLIC_ENDPOINT="${PUBLIC_IP}:51820"
fi

if [[ ! -f "${WG_CONF}" ]]; then
  cat >"${WG_CONF}" <<EOF
[Interface]
Address = 10.66.66.1/24
ListenPort = 51820
PrivateKey = ${SERVER_PRIV}
PostUp = iptables -A FORWARD -i %i -j ACCEPT; iptables -t nat -A POSTROUTING -o ${WAN_IF} -j MASQUERADE
PostDown = iptables -D FORWARD -i %i -j ACCEPT; iptables -t nat -D POSTROUTING -o ${WAN_IF} -j MASQUERADE

EOF
  chmod 600 "${WG_CONF}"
fi

sysctl -w net.ipv4.ip_forward=1
grep -q '^net.ipv4.ip_forward=1' /etc/sysctl.conf 2>/dev/null || echo 'net.ipv4.ip_forward=1' >>/etc/sysctl.conf

systemctl enable "wg-quick@${WG_IF}"
systemctl restart "wg-quick@${WG_IF}"

echo "==> Building psvpn-api"
if ! command -v go >/dev/null 2>&1; then
  apt-get install -y golang-go
fi

mkdir -p "${INSTALL_DIR}"
if [[ -d "${INSTALL_DIR}/.git" ]]; then
  git -C "${INSTALL_DIR}" pull --ff-only || true
else
  git clone --depth 1 "${REPO_URL}" "${INSTALL_DIR}"
fi

(cd "${INSTALL_DIR}/server" && go build -o /usr/local/bin/psvpn-api ./cmd/psvpn-api)

mkdir -p /etc/psvpn
if [[ ! -f /etc/psvpn/env ]]; then
  ENROLL_TOKEN="$(openssl rand -hex 24)"
  cat >/etc/psvpn/env <<EOF
PSVPN_ENROLL_TOKEN=${ENROLL_TOKEN}
PSVPN_ENDPOINT=${PUBLIC_ENDPOINT}
PSVPN_LISTEN=:8443
PSVPN_WG_INTERFACE=${WG_IF}
PSVPN_WG_CONFIG=${WG_CONF}
PSVPN_PEERS_DB=/var/lib/psvpn/peers.json
EOF
  chmod 600 /etc/psvpn/env
fi

install -m 644 "${INSTALL_DIR}/server/systemd/psvpn-api.service" /etc/systemd/system/psvpn-api.service
systemctl daemon-reload
systemctl enable psvpn-api
systemctl restart psvpn-api

echo ""
echo "PSVPN server is up."
echo "  WireGuard endpoint: ${PUBLIC_ENDPOINT}"
echo "  Server public key:  ${SERVER_PUB}"
echo "  Enroll API:         http://$(hostname -I | awk '{print $1}'):8443/v1/enroll"
echo ""
TOKEN="$(grep PSVPN_ENROLL_TOKEN /etc/psvpn/env | cut -d= -f2-)"
HOST="${PUBLIC_ENDPOINT%%:*}"
API="http://${HOST}:8443"
PAYLOAD=$(printf '{"v":1,"api":"%s","token":"%s"}' "$API" "$TOKEN")
echo "Enrollment token: $TOKEN"
echo ""
echo "PSVPN app → Settings → Scan setup QR:"
qrencode -t ANSIUTF8 "$PAYLOAD" 2>/dev/null || echo "$PAYLOAD"