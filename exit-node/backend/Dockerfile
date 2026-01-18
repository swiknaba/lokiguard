FROM ruby:4.0.1-alpine3.23

LABEL maintainer="LokiGuard"
LABEL description="API Controller for LokiGuard Exit Node"

# Install build dependencies
RUN apk add --no-cache \
    build-base \
    postgresql-dev \
    yaml-dev \
    curl \
    && mkdir -p /app/tmp/pids /data

WORKDIR /app

# Copy Gemfile first for layer caching
COPY Gemfile Gemfile.lock* ./

# Install gems
RUN bundle config set --local without 'development test' \
    && bundle install

# Copy application code
COPY . .

# Expose API port
EXPOSE 8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --retries=3 \
    CMD curl -f http://localhost:8080/healthz || exit 1

# Run Puma
CMD ["bundle", "exec", "puma", "-C", "config/puma.rb"]
