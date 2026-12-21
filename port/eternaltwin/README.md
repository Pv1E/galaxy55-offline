# Galaxy55 server for Eternaltwin

Galaxy55 in the browser, on Eternaltwin: the web pages, the game compiled to JavaScript (`build/web`) and its server for Node.js
and PostgreSQL (`build/server.js`). The server is the same code as the dedicated server of the PC release, compiled to
JavaScript by Haxe; everything it keeps goes to PostgreSQL, never to files.

- Players log in with their Eternaltwin account: it is required, even to play alone.
- **The Eternaltwin world** is the multiplayer world of the server: each player has their own planets and can open them to the
  others. Classic adventure: creative mode and unlimited licenses only for the operators and the players they give them to.
  Items are always dropped on death, and the name of the world is fixed: neither can be changed in the game. Only the official
  blocks of the game: kubes made with the kube editor never go to the server.
- **Lonely worlds**: up to three solo worlds per account, in adventure or creative mode. The browser runs them; the server only
  keeps their files on the account, with the settings.
- **Kube editor**: its kubes stay in the browser (download and import of `.kube` files) and only appear in creative lonely worlds.

This server is for the browser only. The game talks to it over a WebSocket (`/ws`), with the same encrypted protocol as the PC
game over TCP (X25519, XSalsa20-Poly1305, server key Ed25519 stored in the database). PC games keep their own servers.

## What it needs

- Node.js 20.11 or newer.
- PostgreSQL (tested with 17).
- One HTTP port behind the web reverse proxy: pages, Eternaltwin login, account files and the WebSocket all use it. No other port
  is open to the Internet.
- An Eternaltwin OAuth client whose callback is `https://<domain>/oauth/callback`.

## Deploying with Katal (Eternaltwin)

The repository is laid out for Katal's automatic deployment of Node applications (`katal/src/etwin/auto.rs`):

- `package.json` and `package-lock.json` at the root (package manager: npm; dependencies `pg` and `ws`, so the channel gets
  PostgreSQL).
- `build/server.js` and `build/web` are committed: Katal does not compile Haxe. They are made from the same commit
  (`port/tools/package-eternaltwin.ps1`): the server refuses a game of another version.
- `katal:build` copies `build/web` to `public/`. With `ssr: false`, nginx serves `public/` itself (pages, `galaxy55.js`, `res/`).
  Its `try_files $uri /index.html` answers `index.html` for any path that is not a file: `index.html` is both pages, the
  presentation (`/`) and the game (`/play`), and shows the one of its path. `play.html` is a copy of it (old links, plain file
  servers) that shows the game and puts `/play` in the address bar.
- The systemd unit runs `node build/server.js` (the `main` of `package.json`) with `PORT`; the server reads the rest from the
  `.env` written by Katal (`SELF_URL`, `ETERNALTWIN_URL`, `ETERNALTWIN_CLIENT_ID`, `ETERNALTWIN_CLIENT_SECRET`, `DATABASE_URL` and
  the channel `environment`).
