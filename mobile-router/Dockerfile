ARG RUBY_VERSION=4.0.1
FROM ruby:${RUBY_VERSION}-alpine3.23 AS base

# Update core packages
RUN apk update && apk upgrade

ENV GEM_HOME=/app/vendor/bundle
ENV PATH=$GEM_HOME/bin:$PATH
WORKDIR /app

# Install runtime dependencies (including network tools)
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
    gettext \
    && mkdir -p /app/tmp/pids /data /var/run/lokiguard /var/log/lokiguard /opt/lokiguard/scripts

# Install V2Ray
ARG V2RAY_VERSION=5.12.1
RUN curl -L -o /tmp/v2ray.zip \
    "https://github.com/v2fly/v2ray-core/releases/download/v${V2RAY_VERSION}/v2ray-linux-64.zip" \
    && unzip /tmp/v2ray.zip -d /tmp/v2ray \
    && mv /tmp/v2ray/v2ray /usr/local/bin/ \
    && chmod +x /usr/local/bin/v2ray \
    && rm -rf /tmp/v2ray /tmp/v2ray.zip

# Stage: Bundler
FROM base AS bundler

# Install build dependencies
RUN apk add --no-cache build-base

# Configure bundler
RUN gem install bundler \
    && bundle config set --local path "$GEM_HOME" \
    && bundle config set --local bin "$GEM_HOME/bin" \
    && bundle config set --local without 'development test' \
    && bundle config set --local jobs 4 \
    && bundle config set --local retry 3

COPY backend/Gemfile backend/Gemfile.lock ./

RUN bundle install

# Stage: Final
FROM base AS final

ENV RACK_ENV=production \
    STATSD_ENV=development \
    BUNDLE_PATH="$GEM_HOME" \
    BUNDLE_BIN="$GEM_HOME/bin" \
    BUNDLE_WITHOUT="development test"

ARG GIT_SHA=unknown
ENV GIT_SHA=$GIT_SHA


COPY --from=bundler /app/vendor/bundle /app/vendor/bundle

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
EXPOSE 8080

# Health check (overridden by docker-compose)
HEALTHCHECK --interval=30s --timeout=10s --retries=3 --start-period=60s \
    CMD curl -f http://localhost:8080/healthz || exit 1

# Entrypoint
ENTRYPOINT ["/opt/lokiguard/scripts/entrypoint.sh"]
