#!/usr/bin/env bash
set -euo pipefail

MODE="docker"
DB="postgres"
CHANNEL="stable"
INSTALL_DIR="/opt/colynex"
MANIFEST_URL="${COLYNEX_MANIFEST_URL:-https://raw.githubusercontent.com/MrGreullr/colynex-releases/main/manifest.json}"
CONN_STR=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --mode) MODE="$2"; shift 2 ;;
    --db) DB="$2"; shift 2 ;;
    --channel) CHANNEL="$2"; shift 2 ;;
    --dir) INSTALL_DIR="$2"; shift 2 ;;
    --conn) CONN_STR="$2"; shift 2 ;;
    --manifest) MANIFEST_URL="$2"; shift 2 ;;
    *) echo "Unknown argument: $1"; exit 1 ;;
  esac
done

if [[ "$DB" != "postgres" && "$DB" != "sqlserver" ]]; then
  echo "Error: --db must be 'postgres' or 'sqlserver' (SQLite is not supported)."
  exit 1
fi

echo "=========================================================="
echo " Colynex Enterprise Installer (Mode: $MODE | DB: $DB | Channel: $CHANNEL)"
echo "=========================================================="

mkdir -p "$INSTALL_DIR"
ENV_FILE="$INSTALL_DIR/.env"

if [[ ! -f "$ENV_FILE" ]]; then
  JWT_SECRET=$(openssl rand -base64 48 | tr -d '\n')
  ENC_KEY=$(openssl rand -base64 32 | tr -d '\n')
  DB_PASS=$(openssl rand -hex 16)

  if [[ "$DB" == "sqlserver" ]]; then
    PROVIDER="SqlServer"
    DEFAULT_CONN="${CONN_STR:-Server=localhost,1433;Database=ColynexDb;User Id=sa;Password=${DB_PASS};TrustServerCertificate=True;}"
  else
    PROVIDER="PostgreSQL"
    if [[ "$MODE" == "docker" ]]; then
      DEFAULT_CONN="${CONN_STR:-Host=postgres;Port=5432;Database=colynex;Username=colynex;Password=${DB_PASS}}"
    else
      DEFAULT_CONN="${CONN_STR:-Host=localhost;Port=5432;Database=colynex;Username=colynex;Password=${DB_PASS}}"
    fi
  fi

  cat > "$ENV_FILE" <<EOF
ASPNETCORE_ENVIRONMENT=Production
DatabaseProvider=${PROVIDER}
DatabaseSettings__Provider=${PROVIDER}
ConnectionStrings__DefaultConnection=${DEFAULT_CONN}
ConnectionStrings__ProdDefaultConnection=${DEFAULT_CONN}
ConnectionStrings__ProdPostgresConnection=${DEFAULT_CONN}
Jwt__Secret=${JWT_SECRET}
SecuritySettings__EncryptionKey=${ENC_KEY}
EncryptionKey=${ENC_KEY}
ControlPlaneSettings__Enabled=true
ControlPlaneSettings__BaseUrl=https://colynex-control-plane.runasp.net
ControlPlaneSettings__HeartbeatIntervalMinutes=360
POSTGRES_USER=colynex
POSTGRES_PASSWORD=${DB_PASS}
POSTGRES_DB=colynex
SystemUpdates__ManifestUrl=${MANIFEST_URL}
EOF
  chmod 600 "$ENV_FILE"
  echo "[1/3] Generated secure .env at $ENV_FILE"
else
  echo "[1/3] Preserving existing $ENV_FILE"
fi

if [[ "$MODE" == "docker" ]]; then
  TAG="latest"
  [[ "$CHANNEL" == "canary" ]] && TAG="canary"

  cat > "$INSTALL_DIR/docker-compose.yml" <<EOF
services:
  postgres:
    image: postgres:17-alpine
    restart: unless-stopped
    environment:
      POSTGRES_USER: \${POSTGRES_USER:-colynex}
      POSTGRES_PASSWORD: \${POSTGRES_PASSWORD}
      POSTGRES_DB: \${POSTGRES_DB:-colynex}
    volumes:
      - colynex_pgdata:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U colynex"]
      interval: 5s
      timeout: 5s
      retries: 10

  colynex:
    image: ghcr.io/mrgreullr/colynex:${TAG}
    restart: unless-stopped
    env_file: .env
    ports:
      - "8080:8080"
    depends_on:
      postgres:
        condition: service_healthy
    volumes:
      - colynex_media:/app/media
      - colynex_logs:/app/Logs
      - colynex_dpkeys:/root/.aspnet/DataProtection-Keys

volumes:
  colynex_pgdata:
  colynex_media:
  colynex_logs:
  colynex_dpkeys:
EOF
  echo "[2/3] Pulling container images and starting stack..."
  (cd "$INSTALL_DIR" && docker compose pull && docker compose up -d)
  echo "[3/3] Colynex is running! Access it on http://localhost:8080"
  exit 0
fi

# Local / VPS binary install
echo "[2/3] Fetching release manifest from $MANIFEST_URL..."
MANIFEST_JSON=$(curl -fsSL "$MANIFEST_URL")
ASSET_URL=$(echo "$MANIFEST_JSON" | python3 -c "import sys, json; d=json.load(sys.stdin); print(d['channels']['$CHANNEL']['assets']['linux-x64']['url'])")
ASSET_SHA=$(echo "$MANIFEST_JSON" | python3 -c "import sys, json; d=json.load(sys.stdin); print(d['channels']['$CHANNEL']['assets']['linux-x64']['sha256'])")

TMP_TAR="/tmp/colynex-linux-x64.tar.gz"
curl -fsSL "$ASSET_URL" -o "$TMP_TAR"
echo "$ASSET_SHA  $TMP_TAR" | sha256sum -c -
tar -xzf "$TMP_TAR" -C "$INSTALL_DIR"
rm -f "$TMP_TAR"

if [[ "$MODE" == "vps" ]] && command -v systemctl >/dev/null 2>&1; then
  cat > /etc/systemd/system/colynex.service <<EOF
[Unit]
Description=Colynex Enterprise Server
After=network.target

[Service]
Type=simple
WorkingDirectory=${INSTALL_DIR}
EnvironmentFile=${INSTALL_DIR}/.env
ExecStart=${INSTALL_DIR}/Colynex.Server --urls http://0.0.0.0:8080
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
  systemctl daemon-reload
  systemctl enable --now colynex
  echo "[3/3] Colynex installed and started as systemd service 'colynex' on port 8080."
else
  echo "[3/3] Colynex binaries installed to $INSTALL_DIR. Start with: cd $INSTALL_DIR && ./Colynex.Server"
fi