- nginx sends `/api` and `/oauth` to `main_port`, and `/ws` (with `Upgrade`) to `wss_port`: both are the same port, the HTTP
  port of the server. It listens on `::` (nginx uses `[::1]`): every interface, so the firewall must keep that port closed from
  outside. `GALAXY55_HTTP_HOST=::1` closes it in the server itself, once the address nginx uses is checked (an address that is
  not nginx's leaves the game without its server).
- The limits by address of the game (connections not logged in yet, handshakes) need the player's address in `X-Real-IP`
  (`proxy_set_header X-Real-IP $remote_addr;` on `/ws`, which also replaces one sent by the browser). The server only reads it
  on connections from the machine itself. Without it, the log says so once and those limits count each Eternaltwin account
  apart.
- `GALAXY55_PORT` and `GALAXY55_REQUIRE_ETWIN=0` are for tests only and must not be in the environment of the channel: the log
  says `WARNING` at start when they are.
- Account files go up to 2 MiB (`PUT /api/files/...`): nginx refuses bodies over `client_max_body_size` (1 MiB by default)
  with a 413, so the generated configuration needs `client_max_body_size 3m;` at least for `/api`. To check on the first
  deployment.
- `katal:db:sync` (`node build/server.js --db-sync`) creates the missing tables with the admin role. The server itself runs with
  the main role and only reads and writes rows: if the tables are missing, it stops and says to run `--db-sync`.

Proposed configuration in `eternaltwin/config` (`5050x` looked free in the list of internal ports):

`pousty/apps/galaxy55/.json`

    {
      "repository": "https://github.com/eternaltwin/galaxy55.git",
      "lead_discord": "<Discord role of the Galaxy55 lead>"
    }

`pousty/apps/galaxy55/channels/.json`

    {
      "production": {
        "domain": "galaxy55.eternaltwin.org",
        "https": { "email": "contact@eternaltwin.org" },
        "main_port": 50500,
        "wss_port": 50500,
        "fallback_port": 50501,
        "etwin_uri": "https://eternaltwin.org/",
        "etwin_client_id": "galaxy55_production@clients",
        "package_manager": "npm",
        "ssr": false
      }
    }

`pousty/apps/galaxy55/channels/production.json`

    {
      "release": "<commit with build/server.js and build/web>",
      "environment": {
        "GALAXY55_NAME": "Galaxy55 Eternaltwin",
        "GALAXY55_OPERATORS": "<Eternaltwin account id>, <another one>"
      }
    }

The vault holds `etwin_client_secret` (the secret of the OAuth client). On the Eternaltwin side, the OAuth client of the channel
has the callback `https://galaxy55.eternaltwin.org/oauth/callback`. The Eternaltwin accounts that run the game go to
`environment` as `GALAXY55_OPERATORS` (see "Administration").

## Install and run by hand

    npm ci --omit=dev
    node build/server.js

with a `.env` next to it (see "Settings"). Behind a reverse proxy, serve `build/web` as static files and send `/api`, `/oauth`
and `/ws` (with `Upgrade` and `Connection`, and `X-Real-IP`) to the server. Without a proxy, `GALAXY55_WEB_DIR=build/web` makes
the server serve the pages too (development).

With a role that can create tables, the server creates them on the first start; otherwise run `node build/server.js --db-sync`
once with the owner of the schema.

## Settings (environment variables)

They can also be in a `.env` file in the working directory (`KEY=value` lines); variables already set win.

| Variable | Default | |
| --- | --- | --- |
| `PORT` | `8080` | HTTP port (Katal's `main_port` and `wss_port`): `/oauth` (Eternaltwin login), `/api` (session, status, account files) and `/ws` (the game) |
| `GALAXY55_HTTP_HOST` | `::` | where the HTTP server listens (IPv6 and IPv4; `0.0.0.0` if the system has no IPv6). Every interface: behind a proxy on the same machine, close the port with the firewall or give the loopback the proxy uses |
| `SELF_URL` | | public address of the game (written by Katal). The WebSocket only accepts pages of this origin |
| `ETERNALTWIN_URL`, `ETERNALTWIN_CLIENT_ID`, `ETERNALTWIN_CLIENT_SECRET` | | Eternaltwin and its OAuth client (written by Katal). Without them, nobody can log in |
| `GALAXY55_DATABASE_URL` | `DATABASE_URL` | `postgres://user:password@host:port/database`. Without either, the usual `PGHOST`, `PGPORT`, `PGDATABASE`, `PGUSER` and `PGPASSWORD` |
| `GALAXY55_DATABASE_SCHEMA` | `public` | schema of the tables |
| `GALAXY55_NAME` | `Galaxy 55` | server name shown in the game |
| `GALAXY55_OWNER` | | player id of the owner (16 hexadecimal digits, see "Administration") |
| `GALAXY55_FIRST_PLAYER_OWNER` | | `1`: the first player to join becomes the owner |
| `GALAXY55_OPERATORS` | | Eternaltwin account ids (separated by commas or spaces) of the operators, see "Administration" |
| `GALAXY55_WEB_DIR` | | development: folder of the web game served by the server itself (in production nginx serves `public/`) |
| `GALAXY55_PORT`, `GALAXY55_HOST` | | tests only, never in production (`WARNING` in the log): also open the TCP port of the PC game (for `remote_test`), on `GALAXY55_HOST` (`0.0.0.0`) |
| `GALAXY55_REQUIRE_ETWIN` | `1` | tests only, never in production (`WARNING` in the log): `0` lets TCP players in without an Eternaltwin account |
| `GALAXY55_ANTICHEAT` | `1` | `0` turns the anti-cheat off (see "Anti-cheat") |

Commands: `node build/server.js --db-sync` (create the missing tables and exit), `--help`.

## Database

Tables: `players`, `identities`, `planets`, `planet_edits`, `planet_chests`, `planet_loot`, `planet_signs`, `meta`, `server_files` and `kubes`
(not read: official blocks only); for the accounts, `web_sessions` (Eternaltwin sessions: the SHA-256 of the cookie, never the
cookie itself; 30 days) and `web_files` (lonely worlds, settings and identity of each account, with the previous version of each
file; 2 MiB per file, 50 MiB and three worlds per account). These two are not read into memory: each HTTP request queries them.
The server opens at most 4 connections to PostgreSQL, and the web pages (accounts, files, kube gallery) use at most 2 of them at
once: the others wait their turn (64 at most, 10 s each, then a 503), so the game always keeps its own.

HTTP limits (429 with `Retry-After`): `/api` gives 300 requests at once to an IP, then 300 a minute (`/api/status` is not
limited; an IPv6 address counts for its /64); an account with a session, 120 at once then 120 a minute; what writes to the
account (files, kubes sent to the gallery), 20 at once then 10 a minute. Operators have no limit per account. `/oauth/login`
gives 20 logins to an IP, then 4 a minute. A normal player stays far below: 76 requests in their busiest minute (the gallery and
its images), the game saves every 2 minutes.

At start the server reads the rest into memory and then never waits for the database: each step of the game is written after,
in order, as one transaction. If PostgreSQL is unreachable, the transactions are kept in memory and written when it comes back
(the log says so). Memory use grows with the terrain the players change.

A player of the Eternaltwin world is an `identities` row of kind `etwin` (the id of the Eternaltwin account): their name in the
game is their Eternaltwin name (`Name#2` if another account already has it), and bans hold to the account: a banned account
also gets a 403 from `/api` (account files, kube gallery).

Logging out deletes the session and closes its game at once. A session deleted in `web_sessions` (to log an account out
everywhere: `DELETE FROM web_sessions WHERE etwin_id = '...'`) or expired closes its game within a minute. `PUT`, `POST` and
`DELETE` requests need the `Origin` of `SELF_URL` (browsers always send it).

`server_files` holds what the release server keeps in its folder, by file name: `serveur.json` (options), `cle_serveur.g55` (the
server key: never give it away), `gestionnaires.txt` (owner and managers), `bannis.txt` (banned players) and `droits.txt`. The
lists can be edited with SQL (`UPDATE server_files SET content = ... WHERE name = 'bannis.txt'`): the server reads them again
within 2 seconds.

## Administration

- Operators: the Eternaltwin accounts listed in `GALAXY55_OPERATORS` (their ids, such as
  `0c2a5b6e-1f3d-4e8a-9b7c-2d4e6f8a0b1c`: the end of the profile address on eternaltwin.org, or `user.id` in
  `/api/session` of the game while logged in). In the game they are administrators: they name moderators, kick, ban and unban
  (Pause > Multiplayer options, each with a confirmation; banned players are listed at the end), nobody can kick, ban or demote
  them, and they have creative mode and unlimited licenses, also in the Eternaltwin world (they start in survival: the mode is
  switched in Pause > Multiplayer options). They can give both rights to other players (Rights on a player): unlimited licenses
  replace any bonus licenses. The log marks them:
  `Alice joins (855a930961f0dfb8, ...) (operator)`. The list is read at start: after a change, restart.
- The log shows each player's id when they join: `Alice joins (855a930961f0dfb8, ...)`. Put the owner's id in `GALAXY55_OWNER`
  and restart: the owner names moderators, kicks, bans and unbans in the game (Pause > Multiplayer options), without the
  operators' rights.
- Pause > Administration (administrators and moderators):
  - **Rights**: every player who ever joined, online or not: the 20 last ones, a search by name and filters (staff, banned).
    Administrators name and remove moderators, give creative mode, unlimited licenses and bonus licenses, also to offline
    players; moderators kick, ban and unban. Every action asks for a confirmation.
  - **Statistics**: players (registered, online, per day, averages, peak, play time), exploration (planets and comets per type,
    anomalies generated and discovered), activity (blocks placed, broken and walked, ship distance, market) and the top players.
    Counted from the version that added them; planets and play time also include what was there before.
  - **History**: anomaly discoveries (the first time each player enters each anomaly, seen by the server), newest first: the last
    100 matching the filters (anomaly, planet type, period, player).
  - Everything is kept in the `meta` table: nothing to create in PostgreSQL (no `--db-sync`).
- Without a terminal (as a service), the server reads no commands. With one, the commands of the dedicated server work:
  `help`, `list`, `kick`, `ban`, `unban`, `op`, `deop`, `say`, `save`, `stop`.

## Anti-cheat

The game moves the player and tells the server 20 times a second; inventory, money, contracts and blocks are already the
server's. The anti-cheat checks what only the game says. Its limits come from the player's body (`port/core/HeroStats.hx`:
walking, jump, gravity, jetpack, life, oxygen, laser, piloting, the values the game itself uses), by simulating the game's
physics with every way of using the jetpack, with margins a normal player never reaches (walking, jumping, free fall, the
jetpack used well, gravity inverters, swimming, piloting, lag, ice: `NetTest --triche` plays them all). An upgrade that changes
the body only changes `HeroStats.of`: the game and the anti-cheat follow. Creative mode is not checked at all.

- teleporting (on foot an update moves less than a block: the game sends small steps, even after lag) or moving too fast:
  back to the last good place;
- flying (rising more than a gravity inverter and a full jetpack allow, or 8 s in the air without falling): back to the ground;
- walking or falling through solid blocks (in one big step or many small ones; a single block, like a door closing behind,
  does not count): back outside;
- appearing on a planet neither in the ship nor where the player was: back to the saved place;
- surviving a fall that always kills, staying under water with no air, or taking more damage than the player's life (lava,
  acid, falls, bombs): the player dies. If the game does not apply it, the server does 5 s later (the gear, as for any death)
  and, until the player is back in the ship, ignores them and lets them touch nothing;
- breaking blocks faster than the laser (with the mining turbo only near one), or a block the laser cannot reach (behind
  whole blocks; water, plants and partial blocks such as aluminium let it through): those blocks are not broken (nothing
  drops);
- the ship jumping while piloting: it stays where it was;
- a saved game with an invented place: the server keeps the place it saw.

Time under water and in lava is the game's time, counted with its updates: a game that stops (a tab in the background) does
not drown. When in doubt, nothing counts: one block not seen counts only if another follows within 10 s, and no path is checked
for 3 s after a refused block (the game had removed it from its copy).

Nothing is blocked and nobody is kicked: each case is corrected and the player reads "Action not allowed" at the bottom. Until
the game applies a correction, what it sends does not count (a modified game that ignores it stays where it was for everyone,
and gets it again). Each case is in Administration > Anti-cheat (moderators and administrators: by player or type, sorted by
date, player or type; the last 4,750 to 5,000 are kept) and in the log:

```
anticheat: Alice teleport (100 blocks in 49 ms on <planet>), 3 points
```

Points fade (1 a minute); at 5 the moderators and administrators online are told. Banning is up to them.

Seeing through walls cannot be stopped: the game generates the whole planet from its seed.

## Logs

Everything goes to the standard output: logins (`web: Alice logged in (Eternaltwin <id>, <ip>)`), connections and the game.
Chat lines start with `[chat]`; they include private messages.

## Stopping and updating

`SIGTERM` or `SIGINT`: the server tells the players, saves, waits up to 20 seconds for PostgreSQL to have everything and exits
(code 0, or 1 if something could not be written).

To update: rebuild `build/server.js` and `build/web` from the same commit, commit both, then put the hash as `release` in the
Katal channel. The data needs nothing: a new version with new blocks renumbers what is stored by itself at the first start.

## Build

With Haxe 4.3 and the `format`, `heaps` and `hxnodejs` libraries, from the root of the repository, on Windows:

    powershell -File port\tools\package-eternaltwin.ps1 -Version 1.0

It writes `build/server.js` (`port/server_node.hxml`) and `build/web` (`port/tools/web.ps1 -Release`: `port/web.hxml`, the pages
of `port/web` and the game resources, with `.gz` copies for nginx), and makes the zip. `powershell -File port\tools\web.ps1`
alone builds the web game in `port/out/web`, for development.

Checks:

- `haxe port/headless/gen_node.hxml` then `node port/out/node/gen.js --check port/headless/gen_ref.txt`: the planets made in
  JavaScript are the reference ones, the same as the game's. The browser makes each planet from its seed and the server makes
  it too, to check what players break and place: they have to be identical.
- `haxe port/headless/crypto_test_node.hxml` then `node port/out/node/crypto_test.js`: encryption (RFC test vectors).
- `haxe port/headless/ws_bots_node.hxml` then `node port/out/node/ws_bots.js 4` from the folder of the server's `.env`, with the
  server running: four players join by the WebSocket with test sessions (refused without a session or from another origin), see
  and hear each other, get no editor kube, start a game, land and break a block; a player in the browser at the same time sees
  them.
- With `GALAXY55_PORT`, `GALAXY55_REQUIRE_ETWIN=0` and `GALAXY55_FIRST_PLAYER_OWNER=1` on an empty database:
  `haxe port/headless/remote_test.hxml` then `hl port/out/remote_test.hl HOST PORT setup state.json`, restart the server, and
  `hl port/out/remote_test.hl HOST PORT check state.json` (players over TCP, like the PC game: a new game, the same terrain,
  breaking and placing, buying and selling, death, a ban, and after the restart that everything is still there).

## Local test stack

PostgreSQL in Docker and a local Eternaltwin with an OAuth client whose callback is `http://localhost:<PORT>/oauth/callback`
(a client name without digits, such as `galaxy_dev`: the local Eternaltwin fails on names with digits for now), then a `.env`
like:

    PORT=50140
    SELF_URL=http://localhost:50140
    ETERNALTWIN_URL=http://localhost:<port of the local Eternaltwin>
    ETERNALTWIN_CLIENT_ID=galaxy_dev@clients
    ETERNALTWIN_CLIENT_SECRET=dev
    GALAXY55_DATABASE_URL=postgres://galaxy55:dev@127.0.0.1:5455/galaxy55
    GALAXY55_WEB_DIR=port/out/web
    GALAXY55_FIRST_PLAYER_OWNER=1

`powershell -File port\tools\web.ps1`, `node build/server.js --db-sync`, `node build/server.js`, and open
`http://localhost:50140`.

## License

Same as the repository: see `LICENSE` and `NOTICE`.
