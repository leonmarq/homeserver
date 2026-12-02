#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
root=/opt/homeserver
drive_uuid=4bf2e271-3d11-425c-99e8-7ecc39cf899a
export RESTIC_REPOSITORY=/mnt/SSD/bitwarden-restic
export RESTIC_PASSWORD_FILE="$root/secrets/bitwarden-restic-password"
restic="$root/.local/restic/usr/bin/restic"
log() { printf '[%s] %s\n' "$(date --iso-8601=seconds)" "$*"; }
if [[ ${1:-} != '' && ${1:-} != --check ]]; then
    echo "Usage: $0 [--check]" >&2
    exit 2
fi
[[ -b /dev/disk/by-uuid/$drive_uuid ]] || { log 'SKIPPED: Bitwarden backup drive is disconnected.'; exit 0; }
timeout 30 stat /mnt/SSD/borg >/dev/null
findmnt -rn -T /mnt/SSD/borg -o TARGET,UUID |
    awk -v uuid="$drive_uuid" '$1 == "/mnt/SSD" && $2 == uuid {found=1} END {exit !found}'
[[ -s "$RESTIC_PASSWORD_FILE" && -r "$root/secrets/bitwarden.env" ]]
[[ $(docker inspect bitwarden --format '{{.State.Running}}') == true ]]
"$restic" cat config >/dev/null
if [[ ${1:-} == --check ]]; then
    log 'CHECK PASSED: Bitwarden, backup drive and encrypted repository are ready.'
    exit 0
fi
mkdir -p "$root/.backup-staging/bitwarden"
exec 8>"$root/.backup-staging/bitwarden/backup.lock"
flock -n 8 || { log 'Another Bitwarden external backup is running.'; exit 1; }
stage="$root/.backup-staging/bitwarden/current"
mkdir -p "$stage"
trap 'rm -rf -- "$stage"' EXIT
log 'Creating a fresh Bitwarden backup.'
started_at=$(date +%s)
docker exec --user bitwarden bitwarden /backup-db.sh
archive=$(docker exec bitwarden sh -c 'ls -t /backups/bitwarden-lite_*.tar.gz | head -1')
[[ "$archive" =~ ^/backups/bitwarden-lite_[0-9]{8}_[0-9]{6}\.tar\.gz$ ]]
modified=$(docker exec bitwarden stat -c %Y "$archive")
[[ "$modified" -ge "$started_at" ]]
docker exec bitwarden cat "$archive" > "$stage/vault.tar.gz"
tar -tzf "$stage/vault.tar.gz" >/dev/null
cp "$root/secrets/bitwarden.env" "$stage/settings.env"
cp "$root/docker-compose.bitwarden.yml" "$stage/docker-compose.bitwarden.yml"
cp "$root/traefik/dynamic/bitwarden.yml" "$stage/traefik.yml"
cp "$root/docs/bitwarden.md" "$stage/restore-notes.md"
log 'Saving encrypted Bitwarden snapshot to the external drive.'
"$restic" backup --tag bitwarden --host "$(hostname -s)" "$stage"
"$restic" forget --tag bitwarden --keep-weekly 8 --keep-monthly 12 --prune
log 'Bitwarden external backup completed successfully.'
