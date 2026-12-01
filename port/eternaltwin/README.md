# Galaxy 55 server for Eternaltwin

The multiplayer server of Galaxy 55 (offline port), for Node.js and PostgreSQL. It is the same code as the dedicated server of
the release (`Galaxy55_Serveur.exe`, `server.hl`), compiled to JavaScript by Haxe; everything it keeps goes to PostgreSQL, never
to files.

Players join from the game: Main menu > Multiplayer > Add, address `galaxy55.eternaltwin.org:PORT`.

## What it needs

- Node.js 20.11 or newer.
- PostgreSQL (tested with 17). The server creates its tables on the first start.
- One TCP port reachable from the Internet (55055 unless changed). It is the game's own protocol over plain TCP, not HTTP, so
  it cannot go through the web reverse proxy. The connection is encrypted by the game (X25519, XSalsa20-Poly1305) and the
  server has its own Ed25519 key, stored in the database.

## Install and run

    npm ci --omit=dev
    GALAXY55_DATABASE_URL=postgres://user:password@host:5432/galaxy55 node server.js

`server.js` is built from the repository (see "Build" below) or taken from the release zip `galaxy55-server-node-vX.zip`.

## Settings (environment variables)

| Variable | Default | |
| --- | --- | --- |
| `GALAXY55_PORT` | `55055` | TCP port of the game |
| `GALAXY55_HOST` | `0.0.0.0` | where to listen |
| `GALAXY55_DATABASE_URL` | | `postgres://user:password@host:port/database`. Without it, the usual `PGHOST`, `PGPORT`, `PGDATABASE`, `PGUSER` and `PGPASSWORD` |
| `GALAXY55_DATABASE_SCHEMA` | `public` | schema of the tables (created if missing) |
| `GALAXY55_NAME` | `Galaxy 55` | server name shown in the game |
| `GALAXY55_OWNER` | | player id of the owner (16 hexadecimal digits, see "Administration") |
| `GALAXY55_FIRST_PLAYER_OWNER` | | `1`: the first player to join becomes the owner, as with the dedicated server of the release |

## Database

Tables: `players`, `identities`, `planets`, `planet_edits`, `planet_chests`, `planet_loot`, `meta`, `server_files` and `kubes`.

At start the server reads everything into memory and then never waits for the database: each step of the game is written
after, in order, as one transaction. If PostgreSQL is unreachable, the transactions are kept in memory and written when it comes
back (the log says so). Memory use grows with the terrain the players change.

`server_files` holds what the release server keeps in its folder, by file name: `serveur.json` (options), `cle_serveur.g55` (the
server key: never give it away; if it changes, players are warned that the server is not the same), `gestionnaires.txt`
(owner and managers), `bannis.txt` (banned players), `droits.txt` (creative mode and unlimited licenses) and `kubes.json` (the
numbers of the editor kubes). The lists can be edited with SQL (`UPDATE server_files SET content = ... WHERE name =
'bannis.txt'`): the server reads them again within 2 seconds.

## Administration

- The log shows each player's id when they join: `Alice joins (855a930961f0dfb8, ...)`. Put the owner's id in
  `GALAXY55_OWNER` and restart: the owner names managers, kicks, bans and gives rights in the game (Pause > Multiplayer
  options).
- Without a terminal (as a service), the server reads no commands. With one, the commands of the dedicated server work:
  `help`, `list`, `kick`, `ban`, `unban`, `op`, `deop`, `creative`, `licenses`, `say`, `save`, `stop`.
- Editor kubes (`.kube` files made with the game's kube editor): `node server.js --import-kubes FOLDER`, then restart the
  server. A kube with the same name is replaced.

## Logs

Everything goes to the standard output. Chat lines start with `[chat]`; they include private messages.

## Stopping and updating

`SIGTERM` or `SIGINT`: the server tells the players, saves, waits up to 20 seconds for PostgreSQL to have everything and exits
(code 0, or 1 if something could not be written).

Players can only join a server of exactly their game version: update the server with each release of the game. The database
needs nothing: a new version with new blocks renumbers what is stored by itself at the first start.

Example of systemd unit:

    [Unit]
    Description=Galaxy 55 server
    After=network-online.target postgresql.service

    [Service]
    WorkingDirectory=/opt/galaxy55-server
    ExecStart=/usr/bin/node server.js
    Environment=GALAXY55_PORT=55055
    Environment=GALAXY55_DATABASE_URL=postgres://galaxy55:password@localhost:5432/galaxy55
    Restart=on-failure
    TimeoutStopSec=30

    [Install]
    WantedBy=multi-user.target

## Build

With Haxe 4.3 and the `format` and `hxnodejs` libraries (`haxelib install format`, `haxelib install hxnodejs`), from the root
of the repository:

    haxe port/server_node.hxml          -> port/eternaltwin/server.js
    cd port/eternaltwin && npm ci

or, on Windows, `powershell -File port\tools\package-eternaltwin.ps1 -Version 1.0`, which also makes the zip.

Checks:

- `haxe port/headless/gen_node.hxml` then `node port/out/node/gen.js --check port/headless/gen_ref.txt`: the planets made by
  Node are the reference ones, the same as the game's. The game makes each planet from its seed and the server makes it too, to
  check what players break and place: they have to be identical.
- `haxe port/headless/crypto_test_node.hxml` then `node port/out/node/crypto_test.js`: encryption (RFC test vectors).
- `haxe port/headless/remote_test.hxml` then `hl port/out/remote_test.hl HOST PORT setup state.json`, restart the server, and
  `hl port/out/remote_test.hl HOST PORT check state.json`: three players (HashLink, like the game) on a running server with an
  empty database: chat, a new game, the same terrain as the game, breaking and placing, buying and selling, death, a ban, and
  after the restart that everything is still there.

## License

Same as the repository: see `LICENSE` and `NOTICE`.
