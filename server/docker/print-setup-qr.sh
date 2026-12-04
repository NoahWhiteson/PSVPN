#!/usr/bin/env bash
# shellcheck disable=SC2034
print_setup_qr() {
  local api="${PSVPN_PUBLIC_API_URL:-}"
  local endpoint="${PSVPN_ENDPOINT:-}"
  local token="${PSVPN_ENROLL_TOKEN:-${ENROLL_TOKEN:-}}"

  if [[ -z "${token}" ]]; then
    return 0
  fi

  if [[ -z "${api}" ]]; then
    local host="${endpoint%%:*}"
    api="http://${host}:8443"
  fi

  local payload
  payload=$(printf '{"v":1,"api":"%s","token":"%s"}' "${api}" "${token}")

  echo ""
  echo "============== PSVPN setup QR =============="
  echo "PSVPN app ONLY — WireGuard cannot read this (JSON, not wg-quick)."
  echo "WireGuard: open PSVPN → Connect once → Show QR → scan the tunnel QR."
  echo "PSVPN app: Settings → Scan setup QR"
  echo "Payload: ${payload}"
  if command -v qrencode >/dev/null 2>&1; then
    qrencode -t ANSIUTF8 "${payload}" || true
  else
    echo "(ASCII QR unavailable — install qrencode)"
  fi
  echo "============================================"
  echo ""
}