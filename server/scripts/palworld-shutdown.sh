#!/usr/bin/env bash
set -Eeuo pipefail

if [[ "$#" -ne 0 ]]; then
    echo "[palworld-shutdown] ERROR: Arguments are not allowed." >&2
    exit 1
fi

APP_DIR="/opt/palworld-gcp-infrastructure-server"
SCRIPT_DIR="$APP_DIR/server/scripts"
CONTAINER="palworld-server"
LOCK_FILE="/run/lock/palworld-shutdown.lock"

log() {
    echo "[palworld-shutdown] $*"
}

fail() {
    log "ERROR: $*" >&2
    exit 1
}

if [[ "$(id -u)" -ne 0 ]]; then
    fail "This wrapper must run as root."
fi

for command in docker flock; do
    command -v "$command" >/dev/null 2>&1 ||
        fail "Required command not found: $command"
done

[[ -x "$SCRIPT_DIR/stop-server.sh" ]] ||
    fail "stop-server.sh not found or not executable."

[[ -x "$SCRIPT_DIR/backup.sh" ]] ||
    fail "backup.sh not found or not executable."

exec 9>"$LOCK_FILE"

log "Waiting for shutdown lock..."

flock -w 30 9 ||
    fail "Another shutdown operation is already running."

log "Shutdown lock acquired."

docker inspect "$CONTAINER" >/dev/null 2>&1 ||
    fail "Container $CONTAINER not found."

STATE="$(docker inspect --format '{{.State.Status}}' "$CONTAINER")"

log "Current container state: $STATE"

case "$STATE" in
    running)
        log "Starting graceful shutdown..."
        "$SCRIPT_DIR/stop-server.sh"
        ;;
    exited|dead)
        log "Container already stopped. Skipping graceful shutdown."
        ;;
    *)
        fail "Unexpected container state: $STATE"
        ;;
esac

STATE="$(docker inspect --format '{{.State.Status}}' "$CONTAINER")"

[[ "$STATE" == "exited" || "$STATE" == "dead" ]] ||
    fail "Container did not stop successfully. Current state: $STATE"

log "Starting backup..."
"$SCRIPT_DIR/backup.sh"

log "Shutdown and backup completed successfully."
