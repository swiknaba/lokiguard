FROM ruby:3.4-alpine3.23

LABEL maintainer="LokiGuard"
LABEL description="API Controller for LokiGuard Exit Node"

# Install build dependencies
RUN apk add --no-cache \
    build-base \
    curl \
    && mkdir -p /app /data

WORKDIR /app

# Copy Gemfile first for layer caching
COPY Gemfile Gemfile.lock* ./

# Install gems
RUN bundle install --without development test

# Copy application code
COPY . .

# Expose API port
EXPOSE 8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --retries=3 \
    CMD curl -f http://localhost:8080/healthz || exit 1

# Run Puma
CMD ["bundle", "exec", "puma", "-C", "config/puma.rb"]
