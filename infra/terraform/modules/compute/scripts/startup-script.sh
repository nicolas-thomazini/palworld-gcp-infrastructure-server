#!/usr/bin/env bash
set -Eeuo pipefail

umask 077

DISK="/dev/disk/by-id/google-palworld-data"
MOUNT_POINT="/mnt/palworld-data"
FILESYSTEM="ext4"

APP_DIR="/opt/palworld-gcp-infrastructure-server"
STATE_DIR="/var/lib/palworld-bootstrap"

log() {
  echo "[palworld-bootstrap] $1"
}

fail() {
  log "ERROR: $1"
  exit 1
}

get_metadata() {
  curl -fsS \
    -H "Metadata-Flavor: Google" \
    "http://metadata.google.internal/computeMetadata/v1/instance/attributes/$1"
}

log "Starting Palworld VM bootstrap..."

# persistent data disk

log "Waiting for persistent data disk..."

for attempt in {1..60}; do
  [[ -b "$DISK" ]] && break
  sleep 2
done

[[ -b "$DISK" ]] || fail "Data disk not found: $DISK"

if EXISTING_FS="$(blkid -p -s TYPE -o value "$DISK" 2>/dev/null)"; then
  [[ "$EXISTING_FS" == "$FILESYSTEM" ]] || \
    fail "Unexpected filesystem: $EXISTING_FS"

  log "Existing ext4 filesystem detected."
else
  BLKID_STATUS=$?

  [[ "$BLKID_STATUS" -eq 2 ]] || \
    fail "Unable to inspect disk. blkid exit code: $BLKID_STATUS"

  SIGNATURES="$(wipefs --no-act --noheadings "$DISK" 2>/dev/null || true)"

  [[ -z "${SIGNATURES//[[:space:]]/}" ]] || \
    fail "Unknown disk signatures detected. Refusing to format."

  log "Creating ext4 filesystem..."
  mkfs.ext4 -m 1 "$DISK"
fi

DISK_UUID="$(blkid -s UUID -o value "$DISK")"
[[ -n "$DISK_UUID" ]] || fail "Unable to retrieve disk UUID."

mkdir -p "$MOUNT_POINT"

FSTAB_SOURCE="$(awk -v target="$MOUNT_POINT" '$2 == target {print $1}' /etc/fstab)"

if [[ -z "$FSTAB_SOURCE" ]]; then
  log "Adding persistent fstab entry."
  echo "UUID=$DISK_UUID $MOUNT_POINT ext4 defaults,nofail 0 2" >> /etc/fstab
elif [[ "$FSTAB_SOURCE" != "UUID=$DISK_UUID" ]]; then
  fail "Conflicting fstab entry for $MOUNT_POINT."
fi

if mountpoint -q "$MOUNT_POINT"; then
  MOUNTED_UUID="$(findmnt -n -o UUID --target "$MOUNT_POINT")"
  [[ "$MOUNTED_UUID" == "$DISK_UUID" ]] || \
    fail "Unexpected disk mounted at $MOUNT_POINT."
else
  mount "$MOUNT_POINT"
fi

MOUNTED_UUID="$(findmnt -n -o UUID --target "$MOUNT_POINT")"
[[ "$MOUNTED_UUID" == "$DISK_UUID" ]] || \
  fail "Final mount verification failed."

log "Persistent data disk mounted successfully."

# Palworld save directory permissions

log "Preparing Palworld save directory permissions..."

install -d -o 999 -g 999 -m 0770 "$MOUNT_POINT/Saved"

log "Palworld save directory permissions configured."

# docker Engine, Compose and required utilities

if ! command -v docker >/dev/null 2>&1 || \
   ! docker compose version >/dev/null 2>&1; then

  log "Installing Docker Engine and Compose..."

  apt-get update

  DEBIAN_FRONTEND=noninteractive apt-get install -y \
    docker.io \
    docker-compose-v2 \
    ca-certificates \
    curl \
    python3 \
    tar \
    iptables \
    sudo
