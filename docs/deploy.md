# Deploying the Stillburn server

How the web test server is run, updated, backed up and checked. Everything here uses placeholders:

| Placeholder | Means |
|---|---|
| `<server>` | the SSH name of the machine (an entry in your `~/.ssh/config`) |
| `<domain>` | the public host name the site is served on |
| `<branch>` | the branch the server tracks (today `move-star`) |

Real host names, addresses, keys and the model provider are kept out of this repository. They live only on the
server, in the settings file below, and in the operator's own notes.

## What runs where

The server is the Node app in `server/` (`server/src/server.js`). It serves the API under `/api/` and the web app
from `web/`, and it keeps everything in one SQLite file. It has no npm dependencies; it needs **Node 22** or later
(it uses `node:sqlite`).

| What | Where on the server |
|---|---|
| Code | `/opt/stillburn`, a shallow clone of `<branch>`, owned by root |
| Settings | `/etc/stillburn/stillburn.env`, mode 600, owned by root |
| Data | `/var/lib/stillburn/stillburn.db` (with its `-wal` and `-shm`), owned by the `stillburn` user |
| Backups | `/var/backups/stillburn/`, mode 700 |
| Service | `stillburn.service` (systemd), run as the `stillburn` user, listening on `127.0.0.1:5280` |
| Proxy | a reverse proxy with TLS in front (Caddy below), the only thing open to the internet |
| Update | `/usr/local/bin/stillburn-update` |

The machine may be shared with other services. Never restart, reconfigure or stop anything that is not Stillburn's,
and change the proxy only as described below.

## First install

On an Ubuntu 24.04 machine with Node 22 and Caddy 2 installed, as root:

```bash
useradd --system --home /nonexistent --shell /usr/sbin/nologin stillburn
git clone --depth 1 --branch <branch> https://github.com/xemaya/stillburn.git /opt/stillburn
install -d -m 700 /etc/stillburn /var/backups/stillburn
install -m 600 /dev/null /etc/stillburn/stillburn.env      # then fill it in (Settings, below)
```

### The service

`/etc/systemd/system/stillburn.service`:

```ini
[Unit]
Description=Stillburn server
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=stillburn
Group=stillburn
WorkingDirectory=/opt/stillburn/server
EnvironmentFile=/etc/stillburn/stillburn.env
ExecStart=/usr/bin/node --disable-warning=ExperimentalWarning src/server.js
Restart=on-failure
RestartSec=3
StateDirectory=stillburn
StateDirectoryMode=0750
UMask=0077
MemoryMax=256M
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectKernelLogs=yes
ProtectControlGroups=yes
ProtectClock=yes
ProtectHostname=yes
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX
RestrictNamespaces=yes
RestrictRealtime=yes
RestrictSUIDSGID=yes
LockPersonality=yes
SystemCallArchitectures=native
CapabilityBoundingSet=

[Install]
WantedBy=multi-user.target
```

```bash
systemctl daemon-reload
systemctl enable --now stillburn
```

`StateDirectory` makes `/var/lib/stillburn` owned by the service user; `ProtectSystem=strict` leaves it the only
place the service can write.

### The proxy

Append one block to `/etc/caddy/Caddyfile` (leave every other block as it is):

```
<domain> {
  encode zstd gzip
  header X-Robots-Tag "noindex, nofollow"
  reverse_proxy 127.0.0.1:5280 {
    header_up X-Forwarded-For {remote_host}
  }
}
```

Before any change to the Caddyfile, back it up, validate, then reload (not restart):

```bash
cp /etc/caddy/Caddyfile /etc/caddy/Caddyfile.bak-$(date +%Y%m%d-%H%M%S)
runuser -u caddy -- caddy validate --config /etc/caddy/Caddyfile
systemctl reload caddy
```

Point `<domain>`'s DNS A record at the machine; Caddy gets the certificate by itself.

### The update script

`/usr/local/bin/stillburn-update` (mode 755):

```sh
#!/bin/sh
# Bring /opt/stillburn to the latest <branch> and restart the service.
set -eu
git -C /opt/stillburn fetch --quiet --depth 1 origin <branch>
git -C /opt/stillburn reset --quiet --hard FETCH_HEAD
systemctl restart stillburn
git -C /opt/stillburn log -1 --format='now at %h %s'
```

## Settings

`/etc/stillburn/stillburn.env` is read by the service at start (`server/src/config.js` is the full list). After
changing it: `systemctl restart stillburn`.

