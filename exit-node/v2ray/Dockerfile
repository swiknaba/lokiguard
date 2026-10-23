ARG V2RAY_VERSION=5.54.2
ARG GO_VERSION=1.26.10

# Build the maintained V2Ray release with a current patched Go toolchain.
FROM golang:${GO_VERSION}-alpine3.23 AS core-builder
ARG V2RAY_VERSION
RUN apk upgrade --no-cache && apk add --no-cache git
WORKDIR /src
RUN git clone --depth 1 --branch "v${V2RAY_VERSION}" https://github.com/v2fly/v2ray-core.git . \
    && go mod download \
    && mkdir -p /out \
    && CGO_ENABLED=0 go build -v -o /out/v2ray -trimpath -ldflags "-s -w -buildid=" ./main

FROM alpine:3.23.7 AS base

# Apply the current Alpine 3.23 security fixes before installing runtime packages.
RUN apk upgrade --no-cache

FROM base

LABEL maintainer="LokiGuard"
LABEL description="V2Ray VMess Server for LokiGuard Exit Node"

# Install V2Ray and required tools
RUN apk add --no-cache \
    ca-certificates \
    curl \
    bash \
    openssl \
    gettext \
    && mkdir -p /data /var/log/v2ray

# Install the source-built V2Ray binary.
COPY --from=core-builder /out/v2ray /usr/local/bin/v2ray
RUN chmod +x /usr/local/bin/v2ray

# Copy entrypoint and config templates
COPY entrypoint.sh /entrypoint.sh
COPY config.json.template /etc/v2ray/config.json.template
RUN chmod +x /entrypoint.sh

EXPOSE 10443/tcp

ENTRYPOINT ["/entrypoint.sh"]