fi

if ! command -v iptables >/dev/null 2>&1 || \
   ! command -v visudo >/dev/null 2>&1; then

  apt-get update

  DEBIAN_FRONTEND=noninteractive apt-get install -y \
    iptables \
    sudo
fi

systemctl enable --now docker

# metadata server access protection

ensure_firewall_rule() {
  local binary="$1"
  local chain="$2"
  shift 2

  if ! "$binary" -w -C "$chain" "$@" 2>/dev/null; then
    "$binary" -w -I "$chain" 1 "$@" || \
      fail "Unable to configure metadata firewall rule in $chain."
  fi
}

configure_metadata_access_protection() {
  log "Configuring metadata server access protection..."

  iptables -w -S DOCKER-USER >/dev/null 2>&1 || \
    fail "Docker DOCKER-USER chain not found."

  # Containers using Docker bridge networking cannot access VM metadata.
  ensure_firewall_rule iptables DOCKER-USER \
    -d 169.254.169.254/32 \
    -j DROP

  # Defensive IPv6 protection, when IPv6 filtering is available.
  if command -v ip6tables >/dev/null 2>&1; then
    if ip6tables -w -S DOCKER-USER >/dev/null 2>&1; then
      ensure_firewall_rule ip6tables DOCKER-USER \
        -d fd20:ce::254/128 \
        -j DROP
    fi
  fi

  log "Metadata server access protection configured."
}

configure_metadata_access_protection

docker compose version >/dev/null 2>&1 || \
  fail "Docker Compose installation failed."

log "Docker and Compose are ready."

# deployment metadata and credentials

PROJECT_ID="$(get_metadata "palworld-project-id")"
DEPLOYMENT_BUCKET="$(get_metadata "palworld-deployment-bucket")"
DEPLOYMENT_OBJECT="$(get_metadata "palworld-deployment-object")"
SECRET_ID="$(get_metadata "palworld-secret-id")"

[[ -n "$PROJECT_ID" ]] || fail "Project ID metadata is missing."
[[ -n "$DEPLOYMENT_BUCKET" ]] || fail "Deployment bucket metadata is missing."
[[ -n "$DEPLOYMENT_OBJECT" ]] || fail "Deployment object metadata is missing."
[[ -n "$SECRET_ID" ]] || fail "Secret ID metadata is missing."

install -d -m 0700 "$STATE_DIR"
mkdir -p "$APP_DIR"

CURRENT_RELEASE=""
if [[ -f "$STATE_DIR/deployment-object" ]]; then
  CURRENT_RELEASE="$(cat "$STATE_DIR/deployment-object")"
fi

RELEASE_CHANGED=false

if [[ "$CURRENT_RELEASE" != "$DEPLOYMENT_OBJECT" ]]; then
  RELEASE_CHANGED=true
  log "A new deployment release was detected."
fi

# obtain VM service account access token

log "Obtaining VM service account access token..."

TOKEN_RESPONSE="$(curl -fsS \
  -H "Metadata-Flavor: Google" \
  "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token")"

ACCESS_TOKEN="$(printf '%s' "$TOKEN_RESPONSE" | python3 -c \
  'import json,sys; print(json.load(sys.stdin)["access_token"])')"

unset TOKEN_RESPONSE

[[ -n "$ACCESS_TOKEN" ]] || fail "Unable to obtain access token."

# download and extract deployment package

