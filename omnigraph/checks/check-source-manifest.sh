#!/bin/sh
set -eu
umask 077
runtime_root="$HOME/.local/share/agile-company-knowledge"
checks="$runtime_root/checks"
checker="$HOME/.local/bin/omnigraph-ingest-server"
max_age_hours=36
mkdir -p "$checks/reports"
work_dir=$(mktemp -d "$checks/check-XXXXXXXX")
trap 'rm -rf -- "$work_dir"' EXIT HUP INT TERM
status=0
"$checker" --all --manifest "$checks/workstation-manifest.json" \
    --max-age-hours "$max_age_hours" --output "$work_dir/report.json" || status=$?
if [ -f "$work_dir/report.json" ]; then
    report="$checks/reports/$(date -u +%Y%m%dT%H%M%SZ)-$$.json"
    mv "$work_dir/report.json" "$report"
    cp "$report" "$work_dir/latest.json"
    mv "$work_dir/latest.json" "$checks/latest.json"
fi
exit "$status"
