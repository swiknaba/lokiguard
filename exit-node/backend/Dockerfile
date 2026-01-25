ARG RUBY_VERSION=4.0.1
FROM ruby:${RUBY_VERSION}-alpine3.23 AS base

# Update core packages
RUN apk update && apk upgrade

ENV GEM_HOME=/usr/local/bundle
ENV BUNDLE_PATH=/usr/local/bundle
ENV PATH=/usr/local/bundle/bin:$PATH
WORKDIR /app

# Install runtime dependencies (shared)
RUN apk add --no-cache \
    postgresql-dev \
    yaml-dev \
    curl \
    bash \
    tzdata \
    docker-cli \
    && mkdir -p /app/tmp/pids /data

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

COPY Gemfile Gemfile.lock ./

RUN bundle install

# Stage: Final
FROM base AS final

ENV RACK_ENV=production \
    STATSD_ENV=development

ARG GIT_SHA=unknown
ENV GIT_SHA=$GIT_SHA


COPY --from=bundler /usr/local/bundle /usr/local/bundle
COPY . .

# Expose API port
EXPOSE 8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --retries=3 \
    CMD curl -f http://localhost:8080/healthz || exit 1

CMD ["bundle", "exec", "puma", "-C", "config/puma.rb"]
