FROM alpine:3.23

LABEL maintainer="LokiGuard"
LABEL description="Xray VLESS+Reality Server for LokiGuard Exit Node"

# Install required tools
RUN apk add --no-cache \
    ca-certificates \
    curl \
    bash \
    gettext \
    && mkdir -p /data /var/log/xray

# Download and install Xray-core
ARG XRAY_VERSION=25.5.16
RUN XRAY_ARCH="64" && \
    ARCH=$(uname -m) && \
    if [ "$ARCH" = "aarch64" ] || [ "$ARCH" = "arm64" ]; then \
        XRAY_ARCH="arm64-v8a"; \
    elif [ "$ARCH" = "armv7l" ]; then \
        XRAY_ARCH="arm32-v7a"; \
    fi && \
    curl -L -o /tmp/xray.zip \
    "https://github.com/XTLS/Xray-core/releases/download/v${XRAY_VERSION}/Xray-linux-${XRAY_ARCH}.zip" \
    && unzip /tmp/xray.zip -d /tmp/xray \
    && mv /tmp/xray/xray /usr/local/bin/ \
    && chmod +x /usr/local/bin/xray \
    && rm -rf /tmp/xray /tmp/xray.zip

# Copy entrypoint and config templates
COPY entrypoint.sh /entrypoint.sh
COPY config.json.template /etc/xray/config.json.template
RUN chmod +x /entrypoint.sh

# Internal ports — Traefik routes each SNI to its matching port
EXPOSE 10444/tcp 10445/tcp 10446/tcp 10447/tcp

ENTRYPOINT ["/entrypoint.sh"]
