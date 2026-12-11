# Galaxy 55 server for Eternaltwin

The multiplayer server of Galaxy 55 (offline port), for Node.js and PostgreSQL. It is the same code as the dedicated server of
the release (`Galaxy55_Serveur.exe`, `server.hl`), compiled to JavaScript by Haxe; everything it keeps goes to PostgreSQL, never
to files.

Players join from the game: Main menu > Multiplayer > Add, address `galaxy55.eternaltwin.org:PORT`.

## What it needs

- Node.js 20.11 or newer.
- PostgreSQL (tested with 17).
- One TCP port reachable from the Internet. It is the game's own protocol over plain TCP, not HTTP, so it cannot go through the
  web reverse proxy. The connection is encrypted by the game (X25519, XSalsa20-Poly1305) and the server has its own Ed25519 key,
  stored in the database.

## Deploying with Katal (Eternaltwin)

The repository is laid out for Katal's automatic deployment of Node applications (`katal/src/etwin/auto.rs`):

- `package.json` and `package-lock.json` at the root (package manager: npm, dependency `pg`, so the channel gets PostgreSQL).
- `build/server.js` is committed: Katal does not compile Haxe. The systemd unit runs `node build/server.js` (the `main` of
  `package.json`) in the repository, with `PORT`; the server reads the rest from the `.env` written by Katal (`DATABASE_URL`,
  `SELF_URL` and the channel `environment`).
- `katal:build` writes `public/index.html`, the page nginx serves on the domain: the address to type in the game, taken from the
  domain (`SELF_URL`) and the game port, and the game version to download.
- `katal:db:sync` (`node build/server.js --db-sync`) creates the missing tables with the admin role. The server itself runs with
  the main role and only reads and writes rows: if the tables are missing, it stops and says to run `--db-sync`.

The game port is `GALAXY55_PORT` (55055 by default), and it must be open to the Internet. The channel's `main_port` is the
HTTP port of the server (`PORT`): Eternaltwin login and the files of the accounts, for the browser version of the game (in
progress). Proposed configuration in `eternaltwin/config`
(`5050x` looked free in the list of internal ports):

`pousty/apps/galaxy55/.json`

    {
      "repository": "https://github.com/eternaltwin/galaxy55.git",
      "lead_discord": "<Discord role of the Galaxy 55 lead>"
    }

`pousty/apps/galaxy55/channels/.json`

    {
      "production": {
        "domain": "galaxy55.eternaltwin.org",
        "https": { "email": "contact@eternaltwin.org" },
        "main_port": 50500,
        "fallback_port": 50501,
        "etwin_uri": "https://eternaltwin.org/",
        "etwin_client_id": "galaxy55_production@clients",
        "package_manager": "npm",
        "ssr": false
      }
    }

`pousty/apps/galaxy55/channels/production.json`

    {
      "release": "<commit of the branch feat/eternaltwin-serveur>",
      "environment": { "GALAXY55_NAME": "Galaxy 55 Eternaltwin" }
    }

The OAuth client and the vault (`secret`, `etwin_client_secret`, `environment`) are required by Katal but not used yet: Eternaltwin
accounts will come later. Once the owner has joined, their player id goes to `environment` as `GALAXY55_OWNER` (see
"Administration").

## Install and run by hand

    npm ci --omit=dev
    GALAXY55_DATABASE_URL=postgres://user:password@host:5432/galaxy55 node build/server.js

With a role that can create tables, the server creates them on the first start; otherwise run `node build/server.js --db-sync`
once with the owner of the schema. `build/server.js` is in the repository and in the release zip `galaxy55-server-node-vX.zip`.

## Settings (environment variables)

They can also be in a `.env` file in the working directory (`KEY=value` lines); variables already set win.

