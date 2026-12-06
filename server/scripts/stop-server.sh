#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

ENV_FILE="${ENV_FILE:-$PROJECT_ROOT/server/.env}"
CONTAINER="${CONTAINER:-palworld-server}"
API_BASE="${API_BASE:-http://127.0.0.1:8212/v1/api}"

WAIT_INITIAL="${WAIT_INITIAL:-600}"
WAIT_SECOND="${WAIT_SECOND:-240}"
WAIT_FINAL="${WAIT_FINAL:-60}"

MESSAGE_INITIAL="${MESSAGE_INITIAL:-Servidor sera desligado em 15 minutos. Finalize suas atividades.}"
MESSAGE_SECOND="${MESSAGE_SECOND:-Servidor sera desligado em 5 minutos.}"
MESSAGE_FINAL="${MESSAGE_FINAL:-Servidor sera desligado em 1 minuto. Dirija-se a um local seguro.}"

POLL_ATTEMPTS="${POLL_ATTEMPTS:-60}"
POLL_INTERVAL="${POLL_INTERVAL:-2}"

if [[ ! -f "$ENV_FILE" ]]; then
    echo "ERRO: arquivo .env não encontrado." >&2
    exit 1
fi

set -a
source "$ENV_FILE"
set +a

: "${ADMIN_PASSWORD:?ADMIN_PASSWORD não definido}"

for command in curl docker python3; do
    command -v "$command" >/dev/null 2>&1 || {
        echo "ERRO: comando não encontrado: $command" >&2
        exit 1
    }
done

if ! docker inspect "$CONTAINER" >/dev/null 2>&1; then
    echo "ERRO: container $CONTAINER não encontrado." >&2
    exit 1
fi

CONTAINER_STATE="$(docker inspect --format '{{.State.Status}}' "$CONTAINER")"

if [[ "$CONTAINER_STATE" != "running" ]]; then
    echo "Container não está rodando. Estado: $CONTAINER_STATE" >&2
    exit 1
fi

umask 077
CURL_NETRC="$(mktemp)"

cleanup() {
    rm -f "$CURL_NETRC"
}

trap cleanup EXIT

printf 'machine 127.0.0.1 login admin password %s\n' \
    "$ADMIN_PASSWORD" > "$CURL_NETRC"

api_post() {
    local endpoint="$1"
    local payload="$2"

    curl \
        --silent \
        --show-error \
        --fail-with-body \
        --max-time 30 \
        --netrc-file "$CURL_NETRC" \
        --request POST \
        --header "Content-Type: application/json" \
        --data-binary "$payload" \
        "$API_BASE/$endpoint" >/dev/null
}

json_message() {
    python3 -c '
import json
import sys

print(json.dumps({"message": sys.argv[1]}))
' "$1"
}

echo "[1/5] Enviando aviso inicial."
api_post announce "$(json_message "$MESSAGE_INITIAL")"

sleep "$WAIT_INITIAL"

echo "[2/5] Enviando segundo aviso."
api_post announce "$(json_message "$MESSAGE_SECOND")"

sleep "$WAIT_SECOND"

echo "[3/5] Enviando aviso final."
api_post announce "$(json_message "$MESSAGE_FINAL")"

sleep "$WAIT_FINAL"

echo "[4/5] Salvando o mundo."
api_post save ""

echo "[5/5] Solicitando desligamento gracioso."
api_post shutdown '{"waittime":1,"message":"Servidor encerrando. Ate a proxima!"}'

echo "Aguardando encerramento..."

for ((attempt=1; attempt<=POLL_ATTEMPTS; attempt++)); do
    state="$(docker inspect --format '{{.State.Status}}' "$CONTAINER")"

    if [[ "$state" == "exited" || "$state" == "dead" ]]; then
        echo "Servidor encerrado com sucesso."
        exit 0
    fi

    sleep "$POLL_INTERVAL"
done

echo "ERRO: container não encerrou dentro do prazo." >&2
exit 1