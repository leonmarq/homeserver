#!/bin/bash
set -euo pipefail
umask 077

compose_file=/opt/homeserver/omnigraph/compose.yaml
runtime_root=/home/leon/.local/share/agile-company-knowledge
backup_root="$runtime_root/backups"
mkdir -p "$backup_root"
exec 9>"$runtime_root/backup.lock"
flock -n 9 || exit 0

container_id=$(docker compose -f "$compose_file" ps -q omnigraph)
test -n "$container_id"
test "$(docker inspect --format '{{.State.Running}}' "$container_id")" = true
docker compose -f "$compose_file" stop omnigraph
trap 'docker compose -f "$compose_file" start omnigraph' EXIT
test "$(docker inspect --format '{{.State.ExitCode}}' "$container_id")" = 0

archive="$backup_root/cluster-$(date -u +%Y%m%dT%H%M%SZ).tar.gz"
tar -czf "$archive.partial" -C "$runtime_root" cluster
gzip -t "$archive.partial"
mv "$archive.partial" "$archive"
printf 'Backup saved: %s\n' "$archive"
