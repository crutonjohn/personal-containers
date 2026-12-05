# Hardened Grocy - Rootless Build
# Upstream: https://github.com/grocy/grocy
#
# Tracks the latest Grocy release. Constraints:
#   - Grocy 4.6.0+ requires PHP 8.5 (composer.json: "php": "8.5.*")
#   - SQLite 3.54.1 breaks Grocy 4.7.x ("VIEWs and/or subqueries nested too deep")
#     https://github.com/grocy/grocy/issues/3010
#
# Alpine 3.23 ships PHP 8.5 + SQLite 3.53.x, which satisfies both. Build-time
# guards below fail the build loudly if a base image bump ever pulls in an
# incompatible PHP or a known-bad SQLite, rather than shipping a broken image.

ARG VERSION
ARG ALPINE_VERSION=3.23
# Alpine package prefix for PHP (php85 => PHP 8.5)
ARG PHP=php85

# Stage 1: Build dependencies and assets
FROM docker.io/library/alpine:${ALPINE_VERSION} AS builder

ARG VERSION
ARG PHP

# Install PHP and build dependencies
RUN apk add --no-cache \
    curl \
    git \
    yarn \
    ${PHP} \
    ${PHP}-curl \
    ${PHP}-ctype \
    ${PHP}-dom \
    ${PHP}-fileinfo \
    ${PHP}-gd \
    ${PHP}-iconv \
    ${PHP}-intl \
    ${PHP}-mbstring \
    ${PHP}-openssl \
    ${PHP}-phar \
    ${PHP}-simplexml \
    ${PHP}-tokenizer \
    ${PHP}-xml \
    ${PHP}-xmlwriter

# Install composer via official installer
# Create php symlink so composer and other tools can find it
RUN ln -sf /usr/bin/${PHP} /usr/bin/php \
    && curl -sS https://getcomposer.org/installer | php -- --install-dir=/usr/local/bin --filename=composer

WORKDIR /build

# Download and extract grocy
RUN curl -fsSL "https://github.com/grocy/grocy/archive/v${VERSION}.tar.gz" \
    | tar xzf - --strip-components=1

# Install PHP dependencies
# (composer enforces Grocy's PHP version constraint here and fails on mismatch)
RUN composer install --no-dev --no-interaction --optimize-autoloader

# Install JS dependencies
RUN yarn install --production --frozen-lockfile && yarn cache clean

# Remove unnecessary files
RUN rm -rf \
    .git \
    .github \
    .gitignore \
    .editorconfig \
    docker-compose*.yml \
    Dockerfile* \
    *.md \
    changelog \
    publication_assets

# Stage 2: Final rootless runtime image
FROM docker.io/library/alpine:${ALPINE_VERSION}

ARG VERSION
ARG PHP
ARG TARGETPLATFORM
# Space-separated list of SQLite versions known to break Grocy
ARG SQLITE_BLOCKLIST="3.54.1"

# Install runtime dependencies
# Note: opcache is built into PHP >= 8.5 (no separate package)
RUN apk add --no-cache \
    nginx \
    ${PHP} \
    ${PHP}-fpm \
    ${PHP}-ctype \
    ${PHP}-fileinfo \
    ${PHP}-gd \
    ${PHP}-iconv \
    ${PHP}-intl \
    ${PHP}-ldap \
    ${PHP}-mbstring \
    ${PHP}-pdo \
    ${PHP}-pdo_sqlite \
    ${PHP}-session \
    ${PHP}-simplexml \
    ${PHP}-tokenizer \
    ${PHP}-xml \
    sqlite \
    tini \
    tzdata

