#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(git rev-parse --show-toplevel)"
cd "$ROOT_DIR"

OUTPUT_DIR="$ROOT_DIR/artifacts/releases"

log() {
  echo "[palworld-release] $1"
}

fail() {
  log "ERROR: $1"
  exit 1
}

REQUIRED_FILES=(
  "server/docker/compose.yaml"
  "server/docker/helper.sh"
  "server/config/PalWorldSettings.ini.example"
  "server/.env.example"
  "server/scripts/start-server.sh"
  "server/scripts/stop-server.sh"
  "server/scripts/backup.sh"
  "server/scripts/restore.sh"
  "server/scripts/render-config.sh"
  "server/scripts/palworld-shutdown.sh"
)

EXECUTABLE_FILES=(
  "server/docker/helper.sh"
  "server/scripts/start-server.sh"
  "server/scripts/stop-server.sh"
  "server/scripts/backup.sh"
  "server/scripts/restore.sh"
  "server/scripts/render-config.sh"
  "server/scripts/palworld-shutdown.sh"
)

for file in "${REQUIRED_FILES[@]}"; do
  [[ -f "$ROOT_DIR/$file" ]] || fail "Missing required file: $file"
done

for file in "${EXECUTABLE_FILES[@]}"; do
  [[ -x "$ROOT_DIR/$file" ]] || fail "Script is not executable: $file"
done

GIT_SHA="$(git rev-parse --short HEAD)"

if [[ -n "$(git status --porcelain --untracked-files=all)" ]]; then
  RELEASE_ID="${GIT_SHA}-dirty-$(date -u +%Y%m%dT%H%M%SZ)"
else
  RELEASE_ID="$GIT_SHA"
fi

RELEASE_DIR="$OUTPUT_DIR/$RELEASE_ID"
ARCHIVE="$RELEASE_DIR/palworld-server.tar.gz"

mkdir -p "$RELEASE_DIR"

log "Creating release: $RELEASE_ID"

tar -czf "$ARCHIVE" \
  --exclude="server/.env" \
  -C "$ROOT_DIR" \
  server

tar -tzf "$ARCHIVE" >/dev/null || fail "Invalid archive."

for file in "${REQUIRED_FILES[@]}"; do
  tar -tzf "$ARCHIVE" | grep -Fxq "$file" || \
    fail "Required file missing from archive: $file"
done

if tar -tzf "$ARCHIVE" | grep -Eq '(^|/)\.env$'; then
  rm -f "$ARCHIVE"
  fail "Environment secret detected in deployment archive."
fi

log "Release package created successfully."
log "Release ID: $RELEASE_ID"
log "Archive: $ARCHIVE"
log "Size: $(du -h "$ARCHIVE" | cut -f1)"