| Setting | Value on the test server | Meaning |
|---|---|---|
| `HOST`, `PORT` | `127.0.0.1`, `5280` | where the app listens; only the proxy reaches it |
| `DB_PATH` | `/var/lib/stillburn/stillburn.db` | the SQLite file |
| `COOKIE_SECURE` | `1` | session cookies only over HTTPS |
| `TRUST_PROXY` | `1` | read the client address from `X-Forwarded-For` (otherwise every phone shares one per-IP limit) |
| `PRINT_INVITE` | `0` | `1` makes a 25-seat dev invitation at every start and logs it; keep it off on a real server |
| `PREVIEW_FREE_LAMPS` | `1` | testers get the next lamp free; **turn it off before the server sells lamps** |
| `LLM_BASE_URL`, `LLM_API_KEY`, `LLM_MODEL`, `LLM_PROVIDER_NAME` | the model | an OpenAI-compatible chat endpoint; without them the app uses its prewritten lines. The provider name is what the privacy notice shows |
| `LLM_REASONING_EFFORT`, `LLM_TIMEOUT_MS`, `LLM_DAILY_CAP` | defaults | effort sent to the model, its timeout, and the model calls a day for everyone (templates after that) |
| `APPLE_BUNDLE_ID`, `APPLE_ROOT_CA_PATH`, `APPLE_ENVIRONMENTS` | unset | App Store purchase checks; while unset the log says "purchases off" |
| `LIMIT_RESTATE`, `LIMIT_READING`, `LIMIT_SESSIONS` | defaults | per-day and per-hour limits |

The key is written only into this file, over SSH standard input, never on a command line or in the repository.

## Updating

1. Run the server tests on the commit you are about to deploy, locally:
   ```bash
   git fetch origin && git worktree add --detach /tmp/sb-deploy origin/<branch>
   (cd /tmp/sb-deploy/server && npm test)
   git worktree remove /tmp/sb-deploy
   ```
2. Back up the database (below).
3. Update and restart:
   ```bash
   ssh <server> stillburn-update
   ```
   The site is down for a few seconds while the service restarts. A page that loads in that moment gets a 502 from
   the proxy.
4. Check it (below).

## Backing up and restoring

The server has no `sqlite3` command, so the database is copied with the service stopped. SQLite folds its
`-wal` file into the main file on a clean stop, so the one file is the whole database.

```bash
ssh <server> 'ts=$(date +%Y%m%d-%H%M%S);
  systemctl stop stillburn;
  cp -a /var/lib/stillburn/stillburn.db /var/backups/stillburn/stillburn-$ts.db;
  systemctl start stillburn;
  ls -la /var/backups/stillburn/'
```

When the backup comes right before an update, skip the `start`: `stillburn-update` restarts the service.

To restore, stop the service, put the backup back as `stillburn.db` (owned by `stillburn`, mode 600), remove the
stale `-wal` and `-shm`, and start it again.

## Checking

```bash
curl -s -o /dev/null -w '%{http_code}\n' https://<domain>/api/health     # 200
ssh <server> 'systemctl is-active stillburn; git -C /opt/stillburn log -1 --format=%h'
ssh <server> 'journalctl -u stillburn -n 20 --no-pager -o cat'
```

The start-up lines say the port, the model, whether purchases are on and whether the free preview lamp is on. On a
shared machine, also check that the other services are still active.

To look into the data without changing it (read-only, as the service user):

```bash
ssh <server> "runuser -u stillburn -- node --disable-warning=ExperimentalWarning -e '
  const { DatabaseSync } = require(\"node:sqlite\");
  const db = new DatabaseSync(\"/var/lib/stillburn/stillburn.db\", { readOnly: true });
  console.log(db.prepare(\"select count(*) users from users\").get());'"
```

## Invitations

Make, list and revoke them as the service user (as root the command would leave root-owned database files):

```bash
ssh <server> 'cd /opt/stillburn/server && runuser -u stillburn -- env DB_PATH=/var/lib/stillburn/stillburn.db \
  BASE_URL=https://<domain> node --disable-warning=ExperimentalWarning scripts/invite.js --uses 10 --label testers'
# --list shows every invitation and its seats; --revoke ABCD-EFGH takes one back
```

A session lasts a year; it lives in the database, so restarts and updates do not sign anyone out. A browser or
phone without its cookie (another browser, a private window, cleared data, a reinstalled app) is asked for an
invitation again.

## Rolling back

Point the clone at the commit that worked, restart, and restore the backup if the data changed shape:

```bash
ssh <server> 'git -C /opt/stillburn fetch --depth 1 origin <commit> && git -C /opt/stillburn reset --hard FETCH_HEAD && systemctl restart stillburn'
```