| Variable | Default | |
| --- | --- | --- |
| `GALAXY55_PORT` | `55055` | TCP port of the game |
| `PORT` | `8080` | HTTP port (Katal's `main_port`): `/oauth` (Eternaltwin login) and `/api` (session, status, files of the accounts) |
| `GALAXY55_HTTP_HOST` | `::` | where the HTTP server listens (IPv6 and IPv4; `0.0.0.0` if the system has no IPv6) |
| `SELF_URL`, `ETERNALTWIN_URL`, `ETERNALTWIN_CLIENT_ID`, `ETERNALTWIN_CLIENT_SECRET` | | written by Katal: public address of the game, Eternaltwin and its OAuth client. Without them, Eternaltwin login is off |
| `GALAXY55_WEB_DIR` | | development only: folder served by the HTTP server for the other paths (in production nginx serves `public/`) |
| `GALAXY55_HOST` | `0.0.0.0` | where to listen |
| `GALAXY55_DATABASE_URL` | `DATABASE_URL` | `postgres://user:password@host:port/database`. Without either, the usual `PGHOST`, `PGPORT`, `PGDATABASE`, `PGUSER` and `PGPASSWORD` |
| `GALAXY55_DATABASE_SCHEMA` | `public` | schema of the tables |
| `GALAXY55_NAME` | `Galaxy 55` | server name shown in the game |
| `GALAXY55_OWNER` | | player id of the owner (16 hexadecimal digits, see "Administration") |
| `GALAXY55_FIRST_PLAYER_OWNER` | | `1`: the first player to join becomes the owner, as with the dedicated server of the release |
| `GALAXY55_ADDRESS` | domain of `SELF_URL` and the game port | address shown on the web page (`--web-page`), if the public port is another one |

Commands: `node build/server.js --db-sync` (create the missing tables and exit), `--web-page FILE` (write the web page),
`--import-kubes FOLDER` (see "Administration"), `--help`.

## Database

Tables: `players`, `identities`, `planets`, `planet_edits`, `planet_chests`, `planet_loot`, `meta`, `server_files` and `kubes`;
for the browser version, `web_sessions` (Eternaltwin sessions: the SHA-256 of the cookie, never the cookie itself; 30 days) and
`web_files` (solo games, settings and identity of each account, with the previous version of each file). These two are not
read into memory: each HTTP request queries them.

At start the server reads everything into memory and then never waits for the database: each step of the game is written
after, in order, as one transaction. If PostgreSQL is unreachable, the transactions are kept in memory and written when it comes
back (the log says so). Memory use grows with the terrain the players change.

`server_files` holds what the release server keeps in its folder, by file name: `serveur.json` (options), `cle_serveur.g55` (the
server key: never give it away; if it changes, players are warned that the server is not the same), `gestionnaires.txt`
(owner and managers), `bannis.txt` (banned players), `droits.txt` (creative mode and unlimited licenses) and `kubes.json` (the
numbers of the editor kubes). The lists can be edited with SQL (`UPDATE server_files SET content = ... WHERE name =
'bannis.txt'`): the server reads them again within 2 seconds.

## Administration

- The log shows each player's id when they join: `Alice joins (855a930961f0dfb8, ...)`. The id is given by this server at the
  first join. Put the owner's id in `GALAXY55_OWNER` and restart: the owner names managers, kicks, bans and gives rights in the
  game (Pause > Multiplayer options).
- Without a terminal (as a service), the server reads no commands. With one, the commands of the dedicated server work:
  `help`, `list`, `kick`, `ban`, `unban`, `op`, `deop`, `creative`, `licenses`, `say`, `save`, `stop`.
- Editor kubes (`.kube` files made with the game's kube editor): `node build/server.js --import-kubes FOLDER`, then restart the
  server. A kube with the same name is replaced.

## Logs

Everything goes to the standard output. Chat lines start with `[chat]`; they include private messages.

## Stopping and updating

`SIGTERM` or `SIGINT`: the server tells the players, saves, waits up to 20 seconds for PostgreSQL to have everything and exits
(code 0, or 1 if something could not be written).

Players can only join a server of exactly their game version: update the server with each release of the game (a new commit
with `build/server.js` rebuilt, then its hash as `release` in the Katal channel). The data needs nothing: a new version with new
blocks renumbers what is stored by itself at the first start.

Example of systemd unit, outside Katal:

    [Unit]
    Description=Galaxy 55 server
    After=network-online.target postgresql.service

    [Service]
    WorkingDirectory=/opt/galaxy55-server
    ExecStart=/usr/bin/node build/server.js
    Environment=GALAXY55_PORT=55055
    Environment=GALAXY55_DATABASE_URL=postgres://galaxy55:password@localhost:5432/galaxy55
    Restart=on-failure
    TimeoutStopSec=30

    [Install]
    WantedBy=multi-user.target

## Build

With Haxe 4.3 and the `format` and `hxnodejs` libraries (`haxelib install format`, `haxelib install hxnodejs`), from the root
of the repository:

    haxe port/server_node.hxml          -> build/server.js (commit it: Katal deploys it as is)
    npm ci

or, on Windows, `powershell -File port\tools\package-eternaltwin.ps1 -Version 1.0`, which also makes the zip.

Checks:

- `haxe port/headless/gen_node.hxml` then `node port/out/node/gen.js --check port/headless/gen_ref.txt`: the planets made by
  Node are the reference ones, the same as the game's. The game makes each planet from its seed and the server makes it too, to
  check what players break and place: they have to be identical.
- `haxe port/headless/crypto_test_node.hxml` then `node port/out/node/crypto_test.js`: encryption (RFC test vectors).
- `haxe port/headless/remote_test.hxml` then `hl port/out/remote_test.hl HOST PORT setup state.json`, restart the server, and
  `hl port/out/remote_test.hl HOST PORT check state.json`: three players (HashLink, like the game) on a running server with an
  empty database and `GALAXY55_FIRST_PLAYER_OWNER=1`: chat, a new game, the same terrain as the game, breaking and placing,
  buying and selling, death, a ban, and after the restart that everything is still there.

## License

Same as the repository: see `LICENSE` and `NOTICE`.
