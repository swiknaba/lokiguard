FROM ruby:4.0.1-alpine3.23

LABEL maintainer="LokiGuard"
LABEL description="LokiGuard Mobile Router - All-in-one VPN travel router"

# Install all required packages
RUN apk add --no-cache \
    # Build tools for Ruby gems
    build-base \
    postgresql-dev \
    yaml-dev \
    # Network tools
    hostapd \
    dnsmasq \
    wpa_supplicant \
    iw \
    wireless-tools \
    # VPN clients
    wireguard-tools \
    # Firewall
    iptables \
    ip6tables \
    iproute2 \
    # Utilities
    bash \
    # Process management
    procps \
    # for envsubst
    gettext \
    # Cron for scheduled tasks
    dcron \
    && mkdir -p /app/tmp/pids /data /var/run/lokiguard /var/log/lokiguard /opt/lokiguard/scripts

WORKDIR /app

# Copy configuration files
COPY config/hostapd.conf /etc/hostapd/hostapd.conf.template
COPY config/dnsmasq.conf /etc/dnsmasq.conf.template

# Copy scripts
COPY scripts/ /opt/lokiguard/scripts/
RUN chmod +x /opt/lokiguard/scripts/*.sh

# Copy backend application
COPY backend/ /app/

# Install Ruby gems (if Gemfile exists)
RUN if [ -f Gemfile ]; then \
      bundle config set --local without 'development test' && \
      bundle install; \
    fi

# Copy frontend
COPY frontend/ /app/public/

# Expose dashboard port
EXPOSE 8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --retries=3 --start-period=60s \
    CMD curl -f http://192.168.4.1:8080/healthz || exit 1

# Entrypoint
ENTRYPOINT ["/opt/lokiguard/scripts/entrypoint.sh"]
