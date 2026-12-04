FROM golang:1.22-bookworm AS build

WORKDIR /src
COPY server/go.mod ./
COPY server/cmd ./cmd
COPY server/internal ./internal

RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /psvpn-api ./cmd/psvpn-api

FROM debian:bookworm-slim

RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    wireguard-tools \
    iptables \
    iproute2 \
    openssl \
    curl \
    ca-certificates \
  && rm -rf /var/lib/apt/lists/*

COPY --from=build /psvpn-api /usr/local/bin/psvpn-api
COPY server/docker/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENV PSVPN_DATA_DIR=/data \
    PSVPN_WG_INTERFACE=wg0 \
    PSVPN_LISTEN=:8443

VOLUME ["/data"]
EXPOSE 8443/tcp 51820/udp

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
  CMD curl -fsS "http://127.0.0.1:8443/health" || exit 1

ENTRYPOINT ["/entrypoint.sh"]