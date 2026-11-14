# Private-server operations

## Deployment

SSH host: `dyn.aiomvp.com`, user `leon`. HTTPS endpoint: `https://dyn.aiomvp.com`. Graph: `knowledge`. The existing Traefik instance routes to the service on the `proxy` Docker network. No container port is published on the host.

Safe configuration lives in the public `/opt/homeserver` repository:

- `omnigraph/compose.yaml`, `Dockerfile`, `.dockerignore`.
- `omnigraph/source/`: deployed schema, queries, and authorization policies.
- `omnigraph/backup.sh`, `verify-backup.py`.
- `traefik/dynamic/omnigraph.yml`: independent HTTPS route.

The authoring source is the Agile Company Knowledge repository on the workstation. Its `deploy/` holds the server deployment files. The homeserver source copy is a deployment artifact; keep it aligned with deployed revisions.

All runtime state is outside the public repo under `/home/leon/.local/share/agile-company-knowledge/`:

- `cluster/`: graph data, history, policies, queries, and cluster ledger.
- `secrets/tokens.json`: mode 0600; credentials for the three actors.
- `backups/`: consistent storage archives.
- `bootstrap.json`: initial deployment receipt.
- backup lock and logs.

The container runs as UID/GID 1000 with a read-only root filesystem, temporary `/tmp`, no Linux capabilities, and limits of two CPUs and 4 GiB RAM. Measure real workloads before resizing. Read ingress is 32 MiB so the deployment-preview route can reserve its 16 MiB plus 1 KiB envelope. Logs rotate at 10 MiB, three files. The storage root inside every server, CLI, and restore container must stay `file:///data`.

Omnigraph CLI and server are pinned together to 0.15.0. The Dockerfile verifies the release archive SHA-256. Review the matching migration guidance before upgrading both. The public container registry refused anonymous access during setup, so the image is built from release binaries.

## Start, stop, and inspect

On the server:

```sh
docker compose -f /opt/homeserver/omnigraph/compose.yaml up -d
docker compose -f /opt/homeserver/omnigraph/compose.yaml ps
docker compose -f /opt/homeserver/omnigraph/compose.yaml logs --tail 50
```

From a client, `curl --fail https://dyn.aiomvp.com/readyz` should report `ready: true`, one ready graph, and no blocked graphs. It requires no credential and reveals no graph records. Graph reads require a valid token and policy permission.

After an abnormal shutdown, inspect the original operation and cluster admission before recovery. A clean shutdown releases writer admission; an unsettled local writer retains it. Never unlock on age alone or replay a timed-out write without reconciliation.

## Schema, queries, and policies

From the authoring repository, after user approval for schema changes:

```sh
omnigraph cluster validate --config .
omnigraph cluster plan --config . --target agile-company --json
omnigraph cluster apply --config . --target agile-company --json
```

Inspect the complete successful plan first. Keep the returned deployment ID for status/recovery; timeout does not cancel deployment. All data review branches must be merged and retired before schema evolution. After a successful deployment, update the public homeserver's source copy to the deployed files. Avoid direct CLI writes to the live storage root; use the HTTPS service.

## Backups and restore checks

The `leon` crontab runs `backup.sh` daily at 03:40 and `verify-backup.py` Sunday at 04:00, in the server's timezone. Existing cron entries are preserved. Backup briefly stops only Omnigraph, requires a clean exit, archives the complete released storage root, checks the archive, and restarts the service. It keeps existing archives; retention pruning is not configured yet.

Run manually on the server:

```sh
bash /opt/homeserver/omnigraph/backup.sh
python3 /opt/homeserver/omnigraph/verify-backup.py
```

The restore check extracts the newest backup to a private temporary directory, mounts it read-only at `/data` in a network-isolated container, and exports all restored entities. It reports their count and a canonical SHA-256. It never replaces live storage. Temporary restore files are removed after checking.

The first verified archive was also copied to `/home/leonmarq/.local/share/agile-company-knowledge/backups/` on the workstation. This is an initial second-machine copy; recurring off-server replication is not configured. Backups exclude bearer tokens; provision fresh tokens after loss of the host or preserve the secret file separately in secure storage.

For disaster recovery, stop all writers and establish I/O quiescence, preserve the damaged root, restore an archive to the configured private runtime directory, and verify its data and admission state before starting one writer. Test reads through HTTPS before reopening writes. Use the matching Omnigraph recovery documentation for uncertain deployments or retained locks.

## Verification on 2026-11-14

- All 11 exported starter entities matched the local graph exactly after migration.
- Four hosted stored queries returned expected results under the reader credential.
- Agent and reader direct-main writes were denied; agent review-branch writes succeeded, and agent merge to main was denied.
- Anonymous graph read returned 401; authenticated MCP initialization succeeded.
- Backup stop/restart succeeded and the service returned healthy.
- Restored export: 11 records, canonical SHA-256 `ec33d9f35cc061f0e210ef0c506df7e4520728428e363a6ed2773e2c536a08c1`, matching the original export.
- Idle memory observed around 12 MiB; this is not a workload benchmark.

The subsequent full source import added searchable passages and unverified historical tasks. Its private verification and fresh backup fingerprints are recorded under `~/Dokumente/Agents/agile-company-knowledge/imports/full-2026-11-14/` on the workstation. The backup verifier now splits JSONL only on newline delimiters, preserving Unicode separators embedded inside strings.
