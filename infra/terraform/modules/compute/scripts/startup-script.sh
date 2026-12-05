#!/usr/bin/env bash
set -Eeuo pipefail

DISK="/dev/disk/by-id/google-palworld-data"
MOUNT_POINT="/mnt/palworld-data"
FILESYSTEM="ext4"

log() {
  echo "[palworld-storage] $1"
}

fail() {
  log "ERROR: $1"
  exit 1
}

log "Starting data disk configuration..."

# wait for the attached disk.
for attempt in {1..60}; do
  if [[ -b "$DISK" ]]; then
    break
  fi

  sleep 2
done

[[ -b "$DISK" ]] || fail "Data disk not found: $DISK"

# detect existing filesystem.
if EXISTING_FS="$(blkid -p -s TYPE -o value "$DISK" 2>/dev/null)"; then
  [[ "$EXISTING_FS" == "$FILESYSTEM" ]] || \
    fail "Unexpected filesystem: $EXISTING_FS. Expected $FILESYSTEM."

  log "Existing ext4 filesystem detected."
else
  BLKID_STATUS=$?

  [[ "$BLKID_STATUS" -eq 2 ]] || \
    fail "Unable to inspect disk. blkid exit code: $BLKID_STATUS"

  # refuse to format disks containing unknown signatures.
  SIGNATURES="$(wipefs --no-act --noheadings "$DISK" 2>/dev/null || true)"

  [[ -z "${SIGNATURES//[[:space:]]/}" ]] || \
    fail "Existing disk signatures detected. Refusing to format."

  log "Creating ext4 filesystem..."
  mkfs.ext4 -m 1 "$DISK"
fi

# retrieve filesystem UUID.
DISK_UUID="$(blkid -s UUID -o value "$DISK")"

[[ -n "$DISK_UUID" ]] || fail "Unable to retrieve filesystem UUID."

log "Disk UUID: $DISK_UUID"

# create mount point.
mkdir -p "$MOUNT_POINT"

# validate existing fstab entry.
FSTAB_SOURCE="$(awk -v target="$MOUNT_POINT" '$2 == target {print $1}' /etc/fstab)"

if [[ -z "$FSTAB_SOURCE" ]]; then
  log "Adding persistent mount entry."

  echo "UUID=$DISK_UUID $MOUNT_POINT ext4 defaults,nofail 0 2" >> /etc/fstab
elif [[ "$FSTAB_SOURCE" != "UUID=$DISK_UUID" ]]; then
  fail "Conflicting /etc/fstab entry for $MOUNT_POINT."
fi

# mount and verify the expected disk.
if mountpoint -q "$MOUNT_POINT"; then
  MOUNTED_UUID="$(findmnt -n -o UUID --target "$MOUNT_POINT")"

  [[ "$MOUNTED_UUID" == "$DISK_UUID" ]] || \
    fail "Unexpected disk mounted at $MOUNT_POINT."
else
  log "Mounting data disk..."
  mount "$MOUNT_POINT"
fi

# final verification.
MOUNTED_UUID="$(findmnt -n -o UUID --target "$MOUNT_POINT")"

[[ "$MOUNTED_UUID" == "$DISK_UUID" ]] || \
  fail "Final mount verification failed."

log "Data disk mounted successfully at $MOUNT_POINT."
