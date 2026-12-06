FROM alpine:3.23.7 AS base

# Apply the current Alpine 3.23 security fixes before installing runtime packages.
RUN apk upgrade --no-cache

FROM base

LABEL maintainer="LokiGuard"
LABEL description="WireGuard VPN Server for LokiGuard Exit Node"

# Install WireGuard and required tools
RUN apk add --no-cache \
    wireguard-tools \
    iptables \
    ip6tables \
    iproute2 \
    bash \
    curl \
    gettext

# Create data directory
RUN mkdir -p /data

# Copy entrypoint script and config template
COPY entrypoint.sh /entrypoint.sh
COPY render-peers.sh /render-peers.sh
COPY wg0.conf.template /etc/wireguard/wg0.conf.template
RUN chmod +x /entrypoint.sh

EXPOSE 51820/udp

ENTRYPOINT ["/entrypoint.sh"]