if [[ "$RELEASE_CHANGED" == true ]]; then
  log "Downloading deployment package..."

  TEMP_DIR="$(mktemp -d)"
  trap 'rm -rf "$TEMP_DIR"' EXIT

  ENCODED_OBJECT="$(python3 -c \
    'import sys,urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""))' \
    "$DEPLOYMENT_OBJECT")"

  curl -fsS --retry 5 --retry-delay 3 \
    -H "Authorization: Bearer $ACCESS_TOKEN" \
    "https://storage.googleapis.com/storage/v1/b/${DEPLOYMENT_BUCKET}/o/${ENCODED_OBJECT}?alt=media" \
    -o "$TEMP_DIR/release.tar.gz"

  tar -tzf "$TEMP_DIR/release.tar.gz" | grep -q '^server/' || \
    fail "Deployment archive does not contain the server/ directory."

  tar -xzf "$TEMP_DIR/release.tar.gz" -C "$APP_DIR"

  [[ -f "$APP_DIR/server/docker/compose.yaml" ]] || \
    fail "Docker Compose file missing from deployment."

  [[ -f "$APP_DIR/server/scripts/start-server.sh" ]] || \
    fail "Start script missing from deployment."

  [[ -f "$APP_DIR/server/scripts/stop-server.sh" ]] || \
    fail "Stop script missing from deployment."

  [[ -f "$APP_DIR/server/scripts/backup.sh" ]] || \
    fail "Backup script missing from deployment."

  [[ -f "$APP_DIR/server/scripts/palworld-shutdown.sh" ]] || \
    fail "Shutdown wrapper missing from deployment."

  chmod +x "$APP_DIR/server/scripts/"*.sh
  chmod +x "$APP_DIR/server/docker/helper.sh"

  printf '%s' "$DEPLOYMENT_OBJECT" > "$STATE_DIR/deployment-object.tmp"
  mv "$STATE_DIR/deployment-object.tmp" "$STATE_DIR/deployment-object"

  log "Deployment package installed."
fi

# retrieve environment secret

log "Retrieving server configuration from Secret Manager..."

SECRET_RESPONSE="$STATE_DIR/secret-response.json"
ENV_TEMP="$APP_DIR/server/.env.tmp"
ENV_FILE="$APP_DIR/server/.env"

curl -fsS --retry 5 --retry-delay 3 \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  "https://secretmanager.googleapis.com/v1/projects/${PROJECT_ID}/secrets/${SECRET_ID}/versions/latest:access" \
  -o "$SECRET_RESPONSE"

chmod 600 "$SECRET_RESPONSE"

python3 - "$SECRET_RESPONSE" "$ENV_TEMP" <<'PY'
import base64
import json
import os
import sys

response_path, output_path = sys.argv[1:3]

with open(response_path, "r", encoding="utf-8") as file:
    response = json.load(file)

payload = response.get("payload", {}).get("data")

if not payload:
    raise SystemExit("Secret Manager returned an empty payload.")

content = base64.b64decode(payload, validate=True)

with open(output_path, "wb") as file:
    file.write(content)

os.chmod(output_path, 0o600)
PY

mv "$ENV_TEMP" "$ENV_FILE"
rm -f "$SECRET_RESPONSE"

unset ACCESS_TOKEN

grep -q '^SERVER_PASSWORD=' "$ENV_FILE" || \
  fail "SERVER_PASSWORD missing from secret."

grep -q '^ADMIN_PASSWORD=' "$ENV_FILE" || \
  fail "ADMIN_PASSWORD missing from secret."

log "Server configuration retrieved securely."

# install restricted Palworld shutdown wrapper

log "Installing restricted shutdown wrapper..."

install -o root -g root -m 0755 \
  "$APP_DIR/server/scripts/palworld-shutdown.sh" \
  /usr/local/sbin/palworld-shutdown

# allow the Cloud Run shutdown identity to execute only the restricted wrapper.

install -d -o root -g root -m 0755 /etc/sudoers.d

printf '%s\n' \
  'sa_112652279563821104777 ALL=(root) NOPASSWD: /usr/local/sbin/palworld-shutdown' \
  > /etc/sudoers.d/palworld-shutdown

chmod 0440 /etc/sudoers.d/palworld-shutdown

visudo -cf /etc/sudoers.d/palworld-shutdown ||
  fail "Invalid sudoers configuration."

log "Restricted shutdown wrapper installed."

# start Palworld

log "Starting Palworld..."

"$APP_DIR/server/scripts/start-server.sh"

log "Palworld VM bootstrap completed successfully."
