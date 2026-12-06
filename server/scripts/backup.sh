#!/usr/bin/env bash
set -Eeuo pipefail

DATA_ROOT="${DATA_ROOT:-/mnt/palworld-data}"
SAVE_DIR="$DATA_ROOT/Saved"
CONTAINER="${CONTAINER:-palworld-server}"
BACKUP_PREFIX="${BACKUP_PREFIX:-palworld}"

log() {
    echo "[palworld-backup] $1"
}

fail() {
    log "ERROR: $1" >&2
    exit 1
}

for command in curl python3 tar gzip sha256sum docker; do
    command -v "$command" >/dev/null 2>&1 || \
        fail "Missing command: $command"
done

mountpoint -q "$DATA_ROOT" || \
    fail "Persistent disk is not mounted."

[[ -d "$SAVE_DIR" ]] || \
    fail "Save directory not found: $SAVE_DIR"

docker inspect "$CONTAINER" >/dev/null 2>&1 || \
    fail "Palworld container not found."

CONTAINER_STATE="$(docker inspect --format '{{.State.Status}}' "$CONTAINER")"

if [[ "$CONTAINER_STATE" != "exited" && "$CONTAINER_STATE" != "dead" ]]; then
    fail "Palworld container must be stopped. Current state: $CONTAINER_STATE"
fi

find "$SAVE_DIR" -mindepth 1 -print -quit | grep -q . || \
    fail "Save directory is empty. Refusing to create an empty backup."

BUCKET="$(curl -fsS \
    -H "Metadata-Flavor: Google" \
    "http://metadata.google.internal/computeMetadata/v1/instance/attributes/palworld-backup-bucket")"

[[ -n "$BUCKET" ]] || \
    fail "Backup bucket metadata is missing."

TOKEN_RESPONSE="$(curl -fsS \
    -H "Metadata-Flavor: Google" \
    "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token")"

ACCESS_TOKEN="$(printf '%s' "$TOKEN_RESPONSE" | python3 -c \
    'import json,sys; print(json.load(sys.stdin)["access_token"])')"

unset TOKEN_RESPONSE

[[ -n "$ACCESS_TOKEN" ]] || \
    fail "Unable to obtain service account token."

TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
DATE_PATH="$(date -u +%Y/%m/%d)"

ARCHIVE_NAME="palworld-${TIMESTAMP}.tar.gz"
OBJECT_NAME="${BACKUP_PREFIX}/${DATE_PATH}/${ARCHIVE_NAME}"
CHECKSUM_NAME="${OBJECT_NAME}.sha256"

STAGING_DIR="$(mktemp -d "$DATA_ROOT/.palworld-backup.XXXXXX")"
ARCHIVE="$STAGING_DIR/$ARCHIVE_NAME"
CHECKSUM_FILE="$STAGING_DIR/$ARCHIVE_NAME.sha256"
RESPONSE_FILE="$STAGING_DIR/upload-response.json"

cleanup() {
    rm -rf "$STAGING_DIR"
    unset ACCESS_TOKEN
}

trap cleanup EXIT

log "Creating save archive..."

tar -czf "$ARCHIVE" -C "$DATA_ROOT" Saved
gzip -t "$ARCHIVE"
tar -tzf "$ARCHIVE" >/dev/null

ARCHIVE_SIZE="$(stat -c '%s' "$ARCHIVE")"

[[ "$ARCHIVE_SIZE" -gt 0 ]] || \
    fail "Backup archive is empty."

(
    cd "$STAGING_DIR"
    sha256sum "$ARCHIVE_NAME" > "$CHECKSUM_FILE"
)

upload_object() {
    local object_name="$1"
    local file_path="$2"
    local content_type="$3"
    local encoded_name

    encoded_name="$(python3 -c \
        'import sys,urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""))' \
        "$object_name")"

    curl --silent --show-error --fail-with-body \
        --retry 5 \
        --retry-delay 5 \
        --retry-connrefused \
        --max-time 900 \
        --request POST \
        --header "Authorization: Bearer $ACCESS_TOKEN" \
        --header "Content-Type: $content_type" \
        --data-binary "@$file_path" \
        "https://storage.googleapis.com/upload/storage/v1/b/${BUCKET}/o?uploadType=media&name=${encoded_name}" \
        -o "$RESPONSE_FILE"

    python3 - "$RESPONSE_FILE" "$object_name" "$file_path" <<'PY'
import json
import os
import sys

response_path, expected_name, file_path = sys.argv[1:4]

with open(response_path, encoding="utf-8") as file:
    response = json.load(file)

if response.get("name") != expected_name:
    raise SystemExit("GCS returned an unexpected object name.")

expected_size = os.path.getsize(file_path)

if int(response.get("size", -1)) != expected_size:
    raise SystemExit("GCS uploaded object size does not match.")

if not response.get("generation"):
    raise SystemExit("GCS did not return an object generation.")
PY
}

log "Uploading backup to Cloud Storage..."

upload_object "$OBJECT_NAME" "$ARCHIVE" "application/gzip"

log "Uploading SHA-256 checksum..."

upload_object "$CHECKSUM_NAME" "$CHECKSUM_FILE" "text/plain"

log "Backup completed and verified."
log "Object: gs://$BUCKET/$OBJECT_NAME"
log "Size: $ARCHIVE_SIZE bytes"