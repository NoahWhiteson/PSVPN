# cache-bust-rev: 10 — bump this when entrypoint/API changes
FROM golang:1.23-bookworm AS build

ARG PSVPN_REPO=https://github.com/NoahWhiteson/PSVPN.git
ARG SOURCE_COMMIT=main
ARG PSVPN_IMAGE_REV=10

RUN apt-get update \
  && apt-get install -y --no-install-recommends git ca-certificates \
  && rm -rf /var/lib/apt/lists/*

WORKDIR /src
RUN set -eux; \
  echo "rev=${PSVPN_IMAGE_REV}"; \
  git clone "${PSVPN_REPO}" repo; \
  cd repo; \
  git fetch --depth 1 origin "${SOURCE_COMMIT}"; \
  git checkout FETCH_HEAD; \
  git log -1 --oneline; \
  grep -q 'PSVPN_WG_DISABLED' server/cmd/psvpn-api/main.go

WORKDIR /src/repo/server
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /psvpn-api ./cmd/psvpn-api

FROM debian:bookworm-slim

ARG PSVPN_IMAGE_REV=10

RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    wireguard-tools \
    iptables \
    iproute2 \
    openssl \
    curl \
    qrencode \
    ca-certificates \
  && rm -rf /var/lib/apt/lists/*

COPY --from=build /psvpn-api /usr/local/bin/psvpn-api

RUN set -eux; \
  mkdir -p /usr/local/lib/psvpn; \
  curl -fsSL \
    "https://raw.githubusercontent.com/NoahWhiteson/PSVPN/main/server/docker/entrypoint.sh?rev=${PSVPN_IMAGE_REV}" \
    -o /entrypoint.sh; \
  curl -fsSL \
    "https://raw.githubusercontent.com/NoahWhiteson/PSVPN/main/server/docker/print-setup-qr.sh?rev=${PSVPN_IMAGE_REV}" \
    -o /usr/local/lib/psvpn/print-setup-qr.sh; \
  chmod +x /entrypoint.sh; \
  grep -q 'PSVPN_WG_DISABLED' /entrypoint.sh; \
  echo "psvpn-entrypoint-rev-${PSVPN_IMAGE_REV}" > /etc/psvpn-image-rev

ENV PSVPN_DATA_DIR=/data \
    PSVPN_WG_INTERFACE=wg0 \
    PSVPN_LISTEN=0.0.0.0:8443

VOLUME ["/data"]
EXPOSE 8443/tcp 51820/udp

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=5 \
  CMD curl -fsS "http://127.0.0.1:8443/health" || exit 1

ENTRYPOINT ["/entrypoint.sh"]