# Bitwarden deployment

Official Bitwarden Lite 2026.11.0 is running at https://bitwarden.aiomvp.com.
Compose file: `docker-compose.bitwarden.yml`. Credentials are in
`secrets/bitwarden.env` (mode 0600, ignored by Git).

The account owner should register as `leon.marquardt@gmx.de` and choose their
own master password. SMTP uses `bitwarden@aiomvp.com`; TLS authentication has
been verified. No test email has been sent. Registration is currently enabled
for setup. After the owner registers, set
`globalSettings__disableUserRegistration: "true"` in Compose and run
`docker compose -f docker-compose.bitwarden.yml up -d`.

Traefik handles HTTPS via `traefik/dynamic/bitwarden.yml`. The `/admin` route
is excluded from public routing; the internal Admin service remains enabled
because it initializes and migrates the database. No application ports are
published directly on the host. Clients should select self-hosted and enter
`https://bitwarden.aiomvp.com` as their server URL.

## Data and backups

SQLite, attachments and application keys persist in `bitwarden_data`. Logs
persist in `bitwarden_logs`. Native backups run daily at 02:00 Europe/Berlin,
retaining 32 days, into `backup/bitwarden/` (ignored by Git). These include the
database and application configuration/key ring. Installation and SMTP settings
in `secrets/bitwarden.env` are also included in the weekly external backup.

The first backup was created and its archived SQLite database passed an
integrity check. Account login and vault decryption after restore remain
untested until an account exists. Daily backups remain on the server disk.

The Sunday 03:00 Europe/Berlin cron job runs
`scripts/backup-bitwarden-external.sh` before Nextcloud. It checks the external
drive UUID, creates a fresh native backup, then stores it with the installation/
SMTP settings, Compose file, proxy route and these notes in an encrypted restic
repository at `/mnt/SSD/bitwarden-restic`. It keeps 8 weekly and 12 monthly
snapshots. If the drive is disconnected the weekly job skips both services;
Bitwarden failure does not prevent the Nextcloud backup from being attempted.

The restic password is in `secrets/bitwarden-restic-password`. Preserve a copy
outside this server (not only in this vault): it is required to decrypt the
external backup. It is intentionally not stored on the backup drive.

To list or recover snapshots, set `RESTIC_REPOSITORY=/mnt/SSD/bitwarden-restic`
and `RESTIC_PASSWORD_FILE=/opt/homeserver/secrets/bitwarden-restic-password`,
then use `/opt/homeserver/.local/restic/usr/bin/restic snapshots` or
`restic restore latest --tag bitwarden --target /path/to/private-recovery`.
The recovered `vault.tar.gz` can be restored using Bitwarden Lite
`/restore-db.sh`; restore the settings and deployment files as well.
Do not overwrite a running vault.

The weekly job logs to
`/home/leon/.local/state/nextcloud-backup/weekly.log`.

Manual backup:

```sh
docker exec --user bitwarden bitwarden /backup-db.sh
```

Run a manual backup before upgrades. See the official restore instructions at
https://github.com/bitwarden/self-host/blob/main/bitwarden-lite/backup/README.md.

Password migration from Nextcloud has not been done.
