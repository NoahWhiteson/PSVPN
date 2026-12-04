# Coolify: Dockerfile path = server/Dockerfile, build context = repo root (see Deployment logs).
# Builds only from checked-out files (no in-image git clone — that caused stale cache).
# syntax=docker/dockerfile:1

FROM golang:1.22-bookworm AS build

ARG SOURCE_COMMIT=unknown
ARG COOLIFY_BRANCH=unknown
ARG COOLIFY_BUILD_SECRETS_HASH=none

WORKDIR /src/server
COPY server/go.mod ./
COPY server/cmd ./cmd
COPY server/internal ./internal

RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    set -eux; \
    echo "psvpn go build SOURCE_COMMIT=${SOURCE_COMMIT} COOLIFY_BRANCH=${COOLIFY_BRANCH}"; \
    CGO_ENABLED=0 go build -trimpath \
      -ldflags="-s -w -X github.com/NoahWhiteson/PSVPN/server/internal/buildinfo.Commit=${SOURCE_COMMIT}" \
      -o /psvpn-api ./cmd/psvpn-api

FROM debian:bookworm-slim

ARG SOURCE_COMMIT=unknown
ARG COOLIFY_BRANCH=unknown
ARG COOLIFY_BUILD_SECRETS_HASH=none

RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    wireguard-tools iptables iproute2 openssl curl ca-certificates qrencode \
  && rm -rf /var/lib/apt/lists/*

COPY --from=build /psvpn-api /usr/local/bin/psvpn-api
COPY server/docker/entrypoint.sh /entrypoint.sh
COPY server/docker/print-setup-qr.sh /usr/local/lib/psvpn/print-setup-qr.sh
RUN chmod +x /entrypoint.sh \
  && printf '%s\n%s\n%s\n' \
      "${SOURCE_COMMIT}" \
      "${COOLIFY_BRANCH}" \
      "${COOLIFY_BUILD_SECRETS_HASH}" \
      > /etc/psvpn-image-id

ENV PSVPN_DATA_DIR=/data \
    PSVPN_WG_INTERFACE=wg0 \
    PSVPN_LISTEN=0.0.0.0:8443

LABEL org.opencontainers.image.revision="${SOURCE_COMMIT}"

VOLUME ["/data"]
EXPOSE 8443/tcp 51820/udp

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=5 \
  CMD curl -fsS "http://127.0.0.1:8443/health" || exit 1

ENTRYPOINT ["/entrypoint.sh"]