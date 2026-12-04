# VaulTLS (Hardened)

Rootless, security-hardened build of [VaulTLS](https://github.com/7ritn/VaulTLS) - a modern mTLS certificate management UI.

## Security Improvements

| Aspect | Upstream | Hardened |
|--------|----------|----------|
| Runs as root | ✅ | ❌ (UID 101) |
| Privileged ports | 80, 2277 | 8080, 8277 |
| Read-only rootfs compatible | ❌ | ✅ |
| Base image | nginx:stable | nginx-unprivileged:stable-alpine |

## Configuration

### Environment Variables

| Variable | Required | Description |
|----------|----------|-------------|
| `VAULTLS_API_SECRET` | ✅ | 256-bit base64 key (`openssl rand -base64 32`) |
| `VAULTLS_URL` | ✅ | Public URL (e.g., `https://vaultls.example.com/`) |
| `VAULTLS_DB_SECRET` | ❌ | Database encryption key |
| `VAULTLS_LOG_LEVEL` | ❌ | `error`, `warn`, `info`, `debug`, `trace` |
| `VAULTLS_OIDC_*` | ❌ | OIDC configuration (see upstream docs) |

### Ports

- `8080` - Web UI and API
- `8277` - CRL distribution endpoint

### Volumes

- `/app/data` - Persistent data (database, CA certs, CRLs)
