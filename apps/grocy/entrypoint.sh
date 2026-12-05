#!/bin/sh
set -e

# Ensure runtime directories exist
mkdir -p /tmp/nginx/client_body /tmp/nginx/proxy /tmp/nginx/fastcgi
mkdir -p /tmp/php

# Set timezone for PHP (default to UTC if not set)
TZ=${TZ:-UTC}
export TZ
echo "date.timezone = $TZ" > /tmp/php/timezone.ini

# Initialize config directory structure
mkdir -p /config/data /config/viewcache

# Copy default config if not present
if [ ! -f "/config/data/config.php" ]; then
    echo "Initializing grocy configuration..."
    cp /app/www/config-dist.php /config/data/config.php
fi

# Copy default plugins if not present
if [ ! -d "/config/data/plugins" ] || [ -z "$(ls -A /config/data/plugins 2>/dev/null)" ]; then
    echo "Initializing default plugins..."
    mkdir -p /config/data/plugins
    cp -R /defaults/plugins/* /config/data/plugins/ 2>/dev/null || true
fi

# Create symlink for data directory if needed
# Grocy expects data at /app/www/data, we symlink to /config/data
if [ ! -L "/app/www/data" ]; then
    # Data dir exists from build, back it up and symlink
    if [ -d "/app/www/data" ] && [ ! -L "/app/www/data" ]; then
        rm -rf /app/www/data
    fi
    ln -sf /config/data /app/www/data
fi

# Create symlink for viewcache
if [ ! -L "/app/www/data/viewcache" ]; then
    rm -rf /app/www/data/viewcache 2>/dev/null || true
    ln -sf /config/viewcache /app/www/data/viewcache
fi

echo "Starting php-fpm..."
PHP_INI_SCAN_DIR=/tmp/php:/etc/php84/conf.d php-fpm84 -F &
phpfpm_pid=$!

echo "Starting nginx..."
nginx &
nginx_pid=$!

# Handle shutdown signals
shutdown() {
    echo "Shutting down..."
    kill "$phpfpm_pid" "$nginx_pid" 2>/dev/null
    wait
    exit 0
}
trap shutdown TERM INT QUIT

# Monitor processes - exit if either dies
while kill -0 "$phpfpm_pid" 2>/dev/null && kill -0 "$nginx_pid" 2>/dev/null; do
    sleep 2
done

# One of the processes died
kill -0 "$phpfpm_pid" 2>/dev/null || echo "php-fpm exited unexpectedly" >&2
kill -0 "$nginx_pid" 2>/dev/null || echo "nginx exited unexpectedly" >&2
kill "$phpfpm_pid" "$nginx_pid" 2>/dev/null || true
exit 1
