# coolify-image-rev: 6
FROM golang:1.22-bookworm AS build

ARG PSVPN_REPO=https://github.com/NoahWhiteson/PSVPN.git
ARG SOURCE_COMMIT=main
ARG PSVPN_IMAGE_REV=6

RUN apt-get update \
  && apt-get install -y --no-install-recommends git ca-certificates \
  && rm -rf /var/lib/apt/lists/*

WORKDIR /src
RUN set -eux; \
  echo "PSVPN_IMAGE_REV=${PSVPN_IMAGE_REV}"; \
  git clone "${PSVPN_REPO}" repo; \
  cd repo; \
  git fetch --depth 1 origin "${SOURCE_COMMIT}"; \
  git checkout FETCH_HEAD; \
  git log -1 --oneline; \
  grep -q 'PSVPN_WG_DISABLED' server/cmd/psvpn-api/main.go

WORKDIR /src/repo/server
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /psvpn-api ./cmd/psvpn-api

FROM debian:bookworm-slim

ARG SOURCE_COMMIT=main
ARG PSVPN_IMAGE_REV=6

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

# Do not rely on a cached git layer for entrypoint — fetch the revision explicitly.
RUN set -eux; \
  echo "PSVPN_IMAGE_REV=${PSVPN_IMAGE_REV}"; \
  curl -fsSL \
    "https://raw.githubusercontent.com/NoahWhiteson/PSVPN/${SOURCE_COMMIT}/server/docker/entrypoint.sh" \
    -o /entrypoint.sh; \
  chmod +x /entrypoint.sh; \
  grep -q 'PSVPN_WG_DISABLED' /entrypoint.sh

ENV PSVPN_DATA_DIR=/data \
    PSVPN_WG_INTERFACE=wg0 \
    PSVPN_LISTEN=0.0.0.0:8443

VOLUME ["/data"]
EXPOSE 8443/tcp 51820/udp

HEALTHCHECK --interval=30s --timeout=5s --start-period=45s --retries=5 \
  CMD curl -fsS "http://127.0.0.1:8443/health" || exit 1

ENTRYPOINT ["/entrypoint.sh"]