# Version-agnostic paths so entrypoint/tests don't need to know the PHP package prefix
RUN ln -sf /usr/bin/${PHP} /usr/bin/php \
    && ln -sf /usr/sbin/php-fpm${PHP#php} /usr/sbin/php-fpm \
    && ln -sfn /etc/${PHP} /etc/php

# Guard: fail the build if PHP's pdo_sqlite links a SQLite version known to break Grocy
RUN sqlite_version="$(php -r 'echo (new PDO("sqlite::memory:"))->query("select sqlite_version()")->fetchColumn();')" \
    && echo "PHP $(php -r 'echo PHP_VERSION;') / SQLite ${sqlite_version}" \
    && for bad in ${SQLITE_BLOCKLIST}; do \
         if [ "${sqlite_version}" = "${bad}" ]; then \
           echo "ERROR: SQLite ${sqlite_version} is known to break Grocy (see grocy/grocy#3010)" >&2; \
           exit 1; \
         fi; \
       done

# Create grocy user (UID 1000 for compatibility with typical host users)
ARG GROCY_UID=1000
ARG GROCY_GID=1000
RUN addgroup -g ${GROCY_GID} grocy \
    && adduser -D -u ${GROCY_UID} -G grocy -h /app -s /sbin/nologin grocy

# Set up directory structure
RUN mkdir -p \
    /app/www \
    /config/data \
    /config/viewcache \
    /defaults/plugins \
    /tmp/nginx \
    /tmp/php \
    /var/log/nginx \
    /var/lib/nginx \
    && chown -R ${GROCY_UID}:${GROCY_GID} /app /config /defaults /tmp/nginx /tmp/php /var/log/nginx /var/lib/nginx

# Copy grocy application from builder
COPY --from=builder --chown=${GROCY_UID}:${GROCY_GID} /build /app/www

# Guard: run Grocy's own prerequisite checks (PHP version, extensions, SQLite version)
RUN cd /app/www \
    && php -r 'define("GROCY_DATAPATH", "/app/www"); \
        copy("/app/www/config-dist.php", "/app/www/config.php"); \
        require "helpers/PrerequisiteChecker.php"; \
        try { (new Grocy\Helpers\PrerequisiteChecker())->checkRequirements(); echo "Grocy prerequisites OK\n"; } \
        catch (Throwable $e) { fwrite(STDERR, "ERROR: " . $e->getMessage() . "\n"); exit(1); } \
        finally { unlink("/app/www/config.php"); }'

# Copy default plugins and config template for initialization
RUN cp -R /app/www/data/plugins/* /defaults/plugins/ 2>/dev/null || true \
    && cp /app/www/config-dist.php /defaults/config-dist.php

# Replace data directory with symlink to /config/data (for read-only rootfs support)
# Grocy expects data at /app/www/data, we symlink to the persistent volume
RUN rm -rf /app/www/data \
    && ln -sf /config/data /app/www/data

# Copy configuration files
COPY --chown=${GROCY_UID}:${GROCY_GID} ./apps/grocy/nginx.conf /etc/nginx/nginx.conf
COPY --chown=${GROCY_UID}:${GROCY_GID} ./apps/grocy/php-fpm.conf /etc/php/php-fpm.d/www.conf
COPY --chown=${GROCY_UID}:${GROCY_GID} ./apps/grocy/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Configure PHP opcache for grocy
RUN printf '%s\n' \
    "opcache.enable=1" \
    "opcache.memory_consumption=128" \
    "opcache.interned_strings_buffer=8" \
    "opcache.max_accelerated_files=4000" \
    "opcache.validate_timestamps=0" \
    > /etc/php/conf.d/00_opcache.ini

# Switch to non-root user
USER ${GROCY_UID}:${GROCY_GID}

# Non-privileged port
EXPOSE 8080

# Persistent data volume
VOLUME ["/config"]
WORKDIR /config

# Use tini for proper init and signal handling
ENTRYPOINT ["/sbin/tini", "-g", "--"]
CMD ["/entrypoint.sh"]

LABEL org.opencontainers.image.source="https://github.com/grocy/grocy" \
      org.opencontainers.image.description="Grocy - ERP beyond your fridge (rootless)" \
      org.opencontainers.image.version="${VERSION}"
