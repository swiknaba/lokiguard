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
    curl

# Create data directory
RUN mkdir -p /data

# Copy entrypoint script
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 51820/udp

ENTRYPOINT ["/entrypoint.sh"]
