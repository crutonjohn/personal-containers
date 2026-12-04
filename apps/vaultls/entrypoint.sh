#!/bin/sh
set -e

# Ensure temp directories exist
mkdir -p /tmp/nginx/client_body /tmp/nginx/proxy /tmp/nginx/fastcgi /tmp/nginx/uwsgi /tmp/nginx/scgi

# Start the Rust backend in the background
/app/bin/backend &

# Start nginx in foreground
exec nginx
