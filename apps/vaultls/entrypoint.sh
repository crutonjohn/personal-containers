#!/bin/sh
set -e

# Ensure temp directories exist (/tmp must be writable, e.g. an emptyDir)
mkdir -p /tmp/nginx/client_body /tmp/nginx/proxy /tmp/nginx/fastcgi /tmp/nginx/uwsgi /tmp/nginx/scgi

# The backend resolves settings.json, database.db3, ca/, crl/ and krl/
# relative to the working directory, which must be the persistent data dir.
cd /app/data

/app/bin/backend &
backend=$!

nginx &
nginx=$!

# Normal shutdown (tini -g already forwarded the signal to both processes;
# the image's STOPSIGNAL is SIGQUIT, inherited from nginx-unprivileged).
trap 'kill "$backend" "$nginx" 2>/dev/null; wait; exit 0' TERM INT QUIT

# If either process exits, stop the other and exit non-zero so the container
# (and Kubernetes) notices, instead of nginx serving a dead backend.
while kill -0 "$backend" 2>/dev/null && kill -0 "$nginx" 2>/dev/null; do
    sleep 2
done
kill -0 "$backend" 2>/dev/null || echo "vaultls backend exited, shutting down" >&2
kill -0 "$nginx" 2>/dev/null || echo "nginx exited, shutting down" >&2
kill "$backend" "$nginx" 2>/dev/null || true
exit 1
