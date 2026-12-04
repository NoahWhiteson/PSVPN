# Coolify often builds with an empty context; clone source instead of COPY.
FROM golang:1.22-bookworm AS build

ARG PSVPN_REPO=https://github.com/NoahWhiteson/PSVPN.git
ARG SOURCE_COMMIT=main

RUN apt-get update \
  && apt-get install -y --no-install-recommends git ca-certificates \
  && rm -rf /var/lib/apt/lists/*

WORKDIR /src
# SOURCE_COMMIT must be in this RUN (not only defaults) so Coolify rebuilds per deploy.
RUN set -eux; \
  git clone "${PSVPN_REPO}" repo; \
  cd repo; \
  git fetch --depth 1 origin "${SOURCE_COMMIT}"; \
  git checkout FETCH_HEAD; \
  git log -1 --oneline

WORKDIR /src/repo/server
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /psvpn-api ./cmd/psvpn-api

FROM debian:bookworm-slim

ARG SOURCE_COMMIT=main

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
COPY --from=build /src/repo/server/docker/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh && wc -l /entrypoint.sh

ENV PSVPN_DATA_DIR=/data \
    PSVPN_WG_INTERFACE=wg0 \
    PSVPN_LISTEN=:8443

LABEL org.opencontainers.image.revision="${SOURCE_COMMIT}"

VOLUME ["/data"]
EXPOSE 8443/tcp 51820/udp

HEALTHCHECK --interval=30s --timeout=5s --start-period=45s --retries=5 \
  CMD curl -fsS "http://127.0.0.1:8443/health" || exit 1

ENTRYPOINT ["/entrypoint.sh"]