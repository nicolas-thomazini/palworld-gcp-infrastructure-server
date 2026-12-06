
#!/usr/bin/env bash
set -Eeuo pipefail

DATA_ROOT="${DATA_ROOT:-/mnt/palworld-data}"
SAVE_DIR="$DATA_ROOT/Saved"
CONTAINER="${CONTAINER:-palworld-server}"

log() {
    echo "[palworld-restore] $1"
}

fail() {
    log "ERROR: $1" >&2
    exit 1
}

if [[ "$#" -ne 1 ]]; then
    echo "Usage: $0 gs://BUCKET/OBJECT_NAME" >&2
    exit 2
fi

for command in curl python3 tar gzip sha256sum docker; do
    command -v "$command" >/dev/null 2>&1 || \
        fail "Missing command: $command"
done

mountpoint -q "$DATA_ROOT" || \
    fail "Persistent disk is not mounted."

BACKUP_URI="$1"

case "$BACKUP_URI" in
    gs://*) ;;
    *) fail "Expected gs://BUCKET/OBJECT_NAME" ;;
esac

URI_WITHOUT_SCHEME="${BACKUP_URI#gs://}"
BUCKET="${URI_WITHOUT_SCHEME%%/*}"
OBJECT_NAME="${URI_WITHOUT_SCHEME#*/}"

[[ -n "$BUCKET" && -n "$OBJECT_NAME" ]] || \
    fail "Invalid backup URI."

EXPECTED_BUCKET="$(curl -fsS \
    -H "Metadata-Flavor: Google" \
    "http://metadata.google.internal/computeMetadata/v1/instance/attributes/palworld-backup-bucket")"

[[ "$BUCKET" == "$EXPECTED_BUCKET" ]] || \
    fail "Unexpected backup bucket."

if docker inspect "$CONTAINER" >/dev/null 2>&1; then
    STATE="$(docker inspect --format '{{.State.Status}}' "$CONTAINER")"

    if [[ "$STATE" != "exited" && "$STATE" != "dead" ]]; then
        fail "Palworld container must be stopped. Current state: $STATE"
    fi
fi

TOKEN_RESPONSE="$(curl -fsS \
    -H "Metadata-Flavor: Google" \
    "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token")"

ACCESS_TOKEN="$(printf '%s' "$TOKEN_RESPONSE" | python3 -c \
    'import json,sys; print(json.load(sys.stdin)["access_token"])')"

unset TOKEN_RESPONSE

[[ -n "$ACCESS_TOKEN" ]] || \
    fail "Unable to obtain access token."

STAGING_DIR="$(mktemp -d "$DATA_ROOT/.palworld-restore.XXXXXX")"
ARCHIVE="$STAGING_DIR/${OBJECT_NAME##*/}"
CHECKSUM_FILE="$ARCHIVE.sha256"
EXTRACT_DIR="$STAGING_DIR/extracted"

cleanup() {
    rm -rf "$STAGING_DIR"
    unset ACCESS_TOKEN
}

trap cleanup EXIT

download_object() {
    local object="$1"
    local destination="$2"
    local encoded

    encoded="$(python3 -c \
        'import sys,urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""))' \
        "$object")"

    curl --silent --show-error --fail-with-body \
        --retry 5 \
        --retry-delay 5 \
        --retry-connrefused \
        --max-time 900 \
        -H "Authorization: Bearer $ACCESS_TOKEN" \
        "https://storage.googleapis.com/storage/v1/b/${BUCKET}/o/${encoded}?alt=media" \
        -o "$destination"
}

log "Downloading backup..."
download_object "$OBJECT_NAME" "$ARCHIVE"

log "Downloading checksum..."
download_object "${OBJECT_NAME}.sha256" "$CHECKSUM_FILE"

log "Verifying SHA-256..."

python3 - "$CHECKSUM_FILE" "$(basename "$ARCHIVE")" <<'PY'
import re
import sys

path, expected_name = sys.argv[1:3]

with open(path, encoding="utf-8") as file:
    content = file.read().strip()

match = re.fullmatch(r"([a-fA-F0-9]{64})  (.+)", content)

if not match:
    raise SystemExit("Invalid checksum file format.")

if match.group(2) != expected_name:
    raise SystemExit("Checksum filename does not match archive.")
PY

(
    cd "$STAGING_DIR"
    sha256sum --check --status "$CHECKSUM_FILE"
) || fail "Checksum verification failed."

gzip -t "$ARCHIVE" || fail "Invalid gzip archive."

log "Validating archive contents..."

python3 - "$ARCHIVE" <<'PY'
import pathlib
import sys
import tarfile

MAX_TOTAL_SIZE = 50 * 1024**3

with tarfile.open(sys.argv[1], "r:gz") as archive:
    members = archive.getmembers()

    if not members:
        raise SystemExit("Empty archive.")

    total_size = 0

    for member in members:
        path = pathlib.PurePosixPath(member.name)

        if path.is_absolute() or ".." in path.parts:
            raise SystemExit("Unsafe archive path.")

        if not path.parts or path.parts[0] != "Saved":
            raise SystemExit("Unexpected archive content.")

        if not (member.isfile() or member.isdir()):
            raise SystemExit("Unsupported archive entry.")

        if member.isfile():
            total_size += member.size

        if total_size > MAX_TOTAL_SIZE:
            raise SystemExit("Archive exceeds maximum allowed size.")
PY

mkdir -p "$EXTRACT_DIR"

tar --no-same-owner --no-same-permissions \
    -xzf "$ARCHIVE" -C "$EXTRACT_DIR"

[[ -d "$EXTRACT_DIR/Saved" ]] || \
    fail "Saved directory missing."

log "Setting Palworld save ownership..."

chown -R 999:999 "$EXTRACT_DIR/Saved"
chmod 0770 "$EXTRACT_DIR/Saved"

log "Save ownership configured."

TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
PREVIOUS_DIR="$DATA_ROOT/Saved.pre-restore-$TIMESTAMP"
ROLLBACK_REQUIRED=false

if [[ -e "$SAVE_DIR" ]]; then
    mv "$SAVE_DIR" "$PREVIOUS_DIR"
    ROLLBACK_REQUIRED=true
    log "Previous saves preserved at $PREVIOUS_DIR"
fi

if ! mv "$EXTRACT_DIR/Saved" "$SAVE_DIR"; then
    if [[ "$ROLLBACK_REQUIRED" == true ]]; then
        mv "$PREVIOUS_DIR" "$SAVE_DIR" || \
            fail "CRITICAL: restore and rollback both failed. Previous saves remain at $PREVIOUS_DIR."
    fi

    fail "Restore failed. Previous saves restored."
fi

unset ACCESS_TOKEN

log "Restore completed successfully."
log "Restored: gs://$BUCKET/$OBJECT_NAME"
