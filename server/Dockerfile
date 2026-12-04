# Coolify builds: docker build -f server/Dockerfile <repo root>  (see deployment logs)
FROM golang:1.22-bookworm AS build

WORKDIR /src/server
COPY server/go.mod ./
COPY server/cmd ./cmd
COPY server/internal ./internal

RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /psvpn-api ./cmd/psvpn-api

FROM debian:bookworm-slim

RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    wireguard-tools iptables iproute2 openssl curl ca-certificates qrencode \
  && rm -rf /var/lib/apt/lists/*

COPY --from=build /psvpn-api /usr/local/bin/psvpn-api
COPY server/docker/entrypoint.sh /entrypoint.sh
COPY server/docker/print-setup-qr.sh /usr/local/lib/psvpn/print-setup-qr.sh
RUN chmod +x /entrypoint.sh

ENV PSVPN_DATA_DIR=/data \
    PSVPN_WG_INTERFACE=wg0 \
    PSVPN_LISTEN=0.0.0.0:8443

VOLUME ["/data"]
EXPOSE 8443/tcp 51820/udp

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=5 \
  CMD curl -fsS "http://127.0.0.1:8443/health" || exit 1

ENTRYPOINT ["/entrypoint.sh"]