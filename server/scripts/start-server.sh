
#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

ENV_FILE="$PROJECT_ROOT/server/.env"
DATA_MOUNT="/mnt/palworld-data"
COMPOSE_FILE="$PROJECT_ROOT/server/docker/compose.yaml"
COMPOSE_DIR="$PROJECT_ROOT/server/docker"

if [[ ! -f "$ENV_FILE" ]]; then
    echo "ERRO: server/.env não encontrado." >&2
    exit 1
fi

if ! mountpoint -q "$DATA_MOUNT"; then
    echo "ERRO: disco persistente não está montado em $DATA_MOUNT." >&2
    exit 1
fi

if ! docker compose version >/dev/null 2>&1; then
    echo "ERRO: Docker Compose não está disponível." >&2
    exit 1
fi

ENV_FILE="$ENV_FILE" \
    "$PROJECT_ROOT/server/scripts/render-config.sh"

docker compose \
    --project-directory "$COMPOSE_DIR" \
    -f "$COMPOSE_FILE" \
    up -d

echo "Servidor Palworld iniciado."
