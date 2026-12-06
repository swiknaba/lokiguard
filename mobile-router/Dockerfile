ARG RUBY_VERSION=4.0.10
FROM ruby:${RUBY_VERSION}-alpine3.23 AS base

# Update core packages
RUN apk update && apk upgrade

ENV GEM_HOME=/usr/local/bundle
ENV BUNDLE_PATH=/usr/local/bundle
ENV PATH=/usr/local/bundle/bin:$PATH
WORKDIR /app

# Install runtime dependencies (network tools only — desktop stack runs on the host)
RUN apk add --no-cache \
    postgresql-dev \
    yaml-dev \
    curl \
    bash \
    tzdata \
    hostapd \
    dnsmasq \
    wpa_supplicant \
    iw \
    wireless-tools \
    wireguard-tools \
    iptables \
    ip6tables \
    iproute2 \
    procps \
    gettext \
    dcron \
    && mkdir -p /app/tmp/pids /data /var/run/lokiguard /var/log/lokiguard /opt/lokiguard/scripts

# Install V2Ray
ARG V2RAY_VERSION=5.12.1
RUN V2RAY_ARCH="64" && \
    ARCH=$(uname -m) && \
    if [ "$ARCH" = "aarch64" ] || [ "$ARCH" = "arm64" ]; then \
        V2RAY_ARCH="arm64-v8a"; \
    elif [ "$ARCH" = "armv7l" ]; then \
        V2RAY_ARCH="arm32-v7a"; \
    fi && \
    curl -L -o /tmp/v2ray.zip \
    "https://github.com/v2fly/v2ray-core/releases/download/v${V2RAY_VERSION}/v2ray-linux-${V2RAY_ARCH}.zip" \
    && unzip /tmp/v2ray.zip -d /tmp/v2ray \
    && mv /tmp/v2ray/v2ray /usr/local/bin/ \
    && chmod +x /usr/local/bin/v2ray \
    && rm -rf /tmp/v2ray /tmp/v2ray.zip

# Install Xray (for VLESS+Reality Ghost Mode)
ARG XRAY_VERSION=26.11.9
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

# Stage: Bundler
FROM base AS bundler

# Install build dependencies
RUN apk add --no-cache build-base

# Configure bundler
# Configure bundler
RUN bundle config set --global path "$GEM_HOME" \
    && bundle config set --global bin "$GEM_HOME/bin" \
    && bundle config set --global without 'development test' \
    && bundle config set --global jobs 4 \
    && bundle config set --global retry 3

COPY backend/Gemfile backend/Gemfile.lock ./

RUN bundle install

# Stage: Final
FROM base AS final

ENV RACK_ENV=production \
    STATSD_ENV=development

ARG GIT_SHA=unknown
ENV GIT_SHA=$GIT_SHA


COPY --from=bundler /usr/local/bundle /usr/local/bundle

COPY config/ /etc/lokiguard/config/
COPY config/hostapd.conf /etc/hostapd/hostapd.conf.template
COPY config/dnsmasq.conf /etc/dnsmasq.conf.template
COPY config/wireguard/ /etc/wireguard/
COPY scripts/ /opt/lokiguard/scripts/
RUN chmod +x /opt/lokiguard/scripts/*.sh

# Copy backend application
COPY backend/ /app/

# Copy frontend
COPY frontend/ /frontend/

# Expose dashboard port
EXPOSE 80

# Health check (overridden by docker compose)
HEALTHCHECK --interval=30s --timeout=10s --retries=3 --start-period=60s \
    CMD curl -f http://localhost/healthz || exit 1

# Entrypoint
ENTRYPOINT ["/opt/lokiguard/scripts/entrypoint.sh"]
