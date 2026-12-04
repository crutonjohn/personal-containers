# Hardened VaulTLS - Rootless Build
# Upstream: https://github.com/7ritn/VaulTLS

ARG VERSION

# Stage 1: Build the Vue.js frontend
FROM docker.io/node:22-alpine AS frontend-builder

ARG VERSION

WORKDIR /app
RUN apk add --no-cache git \
    && git clone --branch v${VERSION} --depth 1 https://github.com/7ritn/VaulTLS.git .

WORKDIR /app/frontend
RUN npm ci && npm run build

# Stage 2: Build the Rust backend binary
FROM docker.io/rust:1.100-alpine AS backend-builder

ARG VERSION

RUN apk add --no-cache musl-dev git openssl-dev openssl-libs-static pkgconf

WORKDIR /app
RUN git clone --branch v${VERSION} --depth 1 https://github.com/7ritn/VaulTLS.git .

WORKDIR /app/backend
RUN cargo build --release --locked \
    && cp target/release/backend /backend \
    && chmod 755 /backend

# Stage 3: Final rootless container
FROM docker.io/nginxinc/nginx-unprivileged:stable-alpine

USER root

# Install tini for proper init
RUN apk add --no-cache tini

# nginx-unprivileged runs as nginx:101
ARG VAULTLS_UID=101
ARG VAULTLS_GID=101

# Set up directories with correct permissions
RUN mkdir -p /app/data /app/bin /tmp/nginx \
    && chown -R ${VAULTLS_UID}:${VAULTLS_GID} /app /tmp/nginx

# Copy frontend assets
COPY --from=frontend-builder --chown=${VAULTLS_UID}:${VAULTLS_GID} \
    /app/frontend/dist/ /usr/share/nginx/html/

# Copy backend binary
COPY --from=backend-builder --chown=${VAULTLS_UID}:${VAULTLS_GID} \
    /backend /app/bin/backend

# Copy nginx config and entrypoint
COPY --chown=${VAULTLS_UID}:${VAULTLS_GID} ./apps/vaultls/nginx.conf /etc/nginx/nginx.conf
COPY --chown=${VAULTLS_UID}:${VAULTLS_GID} ./apps/vaultls/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Switch to non-root user
USER ${VAULTLS_UID}:${VAULTLS_GID}

# Non-privileged ports
EXPOSE 8080 8277

# Volume for persistent data. Like upstream, the backend uses paths relative
# to its working directory (settings.json, database.db3, ca/, crl/, krl/).
VOLUME ["/app/data"]
WORKDIR /app/data

# -g: forward signals to the whole process group (backend + nginx)
ENTRYPOINT ["/sbin/tini", "-g", "--"]
STOPSIGNAL SIGTERM
CMD ["/entrypoint.sh"]

LABEL org.opencontainers.image.source="https://github.com/7ritn/VaulTLS"
