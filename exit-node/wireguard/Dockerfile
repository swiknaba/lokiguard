FROM alpine:3.23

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
COPY wg0.conf.template /etc/wireguard/wg0.conf.template
RUN chmod +x /entrypoint.sh

EXPOSE 51820/udp

ENTRYPOINT ["/entrypoint.sh"]
