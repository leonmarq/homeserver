#!/usr/bin/env bash
set -Eeuo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# Scheduled by leon's crontab at 03:00 Sunday, Europe/Berlin.
drive_uuid=4bf2e271-3d11-425c-99e8-7ecc39cf899a
backup_path=/mnt/SSD
master=nextcloud-aio-mastercontainer
state_dir=/home/leon/.local/state/nextcloud-backup
log() { printf '[%s] %s\n' "$(date --iso-8601=seconds)" "$*"; }
skip() { log "SKIPPED: $*"; exit 0; }

if [[ ${1:-} != '' && ${1:-} != --check ]]; then
    echo "Usage: $0 [--check]" >&2
    exit 2
fi
mkdir -p "$state_dir"
exec 9>"$state_dir/weekly.lock"
flock -n 9 || skip 'Another weekly backup is running.'

# Check presence before touching the automount, then verify the actual mounted
# filesystem. An empty directory on the system disk must never be used instead.
[[ -b /dev/disk/by-uuid/$drive_uuid ]] || skip 'Backup drive is disconnected.'
timeout 30 stat "$backup_path/borg" >/dev/null 2>&1 || skip 'Backup repository is unavailable.'
findmnt -rn -T "$backup_path/borg" -o TARGET,UUID |
    awk -v path="$backup_path" -v uuid="$drive_uuid" '$1 == path && $2 == uuid {found=1} END {exit !found}' ||
    skip 'The expected backup drive is not mounted at /mnt/SSD.'

[[ $(docker inspect "$master" --format '{{.State.Running}}') == true ]] || skip 'Nextcloud AIO is not running.'
[[ $(docker inspect nextcloud-aio-borgbackup --format '{{.State.Running}}') == false ]] || skip 'A backup or restore is already running.'
if docker exec "$master" test -f /mnt/docker-aio-config/data/daily_backup_running; then
    skip 'Another AIO maintenance operation is running.'
fi
if [[ ${1:-} == --check ]]; then
    bash /opt/homeserver/scripts/backup-bitwarden-external.sh --check
    log 'CHECK PASSED: correct backup drive and repository are available; no backup started.'
    exit 0
fi

bitwarden_status=0
if ! bash /opt/homeserver/scripts/backup-bitwarden-external.sh; then
    log 'ERROR: Bitwarden backup failed; continuing with Nextcloud.'
    bitwarden_status=1
fi

log 'Starting weekly Nextcloud backup.'
started_at=$(date +%s)
docker exec --env DAILY_BACKUP=1 --env START_CONTAINERS=1 --env AUTOMATIC_UPDATES=0 \
    --env SEND_SUCCESS_NOTIFICATIONS=1 "$master" /daily-backup.sh
# AIO's wrapper does not reliably propagate the backup container exit status.
finished_at=$(docker inspect nextcloud-aio-borgbackup --format '{{.State.FinishedAt}}')
exit_code=$(docker inspect nextcloud-aio-borgbackup --format '{{.State.ExitCode}}')
if [[ $(date -d "$finished_at" +%s) -lt $started_at || $exit_code != 0 ]]; then
    log "ERROR: no new successful backup was recorded (exit code $exit_code)."
    exit 1
fi
log 'Weekly Nextcloud backup completed successfully.'
exit "$bitwarden_status"
