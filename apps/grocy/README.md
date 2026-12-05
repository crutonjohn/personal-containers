# Grocy (Rootless)

A hardened, rootless container image for [Grocy](https://grocy.info/) - an ERP system for your kitchen.

## Features

- **Rootless**: Runs as non-root user (UID 1000) by default
- **Read-only rootfs compatible**: Only `/config` and `/tmp` need to be writable
- **Alpine 3.21**: Stable base with PHP 8.4 + SQLite 3.48
- **No s6-overlay**: Simple process supervision with tini

## Usage

### Docker Compose

```yaml
services:
  grocy:
    image: ghcr.io/crutonjohn/grocy:latest
    container_name: grocy
    user: "1000:1000"
    ports:
      - "9283:8080"
    volumes:
      - ./grocy-config:/config
    environment:
      - TZ=America/New_York
    restart: unless-stopped
```

### Docker CLI

```bash
docker run -d \
  --name grocy \
  --user 1000:1000 \
  -p 9283:8080 \
  -v ./grocy-config:/config \
  -e TZ=America/New_York \
  ghcr.io/crutonjohn/grocy:latest
```

### Kubernetes (Hardened)

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: grocy
spec:
  template:
    spec:
      securityContext:
        runAsUser: 1000
        runAsGroup: 1000
        fsGroup: 1000
        fsGroupChangePolicy: OnRootMismatch
      containers:
        - name: grocy
          image: ghcr.io/crutonjohn/grocy:latest
          securityContext:
            allowPrivilegeEscalation: false
            readOnlyRootFilesystem: true
            capabilities:
              drop: ["ALL"]
          ports:
            - containerPort: 8080
          volumeMounts:
            - name: config
              mountPath: /config
            - name: tmp
              mountPath: /tmp
          env:
            - name: TZ
              value: "America/New_York"
      volumes:
        - name: config
          persistentVolumeClaim:
            claimName: grocy-config
        - name: tmp
          emptyDir: {}
```

## Configuration

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `TZ` | `Etc/UTC` | Timezone for the container |
| `GROCY_MODE` | `production` | Grocy operating mode |
| `GROCY_CULTURE` | `en` | Language/locale setting |

### Volumes

| Path | Description |
|------|-------------|
| `/config` | Persistent data directory containing database, config, and plugins |

The `/config` directory structure:
```
/config/
├── data/
│   ├── config.php      # Grocy configuration
│   ├── grocy.db        # SQLite database (created on first run)
│   └── plugins/        # Custom plugins
└── viewcache/          # Template cache (can be ephemeral)
```

### Ports

| Port | Description |
|------|-------------|
| `8080` | HTTP web interface |

## Default Credentials

- **Username**: `admin`
- **Password**: `admin`

**Change these immediately after first login!**

## Upgrading

After upgrading the container image, visit the root URL (`/`) to trigger any necessary database migrations. See the [Grocy upgrade documentation](https://github.com/grocy/grocy#how-to-update) for details.

## Version Pinning

This image uses **Grocy 4.4.2** because:
- Grocy 4.6.0+ requires PHP 8.5 (not yet in stable Alpine)
- Grocy 4.7.x + SQLite 3.54.1 has a [known compatibility bug](https://github.com/grocy/grocy/issues/3010)
- Grocy 4.5.0 has a broken yarn.lock with missing git refs

The combination of Alpine 3.21 + PHP 8.4 + SQLite 3.48 + Grocy 4.4.2 provides a stable, working stack.

## Differences from linuxserver/grocy

| Feature | linuxserver/grocy | This image |
|---------|-------------------|------------|
| Init system | s6-overlay | tini |
| Default user | root (drops to abc) | grocy (UID 1000) |
| Port | 80 | 8080 |
| PUID/PGID support | Yes | No (use `--user`) |
| Read-only rootfs | No | Yes (with /tmp tmpfs) |
| Grocy version | Latest (4.7.x) | 4.4.2 (stability) |

## Troubleshooting

### Permission denied errors

Ensure the `/config` volume is owned by UID/GID 1000:
```bash
chown -R 1000:1000 ./grocy-config
```

### Database locked errors

This usually indicates concurrent access issues. Ensure only one container instance is accessing the database.

### PHP extension errors

Check that all required extensions are loaded:
```bash
docker exec grocy php84 -m
```

## Links

- [Grocy GitHub](https://github.com/grocy/grocy)
- [Grocy Documentation](https://grocy.info/docs)
- [Upstream linuxserver image](https://github.com/linuxserver/docker-grocy)
