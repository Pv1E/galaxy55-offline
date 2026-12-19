# Native port (Haxe 4 + Heaps + HashLink)

[Español: `LEEME.md`](LEEME.md) · [Français : `LISEZMOI.md`](LISEZMOI.md)

This folder contains the port of the game to a native desktop application, with no Flash. It is work in progress (with known
bugs, see `BUGS.md` in the repository root); the original Flash game, with its build files and SWFs, remains untouched in the `flash` branch (only the original code the port compiles is kept here).

## Play

**In the browser**, nothing to install: [galaxy55.eternaltwin.org](https://galaxy55.eternaltwin.org), with an Eternaltwin
account. The menu opens the Eternaltwin multiplayer world (an adventure world shared by everyone, kept by the server) and up
to 3 solo worlds kept in the account; the server and its deployment are described in
[`eternaltwin/README.md`](eternaltwin/README.md). On a phone or a tablet the game shows touch controls (stick on the left,
swipe to look, buttons for action, jump, inventory, chat and pause; a slot is picked by tapping it in the bar); the Full screen
button fills the screen, or the whole page when the browser has no full screen (iPhone).
The browser's kube editor submits your kubes to the site's gallery (`/kubes`), which shows the ones the team accepts.

Build it (see below) and double-click `jugar.bat`, or download the portable zip from the
[release](../../../releases/tag/v1.1) and run `Galaxy55.exe`. The start menu offers Continue (the list of saved games: play, edit or delete; each one says which game version created it and last saved it), New game, Multiplayer (port addition, see below), Kube editor (port addition: draw new blocks and save them as `.kube` files in the `kubes` folder of the game data), Options and Quit.
In New game you choose name and mode: **Adventure** (as in the original, with an empty inventory) or **Creative** (our addition, with biome and size).
Customize sets the seed and whether dying leaves your equipment on the ground (port addition, on unless changed); Edit, in the saves list, changes it later.
Saved games (one `.g55` file per game, in `saves`) and settings go to `%APPDATA%\Galaxy55\` (change it with the `GALAXY55_DATA` environment variable), and screenshots (F2) to its `screenshots` folder.
Your multiplayer identity (`identite.g55`) and your server list (`multijoueur.json`) go there too; the server of a hosted game keeps its data in `saves/<game>.serveur`.
The game also writes `gpu.txt` there, with the graphics card and driver: attach it when reporting a drawing bug.
The save format may change between versions: do not count on today's saves working forever.

## Controls

They can be changed in Options > Controls > Customize keys (port addition). By default they are the original game's (movement and physics are a copy of `ent/Hero.hx` and `Game.moveHero`).

| Action | Keys |
|---|---|
| Move | W/Z/Up forward, S/Down back, A/D and Left/Right sideways (in Options they can turn, as in the original) |
| Look | mouse (or gamepad) |
| Jump and jetpack | Space or Ctrl; in the air, jetpack (uses fuel, recharges on the ground) |
| Walk slowly | X |
| Helmet | H takes it off or puts it on |
| Coordinates and FPS | F shows or hides them (hidden at the start, as in the original) |
| Dig or place | left click, E or Shift (hold). With an empty hand you dig; with a block you place it if something supports it |
| Choose slot | 1-0 or mouse wheel (goes from one end of the bar to the other; turned off in Options > Controls); Tab = digger (empty hand) |
| Drop the selected stack | R or Del |
| Activate (on-board computer, doors, ancient bomb) | aim, press and release. Holding on until the block breaks digs it out instead: that is how an ancient bomb is picked up without setting it off (it needs an Etherium charge, like ancient rock). The synthesizer computer also works with a block in hand and with right click (port change) |
| ESCorp canteen (chest) | aim, press and release. The game goes on: drag and drop between the canteen and the inventory (right click half or one, Shift/Ctrl + click half/one, double click gathers; or arrows and Enter, or d-pad, A and X), dragging outside the window looks around and walking away closes it (so do Esc and B) |
| Return to the ship | Shift+K (leaves what you carry in a container, see below), or step into the landing light beam |
| Pilot the ship (port addition) | on-board computer > Ship > Pilot the ship: WASD or left stick move it over the planet, mouse or right stick turn the camera, E, Esc, B or Start leave it where it is (it slows down, straightens up and lands by itself) |
| Inventory and palette | I: in adventure, the inventory screen (drag, split stacks, throw outside); in creative, the block palette (click = put the block in the selected slot, wheel = page) |
| Pause | Esc |
| Quick save | F5 |
| Screenshot | F2: a PNG without the helmet or the HUD, at the window size, in `%APPDATA%\Galaxy55\screenshots\` |
| Full screen | F11, or Alt+Enter on PC (port addition). In the browser, Escape first closes what is open without leaving it |
| Multiplayer (port addition) | T or Enter opens the chat, on a planet or in space (while piloting, Enter leaves the ship; Tab while typing: world or planet, in space the players who are in space; `/m nickname text`: private, `/r text`: reply, `/clear`: clear the chat, `/help`: chat commands; Up arrow: messages already sent; mouse wheel or Page Up/Down: history); hold Tab for the player list (a tap still selects the digger). What nearby players say also shows in a bubble above their name. Options > Chat hides deaths, players joining and arrivals on the planet. Logging in brings back the last world messages and your private ones; landing on a planet, the last ones of its chat |

There is no run button, as in the original. Gamepad: left stick moves, right stick looks, A jumps and jetpack, B walks slowly,
RT digs, LT places, RB/LB or d-pad right/left change slot, Y drops, Back helmet, Start pause. Menus: arrows/Enter/Esc, mouse or gamepad.

## Multiplayer (port addition)

Main menu > Multiplayer: saved servers and local network games, with their status, players, ping and whether they have your
version. Joining asks for the password when needed and, the first time, whether you want the tutorial: each player starts in
their own galaxy. There is no account: your identity is the `identite.g55` file of the data folder; copy it to play with it on
another PC and never give it to anyone. Everyone, the server included, needs the same game version; players on Windows, Linux
and macOS play together.
- **Create a game** hosts a saved game (or a new one) from the game: server name, port (55055 unless changed), password,
  "Visible on the local network", "Open to the Internet (UPnP)" and death drop. The game stays the same (the list marks it
  "Multiplayer") and can be played alone, without network. For Internet play the port (TCP and UDP) must be forwarded on the
  router if UPnP fails: the game tells which one. A shared adventure game gives nobody creative mode or unlimited licenses, not
  even the host.
- **Dedicated server** without a window: `Galaxy55_Serveur.exe` (Windows), `sh galaxy55-serveur.sh` (Linux and the `-mac` zip) or
  `galaxy55-serveur.command` (next to the macOS app), in every download of the release, with its data in the `serveur` folder; or `hl port\out\server.hl --data FOLDER --port PORT`. The first player to join
  is the owner. Console commands: `help`, `stop`, `list`, `kick`, `ban`, `unban`, `op` and `deop` (managers), `creative`,
  `nocreative`, `licenses` and `nolicenses` (rights), `say`, `save` and `port`. Its editor kubes are the `.kube` files of
  `serveur/kubes` (in a hosted game, the host's).
- Server folder: `serveur.json` (options), `gestionnaires.txt` (owner and managers), `bannis.txt`, `droits.txt` (each player's
  creative mode and unlimited licenses), `monde.sqlite` (the worlds and the players' games), `kubes.json`, `serveur.log` and
  `chat.log` (moved to `.1` and `.2` at 10 MB). `gestionnaires.txt` and `droits.txt` can be edited by hand: they are read
  again by themselves.
- In the game: chat and player list (see Controls) and Pause > Multiplayer options, where managers name managers, kick, ban
  and give rights (only those they hold); on a PC server, only the owner changes the name, the password, the local network,
  the death drop (the host, the port too) and the idle timeout (moderators see them greyed out): a player who does nothing
  for that long (15 min by default, `idleMinutes` in `serveur.json`,
  0 = never) is disconnected, with a warning one minute before; never the host. In Rights they also give another player as many bonus licenses as they like, and can take them back (never below
  zero; the player keeps their planets). A player's rights and bonus licenses are seen only by that player and the managers.
  On-board computer > Planet access lists your guests and the connected players: one click gives or takes back access to your
  planet, and handing it over is on the row; guests build, break and craft like the owner. A guest can give up a planet from
  its window on the map or from the on-board computer. Administrators can send a player blocks as a gift (Administration >
  Rights > Gift): a notice shows at the top right and the gift is collected in on-board computer > Storage. Moderators and
  administrators can also Join a player who is on a planet (Players online or Rights): they arrive on foot next to the player,
  facing them (next to the beam of their ship if they are aboard or in the hangar), and their ship lands there (a moderator
  without access only looks, an administrator can do everything) and taking off goes straight back to their own sector. In
  the chat, an administrator can also type `/join nickname` to go to that player (without reloading the planet if they are
  already on it), and `/seed` for the seed, size and generator version of the planet they are on, with the options of a test
  game that recreates it (copied to the clipboard). In
  creative, an administrator can Go invisible from the palette (I): the others no longer see them at all (no cone, name,
  laser or jetpack) and the player list shows them in space; they still see everyone, the planet chat and what they build.
  Leaving creative makes them visible again. In Administration > Chat, moderators and administrators read back the public
  messages the server keeps (administrators the private ones too), and administrators set the server's chat rules: death
  notices and the delay between two, players joining, planet arrivals. A new player is welcomed in the chat when they finish
  or skip the tutorial, and the first one to enter one of the six rarest anomalies is announced in gold in everyone's chat. A
  player only receives one handed-over planet a day.
- The server keeps each player's game while they play: their place, life, the ship and the robot on the map, the tutorial
  step and the ESCorp database. After a kick or a cut you come back where you were; the game no longer sends its save.

## Build

You need (Windows):
1. **Haxe 4.3.x** (https://haxe.org/download/) and **HashLink 1.16** for Windows (https://github.com/HaxeFoundation/hashlink/releases).
   Put the folders in the `PATH`; `haxe` and `hl` must work in a terminal.
2. Haxe libraries:

       haxelib install format
       haxelib git heaps https://github.com/HeapsIO/heaps
       haxelib git hashlink https://github.com/HaxeFoundation/hashlink
       haxelib dev hlsdl <folder-where-you-cloned-hashlink>/libs/sdl

   (`hlsdl` needs the HashLink source: clone that repository and point `haxelib dev` to its `libs/sdl` folder.)
   This is how the development machine was set up (Heaps from the main branch, HashLink 1.16, no admin rights). **It has not been tested from scratch on another machine**: if something fails, open an *issue*.
3. From the repository root:

       haxe port\game.hxml          full game with menus   (-> port\out\galaxy55.hl)
       haxe port\render.hxml        render technical test  (-> port\out\render.hl)
       haxe port\headless.hxml      screenless planet generator, HashLink
       haxe port\headless_flash.hxml  the same program for Flash (reference)
       haxe port\server.hxml        dedicated multiplayer server (-> port\out\server.hl)
       haxe port\server_node.hxml   the same server for Node.js and PostgreSQL, for Eternaltwin (-> build\server.js;
                                    needs haxelib install hxnodejs; see port\eternaltwin\README.md)

`jugar.bat` looks for `hl` in the `PATH`; if it is elsewhere, set the `HL` variable to its path first.

### DirectX version (optional)

For machines without OpenGL 3.2 (for example virtual machines with a shared GPU), there is a DirectX 11 build:

       haxelib dev hldx <folder-where-you-cloned-hashlink>/libs/directx
       haxe port\game_dx.hxml       (-> port\out\galaxy55_dx.hl, run it with jugar_dx.bat)

Known issue: if the `hldx` source is newer than your `directx.hdll` (HashLink 1.16 binary + hashlink from git), setting the
display mode fails with "Primitive or library is missing". Fix it in `libs/directx/dx/Window.hx`, `set_displayMode`: wrap the
body in `try { ... } catch( e : Dynamic ) { winSetFullscreen(win, mode != Windowed); }`. Using an `hldx` that matches your
HashLink version avoids the problem.
The game looks for the original graphics in `res\` (portable package) or, if missing, in `src\G55\fla\client\gfx\`; the `GALAXY55_RES` variable forces another folder.

### Linux and macOS

The release has a zip for Linux (`galaxy55-offline-v1.1-linux.zip`: `sh jugar.sh` in a terminal; with its `hashlink` folder,
HashLink 1.16 and SDL3, nothing has to be installed on 64-bit Linux with glibc 2.35 or newer) and one for macOS
(`galaxy55-offline-v1.1-mac.zip`: `sh compilar.sh` compiles the game once on the Mac with Homebrew's HashLink and makes
"Galaxy 55.app"). The ready-made macOS app (`Galaxy55-1.1-macOS.zip`, Apple Silicon, not signed by Apple: the first time, allow it
in System Settings > Privacy & Security) is built by the `.github/workflows/mac.yml` workflow for each `v*` tag. The zips come
from `port/tools/package.ps1`; the Linux HashLink (`port/tools/build-hl-linux.sh`) and the macOS C code
(`port/tools/build-hlc-sources.sh`) are made on Linux.

## What is here

- `core/` what the game and the server share, without Heaps: planet data and flowing water (`WorldData`, `WorldProcess`), saves
  (`SaveData`, `SaveArchive`, `SaveNames`), languages and settings (`Lang`, `Settings`), block names (`BlockNames`), block models
  (`Models`), inventory (`Inv`), ship data (`ShipData`), comets (`Comets`, `CometGenerator`), licenses, market and contracts
  (`Licenses`, `Market`, `Contracts`), the ESCorp database (`Kubindex`, `KubData`), the storage (`StorageData`), the equipment
  left on death (`DeathDrops`), ESCorp upgrades (`EscorpUpgrades`), paintings (`Painting`), calendar events (`CalendarEvents`),
  the game version (`GameVersion`), the port's rules (`PortRules`), the rare anomaly announcements (`RareFind`), accented
  letters (`Accents`) and writing files without leaving them half done (`AtomicFile`).
- `game/` the game: menus (`GalaxyApp`, `Ui`), planet, light and meshing (`World`), sky and fog (`Sky`), snow (`Snow`), player,
  digging and placing (`GameView`), item bar, inventory screen and palette (`InvBar`, `InvScreen`, `Palette`), effects and drops
  (`Fx`, `Drops`), the ship (`Ship`), the ESCorp database (`DatabasePanel` and the `Kub*` views), canteen and storage (`Chest`,
  `ShipStorage`, `SlotGrid`), the kube editor (`KubeEditor`) and its kubes in the world (`EditorKubes`), and multiplayer in the
  game (`MultiServers`, `MultiSession`, `NetGame`, `RemotePlayers`, `ChatBox`, `ForeignMap`), scroll bars (`ScrollBar`), the
  wheel (`WheelSteps`) and the editor's kube gallery (`KubeGallery`).
- `net/` multiplayer networking: messages (`Msg`, `NetReader`, `NetWriter`), encryption (`Nacl`, `Channel`, `Handshake`),
  identity (`Identity`), client (`NetClient`), server clock (`MonoClock`) and filter of what the server sends (`NetSanitize`).
- `server/` the multiplayer server (`GameServer`, `ServerWorlds`, `ServerItems`, `ServerEcon`, `ServerShip`, `ServerKubes`,
  `ServerDb`, `Upnp`), with the game the server keeps (`ServerMap`, `ServerLife`, `ServerKub`), idle players (`ServerIdle`),
  the spot of Join (`StaffSpot`) and the password (`PasswordHash`); `ServerMain` is the dedicated server.
- `node/` the same server in Node.js for Eternaltwin (`NodeServer`): PostgreSQL instead of SQLite and of the server folder
  (`PgStore`), TCP (`NodeTransport`, `NodeListener`), HTTP and WebSocket for the browser (`NodeHttp`,
  `NodeWsListener`, `WebStore`) and `NodeCompat`, which gives JavaScript the integers of HashLink (fields
  that start at 0, `Math.ceil`/`floor`/`round` without -0): the planets come out the same. What gets deployed is `build/` with the root `package.json`
  (see `eternaltwin/README.md`). The kube gallery (`KubeGalleryHttp`, `KubeGalleryStore`, `KubeOriginality`) and the web
  page limits (`RateLimit`, `PgGate`) are there too.
- `web/` the browser build (`web.hxml`, `WebMain`, `WebPage`): files in memory saved to IndexedDB and to the Eternaltwin
  account (`WebFs`, `WebIdbStore`, `WebAccountStore`), the WebSocket to the server (`WsTransport`), the touch controls (`TouchPad`) and the site
  (`index.html`, `site/`), with one tab per account (`WebTabLock`), sending on close (`SaveWorker`) and the gallery's 3D view
  (`KubeView`).
- `explore/` the star map (`Explorer`, with the merchant robot and the GPS arrows).
- `shim/` `flash.*` compatibility layer so the original generators compile in HashLink.
- `headless/` verification programs: the generator (Adler-32 hash, water and blocks), the ship, the saves (`SaveTest`,
  `SaveTool`), multiplayer networking (`NetTest`), encryption (`CryptoTest`), the star map names (`NameTest`), WebSocket
  floods (`WsFloodTest`) and block families (`MineFamiliesTool`). With
  version 0 of the generator, worlds were
  identical to the Flash ones; since version 1 (v0.9), `gen_ref.txt` holds the reference planets of each version (today 1 to 5;
  each planet remembers the version it was first visited with).

## Differences from the original

- Snow in the winter biome is an addition of this port: the original does not have it.
- Creative mode and its palette are an addition of this port. A creative game can switch to survival and back, and the palette
  also has the blocks without a price that give charges (hexalite crystals, citronox and etherium plants...). In creative, the
  F key also says which anomaly you are in.
- The on-board computer menu has its own look, as in the Flash version (the original was a web page).
  Trade, ESCorp contracts and ESCorp upgrades are in its "Contact ESCorp" sub-menu, and Pilot the ship and Modify the ship in
  its "Ship" sub-menu (port additions). During the tutorial only the buttons it already allows are shown.
- The ESCorp upgrades are an addition of this port, paid with hexalite: storage
  expansion (+2 block slots per level, 200 x level, up to 20 slots in two rows), storage tanks (+24 Citronox, +12 Etherium and +2 pink
  charges in the storage per level, 300 each, no cap), extra exploration license (one more per level, 500 x level, up to 10
  besides the main planet), equipment backup for comets (250) and for the main planet (500; tied to the current main planet,
  lost when it changes, and it also protects the other players who die there), anomaly detector (600: tells you the first
  time you pass near an anomaly of a type already identified), all three switchable for free, and life buoys (30 each,
  several can be bought at once: a death or Shift+K that would leave the equipment uses one and you keep everything). The
  backups and buoys are hidden when the game (or the multiplayer server) does not drop
  the equipment; the license upgrade, when licenses are unlimited. In multiplayer the server replays every purchase. The green
  crystals had no name in the original: hexalite is the port's.
- The ESCorp canteen window also shows your inventory, works with drag and drop like the inventory screen (I in adventure,
  also a port addition), also closes with Esc, B or Close, and works with the keyboard and the gamepad (while it is open the arrow keys move its cursor, not the player). Its contents are kept in the save (the original
  kept them on the server) and fall to the ground when it is broken.
- The merchant robot's shop (the original was a web panel), its ship on the star map and the orange GPS arrow pointing to it
  are additions of this port. In the mothership, its stall is in the middle of the hangar and you talk to the robot (click on
  it) to trade or chat. Its prices are the port's own: crafted goods do not resell for more than their ingredients cost and
  some things are only bought. It neither buys nor sells ancient rock, the fossils, the ancient bomb, the black heart or the
  black light.
- ESCorp contracts (on-board computer > Contact ESCorp > ESCorp contracts) are an addition of this port (in the original they came from the server;
  only the list of trivial blocks for the base contracts survives). They are edited in `contracts.json`. With only part of
  the blocks you give what you have and the contract stays in progress: it no longer expires, takes one line of the board
  and only goes away once finished or abandoned (with confirmation; the blocks given are lost). Starting credits are 200
  and arrive at the end of the tutorial (before: 500 from the start).
- Lava makes the ancient bomb explode (port change): the original broke and dropped it, as water still does.
- ESCorp exploration licenses are an addition of this port (in the original the server handled them): in adventure you can
  scan 4 planets (1 main and 3 exploration, up to 10 with the ESCorp upgrade) and the ship can only be piloted over the main one.
  A license can also be released from the on-board computer (Exploration licenses > Release a license).
- Cascades and player-placed water get lower at each step, with a sloped surface: an addition of this port. The sea fills
  holes up to its level and, when the water that flows in adds up to the volume of one layer of the sea, the level goes down
  one block on the whole planet, like the original.
- Plants and other models are aimed at by what you see (the pixels of their leaves), not the whole cell (the original treated them as a full block).
- The ancient bomb also sets off the other bombs caught in its blast, one per frame: the original had the code for it, but a
  check made it never fire. The blast leaves the bedrock (layer 0) in place (the original removed it too), the bomb does not
  explode in the hangar, and it throws 8 shards per block instead of 75 so that the game does not freeze.
- The ancient bomb's screen flash no longer strobes (port change, for photosensitive players): in a chain or with several
  bombs in a row it is prolonged instead of restarted and rises again at most once per second (the original flashed red
  and white with every bomb).
- Distant textures use mipmaps like the original, but far plants do not fade away and each far block keeps its own colour
  (in the original, thin plants disappeared with distance and, further away, neighbouring textures got mixed).
- The landing light beam follows any change in the column under the ship and starts on top of low blocks such as plates (the
  original only moved it when a block was broken there); you return to the ship only standing at its base, not from higher up.
- Piloting the ship over the planet is an addition of this port (the original always left it at the same spot on each planet):
  from the on-board computer, only on playable planets (not in the mothership, the hangar, on comets or during the tutorial; in adventure, only over the main planet). It always
  stays at the same height, costs nothing, uses a camera behind and above it and lighter fog while it lasts; the light beam
  shows where it will stay (it fades out at full speed and comes back when going slowly, stopping or landing). It speeds up and slows down smoothly, turns to face where it goes and banks in turns; when you
  leave it, it returns to its usual heading before landing (its blocks, chests and synthesizers do not rotate). The spot is saved per planet; if you never pilot it, the ship lands where it always did.
- Added options: a shadow of the block you are about to place, the name of the targeted block, hiding the selection frame, turning off the water waves
  and a mouse wheel that wraps around (in the original it stopped at both ends of the bar). The on-screen keys help is off by
  default (Options > Interface > On-screen help).
- The mining turbo makes you dig three times faster up to 15 blocks around it (5 in the original) and you get it back when
  you break it (the original lost it).
- The F2 screenshot is saved straight to the `screenshots` folder and a message says where (the original opened Flash's save dialog).
- In the hangar, liquids (water, cascades, quicksand, lava...) and the Ancient Bomb cannot be placed: a message says they are
  not allowed on board. The original only stopped the blocks that spread (cascade source and lava), without a message.
- In the hangar you dig four times faster and without charges, like in the ship's synthesizer areas: a change of this port,
  so that editing the ship is comfortable. In the original you dug there as on a planet, with the charges.
- Falling into quicksand (a change of this port): touching it gives the hit of the fall down to it, as on the ground, and the
  sand stops the fall; when leaving it from below, the fall counts from the way out. In the original it only slowed time
  down: the speed kept growing inside and the damage came at the end, that of the whole fall. As in the original, the sand
  takes life while your eyes are in it and, from inside, looking down aims at nothing.
- The ESCorp database (on-board computer) is an addition of this port: the Kubindex with every kube, the planet and comet
  types, the anomalies and the recipes, filled in as you play. The mark for new entries is an icon from Mush (`recent.png`,
  Motion Twin, CC BY-NC-SA 4.0). The lava source and the lava cascade are anomalies apart from the water ones.
- Comets are an addition of this port: 96x96 worlds that visit systems for a while (a fixed draw per system and 2-hour slot,
  not the server). They use no license and the docking time depends on the ship's speed.
- In the synthesizer area and in the hangar, whatever is broken always drops (port change: in the original, what only drops
  by chance was often lost when taken back from there). A drop buried under placed blocks comes out by the side; in the
  original it rose through them and, in the ship, ended on the roof. The boxed calendula is always recovered and the wild
  calendula drops itself 1 time in 10 (in the original, 9 in 10 and 1 in 20).
- The 77 kubes of Kube (Motion Twin, 2010) are an addition of this port: full blocks with Kube's textures (CC BY-NC-SA 4.0,
  in `NOTICE`), in the creative palette and the ESCorp database (the merchant robot neither sells nor buys them), with one
  `.kube` per block in `port/kubes`. The invisible anomaly (Kube Chests wrapped in invisible kubes), the gems the Kube Chest
  gives in the synthesizer and the coloured toughened glass are additions too.
- Synthesizer recipes give more than in the original (wood, 4 planks; many recipes, 2 instead of 1) and there are new
  recipes: rock column, HardRoq, soft rock and frost tiles, and the ESCorp canteen from 8 iron. The lumen rock trunk is made
  from dead lumen rocks (in the original, from moon rock).
- A save with blocks this version does not know (saved by a newer one) asks before loading; if accepted, it is copied to
  `saves/backups` and those blocks are deleted.
- The ship storage (on-board computer > Storage) is an addition of this port: 4 block slots, like a canteen, and charges
  without slots (Citronox up to 24, Etherium 12, pink 2), hexalite without limit (and 10 pink charges at most in the inventory), more with
  the ESCorp upgrades. The original's was on the server and is lost.
- When you die or press Shift+K, what you carry (blocks and charges, not credits) stays in a small ESCorp canteen where you
  were, which never expires and is kept in the save (in the original the server left it, as loot that expired, and the local
  mode took nothing). It is a game option, on unless changed; nothing happens in creative, in the tutorial, in the hangar, in
  the mothership or aboard the ship (dying aboard costs nothing, above any planet or comet). The ESCorp equipment backups (on a
  comet, on the main planet) and life buoys keep the equipment, in that order.
- Walking climbs plates (half blocks) without jumping: a change of this port, in the original they stopped you like a wall.
- The 16 CroqueMotel paintings (Motion Twin, CC BY-NC-SA 4.0, in `NOTICE`) are an addition of this port: plates hung on a
  wall, in the creative palette only. In a creative game the kube editor kubes (the `.kube` files of the `kubes` folder) can
  be placed too.
- The planet generator (version 1, a change of this port) follows the original's steps, but each step, structure and hexalite
  crystal has its own randomness and structures are placed by region in a fixed order: planets are no longer identical to the
  Flash version's, and adding a structure only changes the planet inside its box. Saves store blocks by name, so new blocks from
  another version don't break them. In version 2 generated lava and cascades break the herbs and plants they meet, in
  version 3 cascades run from their source, in version 4 the Grove's Fertile Soil only replaces the ground (in the original it
  stayed in the air where the holes had emptied it) and the straight rock needle is gone, and in version 5 a crater that
  reaches the water of a lake closes it with a wall of soil, without floating trees; each planet keeps the version it was
  first visited with.
- Multiplayer is an addition of this port: games hosted from the game or on a dedicated server, one galaxy per player, planets
  open to guests, chat, managers and rights, and a server that decides everything that creates or destroys items. See
  "Multiplayer" above. The padlock and camera icons of the map are Kube's (Motion Twin, CC BY-NC-SA 4.0, in `NOTICE`).
- Calendar events are an addition of this port. The first one, from December 1st to 31st: the Christmas tree, an anomaly on
  about 1 in 5 planets discovered on those days, with Christmas leaves (a new block) and snow over it while the event runs.
  Each planet keeps the events of its first visit.
- Boxed plants are an addition of this port: the boxed stinging dryad, which hurts, and 7 plants in glass, which neither heal
  nor hurt. Both boxed plants also heal or hurt when you touch one of their sides (in the original, the boxed calendula only
  when standing on it).
- The solid ember is an addition of this port: like solid nitrogen, but instead of freezing the water of its sphere it removes
  it and keeps it out while it stays.
- The Etherium charge breaks ancient rock, the fossils and the ancient bomb, and the pink one only the black heart (a change of this
  port: in the original the pink charge broke them all). Mining without the charge you need shows a notice (the original said
  nothing).
- Mining the block under it no longer leaves the base of a hexalite crystal or the plant hidden in frozen earth floating (a
  change of this port: a bug of the original).
- Stairs are an addition of this port: seven stairs (planks, rock walls and hull plating), placed facing the player and
  climbed walking, like plates. None of them counts as hull in the hangar, and waterfalls and lava do not break them.
- Sector, system and planet names come from the sector seed (a change of this port: the original had the same 12 system names
  in every universe). They are not saved: a universe made before v1.1 gets the new names.
- The ship's assembly slabs must all touch, contain a 2x2 square, have 2 empty blocks above each of them and be reachable on
  foot (a rule of this port: before v1.1 one reachable slab was enough). Ships saved before keep flying until their next
  hangar save.
- The browser version and its Eternaltwin server are an addition of this port (the original was played in Flash on
  galaxy55.com, with its own server). In the Eternaltwin world the server keeps the game (no Save in the pause), only
  official blocks exist, the equipment always drops on death and trading is done with the merchant robot. The site has the
  Eternaltwin bar and the kube gallery (`/kubes`), where the browser's kube editor submits original kubes that the team
  reviews: additions of this port.
- Each death has a cause and its own line, the chat shows the time, coloured names and bubbles above nearby players, and the
  chat also opens in space, and the players of a planet see who arrives and leaves: additions of this port. So are the
  welcome of new players and the announcement of the first one to enter a very rare anomaly.
- A block mined with an empty slot selected is not placed back while the button is held (port change: in the original it was
  placed back in front of the player on the next frame).
- Kube editor kubes can have a name in each language and a synthesizer recipe (Block page), and the editor has the stairs
  shape: additions of this port.
- The Dead city is removed: it was never finished (probability 0 in the original, only reachable from New game in creative).
  A save whose biome the game does not know opens as Autumn.
- In creative, bedrock placed by a player can be broken (solo by the player, in multiplayer by an administrator or a
  moderator); the terrain's bedrock never (a change of this port).
- What is missing is in `TODO.md`, bugs in `BUGS.md` and ideas for later in `IDEAS.en.md` (repository root).
