# Hardened Grocy - Rootless Build
# Upstream: https://github.com/grocy/grocy
#
# Note: Using Grocy 4.5.0 (last version supporting PHP 8.4) because:
#   - Grocy 4.6.0+ requires PHP 8.5
#   - Grocy 4.7.x + SQLite 3.54.1 has a known nesting bug
# Alpine 3.21 provides PHP 8.4 + SQLite 3.48 which is a stable combination.

ARG VERSION

# Stage 1: Build dependencies and assets
FROM docker.io/library/alpine:3.21 AS builder

ARG VERSION

# Install PHP 8.4 and build dependencies
RUN apk add --no-cache \
    curl \
    git \
    yarn \
    php84 \
    php84-curl \
    php84-ctype \
    php84-dom \
    php84-fileinfo \
    php84-gd \
    php84-iconv \
    php84-intl \
    php84-mbstring \
    php84-openssl \
    php84-phar \
    php84-simplexml \
    php84-tokenizer \
    php84-xml \
    php84-xmlwriter

# Install composer via official installer
# Create php symlink so composer and other tools can find it
RUN ln -s /usr/bin/php84 /usr/bin/php \
    && curl -sS https://getcomposer.org/installer | php -- --install-dir=/usr/local/bin --filename=composer

WORKDIR /build

# Download and extract grocy
RUN curl -fsSL "https://github.com/grocy/grocy/archive/v${VERSION}.tar.gz" \
    | tar xzf - --strip-components=1

# Install PHP dependencies
RUN composer install --no-dev --no-interaction --optimize-autoloader

# Install JS dependencies
# Fix broken git ref in yarn.lock (commit was force-pushed away from upstream)
RUN sed -i 's|berrnd/bootstrap-combobox.git#fcf0110146f4daab94888234c57d198b4ca5f129|berrnd/bootstrap-combobox.git#v1.1.8|g' yarn.lock \
    && yarn --production && yarn cache clean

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
FROM docker.io/library/alpine:3.21

ARG VERSION
ARG TARGETPLATFORM

# Install runtime dependencies
RUN apk add --no-cache \
    nginx \
    php84 \
    php84-fpm \
    php84-ctype \
    php84-fileinfo \
    php84-gd \
    php84-iconv \
    php84-intl \
    php84-ldap \
    php84-mbstring \
    php84-opcache \
    php84-pdo \
    php84-pdo_sqlite \
    php84-session \
    php84-simplexml \
    php84-tokenizer \
    php84-xml \
    sqlite \
    tini \
    tzdata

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

# Copy default plugins and config template for initialization
RUN cp -R /app/www/data/plugins/* /defaults/plugins/ 2>/dev/null || true \
    && cp /app/www/config-dist.php /defaults/config-dist.php

# Replace data directory with symlink to /config/data (for read-only rootfs support)
# Grocy expects data at /app/www/data, we symlink to the persistent volume
RUN rm -rf /app/www/data \
    && ln -sf /config/data /app/www/data

# Copy configuration files
COPY --chown=${GROCY_UID}:${GROCY_GID} ./apps/grocy/nginx.conf /etc/nginx/nginx.conf
COPY --chown=${GROCY_UID}:${GROCY_GID} ./apps/grocy/php-fpm.conf /etc/php84/php-fpm.d/www.conf
COPY --chown=${GROCY_UID}:${GROCY_GID} ./apps/grocy/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Configure PHP opcache for grocy
RUN echo "opcache.enable=1" >> /etc/php84/conf.d/00_opcache.ini && \
    echo "opcache.memory_consumption=128" >> /etc/php84/conf.d/00_opcache.ini && \
    echo "opcache.interned_strings_buffer=8" >> /etc/php84/conf.d/00_opcache.ini && \
    echo "opcache.max_accelerated_files=4000" >> /etc/php84/conf.d/00_opcache.ini && \
    echo "opcache.validate_timestamps=0" >> /etc/php84/conf.d/00_opcache.ini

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
