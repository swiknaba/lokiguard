FROM alpine:3.23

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

# Download and install V2Ray
ARG V2RAY_VERSION=5.12.1
RUN curl -L -o /tmp/v2ray.zip \
    "https://github.com/v2fly/v2ray-core/releases/download/v${V2RAY_VERSION}/v2ray-linux-64.zip" \
    && unzip /tmp/v2ray.zip -d /tmp/v2ray \
    && mv /tmp/v2ray/v2ray /usr/local/bin/ \
    && chmod +x /usr/local/bin/v2ray \
    && rm -rf /tmp/v2ray /tmp/v2ray.zip

# Copy entrypoint and config templates
COPY entrypoint.sh /entrypoint.sh
COPY config.json.template /etc/v2ray/config.json.template
RUN chmod +x /entrypoint.sh

EXPOSE 443/tcp 8443/udp

ENTRYPOINT ["/entrypoint.sh"]
