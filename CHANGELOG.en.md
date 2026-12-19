# Changelog (native version)

[Español: `CHANGELOG.md`](CHANGELOG.md) · [Français : `CHANGELOG.fr.md`](CHANGELOG.fr.md)

## Unreleased
- **In multiplayer the server keeps the game** (PRs 299, 350-354 and 356-358): where you are, your life, the ship and the
  merchant robot on the star map, the tutorial step and the ESCorp database (with what the synthesizer made and its random
  rolls) are kept by the server while you play. After a kick, a cut or closing the tab you come back where you were, with
  everything up to date (before, to the last game the game had sent, up to 2 minutes old). The game no longer sends its save:
  F5 still says it is saved and the 2-minute autosave no longer shows any notice (PR 255). On another player's planet your
  place is kept and a reconnection takes you back there (before, the next load could get stuck).
- **Kube gallery** (port addition, PRs 279, 281, 283, 294, 313 and 314): in the browser version, with your Eternaltwin
  account, the kube editor's "Submit to gallery" button sends the kube to the site's gallery, with an optional description
  (200 characters) and after accepting its rules; the first time, it gives tips for a good kube. The team reviews it before
  it is published, seeing the kube from the front, from behind and from below, and its faces. Only original kubes are taken:
  neither the copy of a game block nor the name of a block or of a server kube; 10 kubes sent a day at most. My kubes shows
  the state of each one, and saving a kube already submitted reminds you to submit it again. The Kubes page (`/kubes`) shows
  the accepted ones (latest, random, popular, search by name or author), each with its sheet, a turning 3D view, one like per
  account, and whether it is Implemented, Planned or Not planned in the game.
- **Touch controls** (port addition, PR 242): on a phone or a tablet the browser game shows its own controls: a stick on the
  left, swipe to look, tap a slot of the bar to pick it, buttons for action, jump, drop, inventory, chat and pause, and one
  to leave the ship while piloting. Menus take taps as clicks, with a Back button, and a text field opens the phone keyboard.
  If the browser has no full screen (iPhone), the game takes the whole page; in portrait, a line asks to turn the device.
- **Chat in space** (port addition, PR 257): T or Enter also open the multiplayer chat on the star map, inside a system and
  in the sector (while piloting, Enter still leaves the ship; Enter also opens it on a planet). While typing, the map takes
  no clicks. There the planet channel is called Space and reaches those who are in space.
- **Anomalies** (port addition, PRs 241 and 249): in multiplayer, the first player to enter one of the six rarest anomalies
  (Crashed capsule, Giant mushroom, Large crater, Strange pillars, Pyramid and Abandoned robot) is announced in gold in
  everyone's chat, once per anomaly. New ESCorp upgrade, "Anomaly detector" (600 hexalite, switched off and on for free): the
  first time you pass near an anomaly of a type already identified, a notice top right says "ESCorp · Anomaly nearby" with
  its name.
- **Eternaltwin bar** (port addition, PRs 285 and 288): on top of every page of the site, the Eternaltwin portal and its 13
  other games on the left; on the right the languages and Log in, or your name, which opens your account (My account, Play,
  Kubes, What's new with a badge until read, Moderation for the team, and Log out). A link to the site shared on Discord or a
  social network shows a card with its picture.
- On-board computer (port addition, PRs 233 and 262): Pilot the ship and Modify the ship are in the "Ship" submenu. During
  the tutorial only the buttons it already allows are shown (they used to be greyed out): first Take off, Ship, Close and
  Skip the tutorial; the ESCorp database and Contact ESCorp appear at their step, Storage and the licenses once it is over.
  In the mothership, the parked ship's computer says "Take off" (before, "Back to your ship").
- Life buoys cost 30 hexalite (50 before) and several can be bought at once, up to 20 (PR 237). "Equipment backup: main
  planet" also protects the other players: whoever dies on that planet, or goes back with Shift+K, keeps their gear while the
  owner has it on (PR 345).
- Mining time no longer depends on the FPS (PR 264: it used to take 7 % longer at 60 FPS, 11 % at 144, 33 % at 24 and up to
  1.5 times longer around 32), and some durations drop by 31 ms at most.
- New planets (generator versions 4 and 5; planets already visited do not change): the Grove's Fertile Soil no longer stays
  in the air where the holes or a crater emptied the ground (bug of the original), the straight rock needle about 100 blocks
  high no longer appears (PR 266), and a crater that reaches the water of a lake no longer leaves a checkerboard of water and
  soil at its edge nor a tree top floating (PR 275).
- Multiplayer: a new player is welcomed in everyone's chat when they finish or skip the tutorial (PR 232); whoever does
  nothing for 15 minutes (set in Multiplayer options, also to Never; the host is never disconnected) leaves the server, with
  a warning one minute before and a Reconnect button (PR 269); a player only receives one handed-over planet a day (PR 295);
  an open canteen goes to another player who asks for it if its holder walked away, left the planet or has not touched it for
  2 minutes (PR 308); on a server hosted on a PC, only the owner changes the password, the name, the LAN visibility, the
  death drop and the idle timeout, and moderators see them greyed out (PR 342). Pause > Main menu asks before disconnecting
  you (the host is told the server stops for everyone, PR 235).
- Chat (PR 239): readable over any background (a dark band behind each line, game lines in a lighter grey); you see your own
  join line; names take their role colour also in join, leave and planet lines, which start with the [Planet] tag.
- Moderators and administrators (PRs 258 and 268): "Join" (Players online) puts them on foot next to the player, facing them
  (next to the beam of their ship if they are aboard or in the hangar). In the chat, an administrator types `/join nickname`
  to go to a player and `/seed` to see the planet's seed, type, size, generator version and events, with the test game
  options that generate it the same (copied to the clipboard).
- Interface (PR 278): scroll bars on every list (drag them, a click in the gutter moves one page, the wheel moves one line),
  also where they were missing: kube editor, chat history (Page Up), player list (Tab), administration statistics, ESCorp
  upgrades, What's new and long confirmations. With a finger lists slide with inertia, and the wheel no longer changes the
  bar slot behind an open panel.
- Escape closes what is open without leaving full screen in the browser; with nothing open, Escape leaves it without opening
  the pause. F11 (and Alt+Enter on PC) toggles full screen (PRs 273 and 277).
- Text (PRs 230, 246 and 247): the French texts address the player as vous; the first screen shows in the player's language
  (the page's in the browser, the system's on PC), not in Spanish; the browser takes accented letters from any language (dead
  keys, paste), and letters the font lacks are drawn with their base letter instead of "?".
- Picture: full-block faces show their texture like the original (they read backwards: the teleporter's EXIT, the ship
  computer; the hangar floor arrows point to the ship's nose), without changing the kubes already made in the editor (PRs 250
  and 253); snow is drawn in the 3D scene: it no longer shows through a trunk, leaves or a roof and keeps its pattern across
  the planet edge (PRs 243 and 244); two touching leaf blocks no longer flicker (PR 267); the Citronox in hand is no longer
  seen from inside (PR 245); editor cages no longer flicker against the blocks next to them (PR 259); the inventory bar is
  over the helmet again and so are the menus, and the hit, death, bomb and teleport fades go under the helmet, as in the
  original (PR 231); Moonlight Painting retouched and the Mystery Kube's question mark the right way round (PR 286); the
  leaves of a thick forest cost less to draw (PR 276).
- Fixes: sounds start in the frame that asks for them (one frame later before) and in the browser the first one is no longer
  late (PR 234); a block mined with an empty slot selected is no longer placed back while the button is held (port change: in
  the original it was placed back too, PR 240); the mouse wheel works with a Mac trackpad or a smooth wheel, and Shift +
  wheel also changes the slot (PR 248); in the browser a middle click no longer swallows the next key, and in multiplayer the
  hangar and the mothership keep your creative mode (middle click, palette; PR 251); the ship's canteens have one content,
  the one on board: in the hangar they do not open and cannot be removed when full, and what the old hangar left without a
  canteen comes back as an ESCorp gift (PR 252); when leaving the hangar online, a ship the server refuses no longer stays
  built (PR 256); another player's laser no longer crosses the whole planet near its edge, and the debris of what they break
  shows next to them (PR 260); what is sold in the mothership shop no longer comes back to the inventory in multiplayer (PR
  263); online, canteens open as soon as the button is released (PR 270); picking up a pile of drops no longer kicks you for
  "Too many messages" nor leaves crystals that cannot be picked up (PR 349); a game saved inside the ship comes back inside
  even if the ship has moved (PR 310); a sea that drops no longer comes back one layer up when the planet is loaded again (PR
  311); other players' systems keep their place on the map (PR 312); any handed-over planet can be abandoned (PR 319); the
  host is no longer refused by their own server's password (PR 317) and hosting on a busy port says so instead of opening an
  empty world (PR 300); the inventory order in the mothership no longer goes back (PR 321); what is left loose aboard
  (synthesizer output, thrown items) goes to the inventory when leaving (PR 322); several quick moves in a canteen no longer
  jump back (PR 323); `settings.json`, `multijoueur.json` and `.kube` files are no longer left empty if the game is cut while
  writing them (PR 320); a broken save or `settings.json`, a LAN reply or a broken server no longer close or freeze the game
  (PRs 332-337, 343, 344, 346 and 347).
- Browser (PRs 236, 272, 297, 298 and 326-331): after piloting, the mouse comes back with a click, and Space or Enter leave
  the ship; on wide screens the game takes the window width (984 px before); the game opens in one tab at a time per account
  (another tab offers "Play here") and a forgotten tab no longer writes over a game saved elsewhere; the game is sent when
  the tab closes; a world deleted elsewhere no longer comes back; if the account refuses a save or the server is not
  answering, the game says so; a dead connection is noticed after 45 s; a huge kube no longer freezes the editor.
- Server and security (PRs 289-293, 302-306, 315, 316, 318, 340 and 341): limits on connections, messages, web requests and
  what is decompressed; stricter Eternaltwin login; the sessions of a banned or logged-out account close their game; a hosted
  server's password is stored with PBKDF2 (older ones are converted at the next good login); on Windows the secure randomness
  no longer depends on PowerShell; UPnP only talks to the LAN router and its port mapping lasts one hour and is renewed; the
  host's logs no longer fill the disk; a jump of the system clock no longer disconnects everyone; an error no longer stops
  the server or the other planets.
- Test bench: frame times (`perf`), block families for hardness and charges (no duration changes, PR 265) and a script or a
  network test for each fix (see `port/RESUMEN.md`).
## v1.1
- **Galaxy55 in the browser, on the Eternaltwin multiplayer server** (port addition, PRs 177, 189-197, 199 and 201-203): play
  at https://galaxy55.eternaltwin.org with your Eternaltwin account, nothing to install. The menu opens the Eternaltwin world
  first, an adventure multiplayer world for everyone that the server keeps (the pause has no "Save"); there are also up to 3
  solo worlds, kept in the account. The Eternaltwin world only has official blocks, equipment drops on death and trading is
  done with the merchant robot ("Contact ESCorp" from the ship keeps the contracts and upgrades, without "Trade"). The kube
  editor downloads and imports `.kube` files. Players stay connected while their tab is hidden, and the game says so when the
  server restarts. The site presents the game, with a link to the Discord, and the menu has a What's new box. The PC version
  does not change, with its multiplayer and its dedicated server.
- **Stairs** (port addition, PRs 184 and 211): seven stairs that look like their wall: Wooden Stairs, Rock Stairs, HardRoq
  Stairs, Armoured Stairs, Frost Stairs, Soft Rock Stairs and Brick Stairs. Recipe: 2 blocks of the material in a line and 1
  on top of either of them make 2 stairs. They are placed facing the player (aiming at the side of a block, the high part
  leans against it; on a floor or a ceiling, towards where you look), you walk up them without jumping and walk down without
  falling. Waterfalls and lava do not break them; in the hangar none of them counts as hull (Armoured Stairs in a wall leave
  a hole). The robot buys them but does not sell them. The kube editor has the Stairs shape.
- **Reworked chat** (port addition, PRs 204, 213, 214 and 222): messages up to 255 characters (200 before), the time on each
  line and names in colour (yours in green), also in the player list (Tab); more history while typing (wheel, Page Up and
  Page Down), Up and Down to recall what you sent, `/r` to answer the last private message, `/clear` to empty the chat and
  `/help` to see all this. What nearby players say shows for a few seconds in a bubble above their name. The chat lasts the
  whole session and earlier lines show again when you log in and when you land. Players arriving on and leaving the planet
  show in grey, and Options > Chat hides your own deaths, other players' deaths, joins and leaves, and planet arrivals and
  departures.
- **Deaths by cause** (port addition, PR 205): fall, lava, acid water, drowning, quicksand, embers, stinging dryads, ancient
  bomb or other, with 8 lines per cause. Solo, the line shows at the bottom of the screen; in multiplayer it goes to
  everyone's chat, in red, at most once every 5 minutes per player.
- **Star names** (port change, PR 185: in the original they were the same in every universe): sectors, systems and planets take
  their name from the sector seed: a Latin constellation for the sector (Sector Lyra), a star or a Bayer designation for the
  system (Capella, Epsilon Lyrae) and, for the planet, its star and orbit (Epsilon Lyrae III) or a mythological name (Thalassa,
  Hyperion Borealis). The same seed always gives the same names; existing universes get the new names. On the sector map,
  system names no longer overlap (PR 188).
- **Multiplayer** (port addition, PRs 198, 206, 207 and 215): simpler planet access: board computer > "Planet access" lists
  the guests and the connected players, one click gives or removes access and handing the planet over is on the row; guests
  build, break and craft like the owner (no more visitor role; older games give nobody more than before). A guest can give up
  a planet from its window on the map or from the board computer. The player list says where everyone is (Space, Hangar,
  Merchant robot or the planet type). Other players fade into the fog like the terrain and their name shows at any distance
  (before, "?"). Administrators can send blocks to a connected player as a gift: a notice shows at the top right and the gift
  is collected in board computer > Storage. The roles are now called Administrator and Moderator, and the server team has
  administration and moderation tools (PRs 193, 194, 200, 208 and 209).
- **Kube editor: Block page** (port addition, PRs 179, 210 and 212): next to Model, the kube's name in French, English and
  Spanish, "Craftable" and its synthesizer recipe (up to 4 layers, each with a game block or another editor kube, and how
  many it makes), with a warning when the recipe cannot work. The game uses that name in the current language and the recipe
  in the synthesizer and in the ESCorp database, also in multiplayer. The first time the editor opens, a window invites
  players to make lots of kubes and send them on the Galaxy55 Discord. Boxed plants are no longer listed in the editor's game
  kubes (as a model they only gave the box).
- The ship needs its assembly slabs together (port change, PR 186: one was enough before): they all touch side by side, form a
  2x2 square like the default ship, and each has 2 empty blocks above it and can be reached on foot. Craft zones are the slabs
  touching each other (an extra slab next to the square no longer splits it into strips). Ships from before keep flying as they
  are; the rule applies when saving in the hangar.
- The Dead city is gone, with its five blocks (PR 182): it was never finished (probability 0 in the original) and only showed in
  New game, in creative. Other planets do not change. A save whose biome this version does not know opens as Autumn, with its
  changes in place, instead of closing the game (PR 181).
- In creative, the player (in multiplayer, an administrator or a moderator) breaks bedrock placed by a player; the terrain's
  bedrock still cannot be broken (PR 183).
- Hangar, map and menu (port addition, PR 223): in the hangar, the exit-without-saving window answers the keyboard and the
  gamepad; on the map, the ship's position inside a solar system is saved; water waves move on the main menu's planet; the
  icons of small blocks are bigger and centred; the unknown-blocks warning says which version saved the game.
- Faster loading (PR 224): on PC, large planets load about twice as fast (a giant, from 16-17 s to 7.5 s) and planet
  generation is about 40% faster, with exactly the same worlds; the star map gets ready sooner and in the browser opens
  without freezing the loading screen; arriving in a system no longer pauses; the first sound of the game no longer freezes
  it. The keyboard and the gamepad used together no longer double the speed.
- Fixes: in multiplayer the tutorial goes on after landing (it kept asking to go down through the teleporter, PR 190); in
  multiplayer, placing a turned stair, door or painting in the hangar no longer makes the server refuse the ship (PR 218);
  the ship's chests hold the same things in the hangar and in the mothership (they looked empty and a deposit could be lost
  or duplicated); the rest of a partly picked-up stack stays at the player's feet; in creative, no more life bar or blue
  healing flash; the map no longer keeps its textures in memory each time it opens; the on-screen help stops before the
  notices on the top right; on macOS, the kube editor's Open folder button works (PR 223); editor kubes keep their name after
  a mystery kube (PR 180); bottom notices no longer cover the buttons of menus, panels or the map (PR 216); buttons, texts
  and notices stay inside their panels and the window (long pseudos, inventory bar under the menus, recipe cards, password
  window; PR 219); the chat and player names no longer show over menu screens (PR 217); an emoji is no longer cut into pieces
  at the end of a message and shows as one character; the chat and pseudos drop invisible characters, right-to-left overrides
  and stacked accents; a very long word no longer runs out of the chat or the bubbles; a name list, a history or gifts that
  are too long no longer disconnect from the server (PR 222); the options are no longer saved again when nothing changed (in
  the browser, no more "Saving…" when leaving the options without touching anything; PR 227).
- Test bench and server (PRs 177, 178, 189 and 219): the multiplayer server also compiles for Node.js with PostgreSQL and
  deploys with Katal (`port/eternaltwin/README.md`); the ESCorp database can show a description for each block (no texts
  yet), with an export and import tool for whoever writes them; WsBots checks a server through its WebSocket and
  `port/dev/ui_fit.ps1` checks that nothing leaves its panel in the three languages and seven window sizes.
## v1.0
- **Multiplayer** (port addition, PR 156): Multiplayer button in the main menu, between New game and the Kube editor, with saved
  servers and local network games (status, players, ping, version), add and edit, password and nickname. "Create a game" starts
  from a saved game (or a new one), which stays the same game: the list marks it "Multiplayer", played alone without network it
  keeps what was done in multiplayer, and it can be hosted again. You choose the server name, the port (55055 unless changed;
  the host can change it during the game), the password, whether it shows on the local network, UPnP (if the router refuses,
  the game tells which port to forward by hand) and the death drop. Dedicated server without a window: `Galaxy55_Serveur.exe`
  (`.sh` on Linux and macOS; console: `stop`, `list`, `kick`, `ban`, `op`, `say`, `port`…). Secret identity without an account
  (`identite.g55`, in the data folder: copy it to keep it and never give it to anyone), encrypted connection and the same version
  required for everyone. Players on Windows, Linux and macOS play together.
- In multiplayer (port addition, PRs 156, 159 and 174) each player has their own galaxy. Their planets open to explorer guests
  (they build, break and craft) or visitors (they only visit, with what they are allowed: chests, blocks, picking up); a manager
  can open theirs to visits by the whole server. A planet can be handed over (the receiver needs a free license) or abandoned,
  and the host's system shows up on the guest's map, with Kube's padlock and camera icons. On a shared planet only the owner
  pilots their ship and everyone lands where it is left. Other players are cones with their name and laser; world, planet or
  private chat (T; `/m nickname text`), player list (hold Tab) and Pause > Multiplayer options, where managers name managers,
  kick, ban and change the name, the password, the local network and the death drop. Creative mode and unlimited licenses are
  rights apart from the manager role (PR 174): the owner has all of them, a manager only gives or takes those they hold, and in
  a shared adventure game nobody has them, not even the host (they are stored in `droits.txt`). The server decides everything
  that creates or destroys items (inventories, loose items, chests, death, ship, synthesizer, hangar, shop, contracts, licenses,
  per-player comets, tutorial): no duplication, checked by an endurance test. Editor kubes are sent by the server (the host's,
  or those of `serveur/kubes` on a dedicated server), with nothing written on the player's disk. In multiplayer the pause does
  not stop the world.
- **ESCorp upgrades** (port addition, PR 164): the ESCorp upgrades screen (on-board computer > Contact ESCorp) has its first six
  upgrades, paid with hexalite: "Storage expansion" (+2 block slots per level, 200 x level, from 4 to 20 slots in two rows),
  "Storage tanks" (+24 Citronox, +12 Etherium and +2 pink charges per level, 300 each, no cap), "Extra exploration license" (+1 per
  level, 500 x level, from 3 to 10; hidden with unlimited licenses), "Equipment backup: comets" (250) and "Equipment backup: main
  planet" (500; tied to your current main planet, lost when it changes), switched on and off for free, and "Life buoys" (50
  each: a death or Shift+K that would leave the equipment on the ground uses one and you keep everything; their count shows on
  the right of the item bar). The backups and buoys are hidden when the game or the server does not drop the equipment. In
  multiplayer each player has their own and the server replays every purchase.
- **Christmas tree** (port addition, PRs 161 and 175): the first calendar event. From December 1st to 31st, about 1 in 5 planets
  discovered on those days has a Christmas tree: a 2x2 Frost Wood trunk, three tiers of Fir Tufts, two spiral garlands, a crown
  of Christmas Leaves (a new block, with small lights that give light), 6 Christmas Kubes around the trunk and a disc of Frozen
  Earth, all snowy; while the event runs, snow falls over it on any planet. The tree stays on its planet after December (what is
  built on it does not float and what was broken does not come back), and planets already visited never get one. The ESCorp
  database lists it while the event runs, once identified or if a planet of the game has one. The robot buys Christmas Leaves
  but does not sell them. The day is the PC's (in multiplayer, the server's).
- **Boxed plants** (port addition, PR 169): "Boxed Stinging Dryad" (Iron below and Stinging Dryad on top), which hurts like the
  plant, and 7 plants in glass, a Basic Glass cube with the plant inside that neither heals nor hurts (Basic Glass below and the
  plant on top): Tall Grass, Mauve Sbeleleb, Blue Sbeleleb, Stinging Dryad, Underground Dryad, Wild Calendula (still gives
  light) and Hangvine. They are always recovered when broken, liquids do not break them, and the robot buys them but does not
  sell them. The Boxed Calendula and the Boxed Stinging Dryad also heal or hurt when you touch one of their sides, not only when
  standing on them (port change).
- **Solid Ember** (port addition, PR 168): the hot twin of Solid Nitrogen. When placed it removes the water of its sphere (the
  freezer's: radius 4, 251 cells), the sea, placed water and cascades, not lava or quicksand, and keeps water out while it
  stays: under the sea it opens a dry bubble and cascades flow over it. When removed, the water comes back. The sea level does
  not drop because of it. Water and cascade sources cannot be placed in its sphere (red message, the block stays in hand).
  Recipes: 8 Basalt (two 2x2 layers), or Iron below and Lava on top, 2 each. The robot buys it at 50 but does not sell it. It no
  longer snows inside a bubble under the sea.
- **Kube editor: line and selection** (port addition, PR 167): a Line tool (L or 5), previewed while dragging (right click:
  eraser; Shift: horizontal, vertical or 45°; with the mirror), and Select (R or 6): drag a rectangle, move it (Ctrl: a copy),
  Ctrl+C, Ctrl+X, Ctrl+V, Delete and Ctrl+A, with Copy, Cut, Paste and Delete buttons under the tools. A paste floats where it
  was copied, also on another face or in another kube, until Enter or a click outside; Esc or Ctrl+Z cancel it, and its empty
  pixels keep what is underneath. The clipboard lasts while the game is open.
- **Hexalite** (port change, PRs 151 and 164: in the original they had no name and the port called them bonus): the green
  crystals are now called Small Hexalite Crystal, Hexalite Crystal and Large Hexalite Crystal, what they give Hexalite, and
  their anomalies Hexalite crystals and Underground hexalite crystals. Saves do not change.
- **Lava springs and lava falls** (port addition, PR 150): in the ESCorp database, the cave lava source and the lava cascade are
  anomalies of their own, Lava spring and Lava fall, with their notice (before, they were announced as Underground spring and
  Waterfall, of water). Planets do not change; a save that already identified a lava source as Underground spring keeps it.
- **Planet generator, versions 2 and 3** (port change, PRs 170 and 171): generated lava and cascades break the herbs and plants
  they meet, as in the game, instead of stopping above or beside them (Mars volcano flanks, Winter Peaks cascades: with version
  1, 813 stopped cells in 42 of 260 test planets; with version 2, none), and generated cascades run from their source (cave
  ceiling ones hung as a single block: 23 of 240 planets). **Only on planets visited for the first time**: those already
  visited keep their version and do not change.
- Release a license (port addition, PR 159): on-board computer > Exploration licenses > "Release a license" lists the licensed
  planets, except the main one and the one you are on, with their biome; releasing one asks for confirmation and works like
  Abandon on the star map. In multiplayer each row says who is on the planet and has "Access"; a planet with other players on it
  cannot be released or abandoned.
- The Etherium charge now breaks Ancient Rock and the fossils (both Fossils), and so the Ancient Bomb too; the pink charge only
  breaks the Black Heart, which takes as long to mine as before (port change, PR 173: in the original the pink charge broke
  them). The merchant robot no longer buys or sells Ancient Rock, the fossils, the Ancient Bomb, the Black Heart or Black Light
  (they show greyed out in the shop).
- The Boxed Calendula is always recovered when broken and the Wild Calendula drops itself 1 time in 10 (port change, PR 152: in
  the original, 9 in 10 and 1 in 20). In the synthesizer area and in the hangar everything is recovered, as before.
- Dying aboard the ship, above any planet or comet, no longer leaves the equipment in a container: you keep it, in solo and in
  multiplayer (port change, PR 164). Containers already left aboard still load and can be picked up.
- Pink charges: 10 at most in the inventory and 2 in the ship storage (port change, PR 164: 20 and 5 before; 20 in the
  original's inventory). A game that has more keeps them: they can only go down. The storage counters read "/ 24",
  right-aligned, and "/ ∞" for hexalite.
- Charge notices (port addition, PR 155): in the tutorial, a charge picked up pulses with a halo and "+3 Citronox charges" shows
  next to the counter for 3 s. Mining a block without the charge it needs shows the notice "Laser · Missing charge" at the top
  right, with the charge's name and icon (the original said nothing): a single one while you keep mining, gone 2.5 s later.
  Nothing in creative or on the synthesis area.
- Tutorial (port change, PR 154): only Bauxite and Aluminium, what its recipes need, can be put on the synthesis area; any other
  block is neither placed nor spent, and the area says why in red for a moment.
- In creative, the F key line (coordinates and FPS) shows "Anomaly: <name>" under it when you are inside an anomaly or standing
  on it (port addition, PR 162).
- The keys help at the top left is off by default (PR 157): turn it back on in Options > Interface > "On-screen help". It goes off
  once for everyone, older games included, and whoever turns it back on keeps it.
- Higher framerates (PR 163): chunks of the planet out of view are no longer drawn, with no change to what you see. On the test
  PC, without VSync: a size 3 planet goes from 71 to 138 FPS standing and from 75 to 190 walking; a size 1 planet, from 82 to 219
  and from 105 to 288 (medians).
- Water seen through other water no longer changes with the view angle (PR 158): no pale or saturated parts in water mounds or
  straight cuts at chunk borders, no stepped patches over the submerged leaves of Autumn flooded forests and no dark cube of
  submerged ice seen from one side.
- With a Mac trackpad, the ESCorp database no longer jumps back to the top while scrolling down, and the shop, the palette and
  the item bar no longer change page or slot by themselves (PR 153). A very slow gesture does nothing.
- Mining the block under a Hexalite Crystal no longer leaves its brown base floating, nor the Citronox Plant of Frozen Earth
  (PR 166, a bug of the original).
- Less work after using the synthesizer (PR 172): the particles of its area's blocks no longer create 1.5-1.8 MB per frame (now
  about 50 KB) and the ship's meshes no longer grow with each craft. A player with an Intel HD 4600 on Linux saw the game get
  slower when using it; it is not reproduced here (to be confirmed that it is fixed).
- On Windows, the zip starts with `Galaxy55.exe` (OpenGL), `Galaxy55_DX.exe` (DirectX) and `Galaxy55_Serveur.exe` (dedicated
  server, in its console), instead of `jugar.bat`, `jugar_dx.bat` and `galaxy55-serveur.bat`, which stay in the repository to
  run what you build (PRs 156 and 176). If the server cannot start (port already in use…), its console stays open with the
  error.
- A mystery kube (unknown block) keeps its name when broken; a save from a newer generator warns before opening (before, it was
  silently generated with this version's); a ship that was never piloted no longer moves if the terrain changes, since its spot
  is saved at the first landing (PR 175).
- Multiplayer, compared with the test builds (PRs 160, 165 and 175): the turned armoured door and turned paintings can be placed
  in survival; the license limit applies and the map shows every shared planet; Main menu, Quit or closing the window close the
  session after saving (a solo game played afterwards was no longer saved to its file); an emoji in a nickname, the chat or a
  name no longer crashes the server or the game; turning one way for a long time (with a gamepad), piloting the ship, or a death
  container that does not fit in the inventory or has just landed no longer get you kicked; the server no longer stops on an
  error in a message, its database or a file, and its editor kubes no longer change when the game gets new blocks; "Yes" to the
  tutorial question really starts it; the mining turbo works; breaking a block makes the vines, leaf curtains and windows above
  fall and liquids flow, as in solo; an identity that cannot be read is no longer replaced without a warning.
- Packages (PRs 156 and 175): the Windows zip includes the dedicated server; Linux has its own zip (`-linux`), with HashLink
  1.16 and SDL3 in its `hashlink` folder (nothing to install on 64-bit Linux with glibc 2.35 or newer), and macOS its own
  (`-mac`), with the C code and `compilar.sh`, which builds "Galaxy 55.app" once on the Mac. A GitHub Actions workflow also
  builds a self-contained macOS app (Apple Silicon) for each `v*` tag and adds it to its release if it exists.
- Test bench (PRs 156-175): headless tests of the network (world, items, economy, ship, hangar, comets, tutorial, kubes and
  endurance) and of the encryption, `port/dev/multirun.ps1` to open several games at once and `port/dev/mp_*.txt` scripts;
  `--date=YYYY-MM-DD` for calendar events; the planet checker counts stopped liquids (`--liquidos`).

## v0.9 — pre-release
- PRs 130-139 merged: special contract listed first (130), ESCorp Container drag and drop (131), ship storage on the board
  computer (132), dying leaves your gear in a container plus an option to turn it off (133), clicks outside a dialog no longer
  reach the menu below (134), green bonus crystals and other charge blocks in the creative palette (135, 136), mouse wheel wraps
  around (137), a thrown stack of charge blocks can be picked up (138) and a "Contact ESCorp" menu with trade, contracts and
  upgrades (139). All port additions or changes.
- Board computer (port change, merging 132 and 139): Storage keeps its own button; Trade and Contracts move into the ESCorp submenu.
- **New planet generator** (port change, PRs 143 and 146): it follows the original's steps, but each step, structure and bonus
  has its own randomness, and structures are placed by region in a fixed order; so a new structure will only change the planet
  inside its box, and each planet remembers the generator version it was first visited with. Planets are no longer identical
  to the Flash version's. **Older saves change**: their planets are generated with the new generator, what you built is still
  there, but the terrain around it may change (holes, blocks floating or buried); the list marks them as "Old save" and warns
  when they are opened.
- **Saves as `.g55` files** (port change, PR 146): each game is a single file in `saves` that stores blocks by name. A save with
  blocks from a newer version no longer loses anything: they show as mystery kubes and are saved as they are (they used to be
  deleted, with a copy). Much smaller (a test save goes from 791 KB to 1.9 KB) and faster to save and read; the previous file
  is only replaced once the new one is complete (if the game closes halfway, the previous one stays). Older `.json` saves are
  converted when played, and the `.json` and its thumbnail move to `saves/backups`. A save that can't be read is listed as
  "Unreadable save".
- **Paintings** (port addition, PR 141): the 16 paintings of CroqueMotel (Motion Twin) are in the creative palette. A painting is
  a thin plate stuck to the wall you aim at, turned towards the player; it can't go on a floor or a ceiling. Light goes through
  it, water and lava break it and, if its wall is removed, it falls with its block. The kube editor has a new shape,
  "Painting (on a wall)", with three models.
- **Kube editor kubes in your world** (port addition, PR 129): in a creative game, the `.kube` files of the `kubes` folder (made
  in the kube editor or dropped there) come last in the palette, with a cyan corner, and are placed and broken like the other
  blocks, with every shape of the editor (the door that opens and the plane that turns too). Up to 128 per game. A retouched
  kube shows its new look the next time the game is loaded; a deleted one turns into a mystery kube and comes back with its file. Adventure games don't load them
  and they can't be placed in the hangar.
- **Version of each save** (port addition, PR 127): the saves list shows, at the bottom right, the game version that created the
  save and the one that last saved it ("Version 0.8.1", or "Versions 0.7 to 0.8.1" when they differ; "?" for a save made before
  this change).
- Walking climbs plates without jumping (port change, PR 140; in the original they stopped you like a wall): Wood Plating,
  Armour Plate, and a plate then a full block in two steps. The view rises smoothly. A full block, or a plate under a ceiling
  with no room for the head, still stop you.
- Faster loading (PR 146): the planet is generated 2-3 times faster and in the background, with no 0.5-1 s stops on the loading
  screen, and the mesh of a large planet is uploaded in 0.2-0.8 s (2.6-3.7 s before).
- The star map opens without freezing the game (PR 144): taking off stopped it for about 9 s; now the loading screen keeps
  responding and its bar moves while the backgrounds are drawn (8-12 s on the test PC). Entering a system is faster too
  (about 130 ms, 200 before).
- With an Intel HD 4600 on Linux (Mesa), waterfalls and gems are no longer invisible or black, glass no longer shows only its
  frame and the main menu is drawn (PRs 126 and 128, checked on the affected PC). The stars look the same.
- Acid water seen at a grazing angle is no longer covered in thin streaks, like rain (PR 148): at a grazing angle the water takes
  the mean colour of its texture; seen from above it is unchanged. The other waters also lose their far-away moiré.
- Kube editor: `datagen.txt` no longer gives a price to the variants of a door (turned, open) or of a plane (turned), so they
  stay out of the creative palette, like the game's own doors and windows (PR 142).
- In French, the "Drop equipment" option is called « Dépôt de l'équipement à la mort » (« Équipement à terre » before, PR 147).
- Test bench (PRs 145 and 146): `port/dev/runall.ps1` runs every script and compares two builds; scripts find what was generated
  (`find`) instead of using fixed coordinates; test runs no longer stop on their first frame.

## v0.8.1 — pre-release
- **Inventory screen** (port addition, PR 125): in adventure, I (or R3) opens a panel with the 10 slots of the bar: drag, split
  stacks, throw outside the panel, Minecraft style. In creative, I still opens the palette.
- **Creative to survival** (port addition, PRs 121 and 125): a game created in creative can switch to survival and back (button in
  the palette and in the inventory screen). The mode is saved with the game.
- **Palette search** (port addition, PR 122): a field in the creative palette filters blocks and kubes by name.
- **ESCorp special contract** (port addition, PR 123): once per game, 16 Red Earth give an ESCorp Container, no time limit. New
  "Contracts" step in the tutorial.
- The helmet visor follows window resizes with the on-board computer, the pause menu or a panel open (port change, PR 120); there
  were dark bands or its edges went off-screen.
- The creative palette no longer lists Acid Water twice (PR 124).
- **Custom key bindings** (port addition, PR 118): Options > Controls > Customize keys. 28 actions, up to 4 keys or mouse buttons
  each; a key another action already uses turns red, and a button puts back the default keys. Saved in `settings.json`. The
  on-screen help and the tutorial show the chosen keys. Esc, menu keys, the mouse wheel and the gamepad do not change. The
  "A/D and arrow keys" option is renamed "Left and right".
- **Selection frame** (port addition, PR 117): new option in Options > Interface to hide the orange frame on the targeted block.
  On by default.
- **More than 255 different blocks per world** (port change, PR 116): each cell stores its block on two bytes. No more blocks
  refused for lack of room. Saves do not change. The world uses twice the memory.
- The invisible kube shows translucent when dropped on the ground and in the hand (port change, PR 119); it could not be seen.
- Repository: the `port-hashlink` branch, a copy of `main`, was deleted. All work is on `main`.

## v0.8 — pre-release
- **The kubes of Kube** (port addition): its 77 blocks (Motion Twin, 2010) are in the game as full blocks, with their
  textures, light and transparency, in the creative palette and the ESCorp database. Kube Water and Kube Lava run down their
  sides as in Kube, but they do not flow nor hurt. Each one is also in `port/kubes` as a `.kube` file, to retouch it in the
  kube editor. A world only holds 255 different blocks: if a new one no longer fits, it is not placed and not used up.
- **Invisible anomaly** (port addition): on about 1 normal planet in 8 (not on comets), a 4x4x4 cube floats 10 to 20 blocks
  above the ground: 8 Kube Chests wrapped in Invisible kubes. The invisible kube looks like the sky behind it and hides what
  lies further; through Tinted Toughened Glass or Black Ice it shows as under a black light, with blue edges. The ESCorp
  database counts it as an anomaly (identified when passing below or beside it). Planets without it are unchanged and saves
  stay valid.
- **Kube gems** (port addition): in the synthesizer, a Kube Chest gives a random Ruby, Sapphire, Emerald or Amethyst (a
  Mystery Kube shows before crafting); 8 matching gems make a Shade and 8 Shades a Teleport, which does nothing yet. In the
  database, the chest recipe shows its four possible results.
- **Coloured Toughened Glass** (port addition): Toughened Glass with a gem on top makes Red (Ruby), Blue (Sapphire), Green
  (Emerald) or Pink (Amethyst) Tinted Toughened Glass. They are ship blocks, lighter than the Tinted Toughened Glass and,
  unlike it, they do not reveal invisible kubes. The merchant robot buys them at 100 and does not sell them.
- **Mothership shop** (port addition): the merchant robot's stall is in the middle of the hangar, between the two rows of
  bays (it was in the nose, far from everything). It is an open stall built from ship blocks, with an invisible wall over the
  counter. No more computer: the robot turns to face you and, when you click on it, you talk to it in a window like the
  Contracts one: 1. trade (the shop), 2. chat (tips, rumours and robot jokes) and 3. goodbye, with the number keys, the
  mouse, the arrows or the gamepad. Trading is off during the tutorial.
- A game saved inside the mothership loads inside, where you were (it used to open on the star map).
- Synthesizer (port change): recipes give more. Wood (Grozarb and Frost Wood too) makes 4 planks (2 before), 4 planks in a
  square make 4 wood platings (1 before) and many recipes make 2 instead of 1 (window frames, columns, rock tiles, leaf
  curtain, glass, armoured door and plate, aggregates...).
- New recipes and blocks (port addition): **Rock Column** (2 rock stacked) and **HardRoq, Soft Rock and Frost Tiles** (8 of
  their rock in two 2x2 layers), 2 per recipe. The **ESCorp Canteen** is crafted from 8 iron in two 2x2 layers and shows in
  the creative palette (there was no way to get one). The Lumen Rock Trunk is made from 2 Dead Lumen Rocks (2 moon rock
  before), which always drop, so the recipe works in adventure.
- Merchant robot (port change): what is crafted from what it sells no longer resells for more than its ingredients cost
  (planks 3, basic glass 4, lumine and lantern 12, hull plating and toughened glass 100...). Citronox charges cost 20 (120
  before), the space engine 1000 and the ESCorp Canteen 400. It no longer sells, though it still buys them, walls and tiles,
  columns, ship parts (aluminium stays on sale to craft them), the ores and crystals found on planets, what only anomalies
  give and other rare finds. It neither sells nor buys kubes, special blocks (except the space engine and the canteen), old
  citronox and blue etherium fragments.
- **ESCorp contracts in parts**: with only some of the blocks, "Give" hands over what you carry and the contract stays in
  progress at the top of the panel. It no longer expires with the board, can be finished whenever you want and the full
  reward is paid with the last block. It takes one line of the board (with 3 in progress, it is full). "Abandon" asks for
  confirmation: the blocks given are lost and nothing is paid. It is saved with the game.
- ESCorp database: kubes follow an order closer to the original one: first those of the planets, planet by planet (in the
  Space tab order), then those of comets and those only anomalies give, crafted blocks in the order of their recipes,
  special blocks and the kubes. Recipes go by material: wood, stone, ship, glass and light, aggregates, iron and devices,
  charges.
- Kube editor: a button next to "Auto-rotate" shows a 2x2x2 or 3x3x3 block of the same kube, to see how its faces join. The
  mouse wheel zooms toward the point under the cursor (50% to 600%), and numpad + and - toward the centre. Dragging the view
  turns the kube the way the mouse goes (it went the opposite way). Glass and ice look as in the world, front faces only (the
  back ones used to show on top).
- Block icons are smooth in the whole interface (inventory bar, palette, chest, shop, contracts, kube editor), as in the
  database: no more skipped pixels or jagged icons in a small window, and translucent ones (glass, ice, water, quicksand,
  armoured HUD, force field...) no longer look hollow or dark.
- The ancient bomb screen fade no longer flickers (port change, for people with epilepsy): in a chain or with several bombs
  in a row it lasts longer instead of starting again and rises again at most once per second (before, up to 15-17 red and
  white flashes per second). Damage and shake are unchanged.
- Loading a game saved by a newer version, with blocks this one does not know, no longer closes the game: it asks first and,
  if accepted, keeps a copy in `saves/backups`, deletes those blocks and tells what it deleted and where the copy is.
- The DirectX build no longer closes when the ESCorp database opens with something new in it.
- On arrival on a planet, the scene should no longer flicker for a few seconds on some PCs (to be confirmed on one where it
  happened): the spare database icons are finished on the loading screen. The game writes `gpu.txt` (graphics card and
  driver) in its data folder, to attach it when reporting a drawing bug.
- In French, the canteen is named "Conteneur ESCorp" ("EScorp" before).
- `jugar.bat` and `jugar_dx.bat` (when building) also find `hl.exe` directly in `tools-portable\hashlink`.

## v0.7 — pre-release
- **ESCorp database** (port addition), on the on-board computer, with three tabs: the **Kubindex**, with every kube of the
  game by category (pointing the laser at one spots it; having it in the inventory collects it, with how many times it was
  placed, broken and crafted, the recipes that make it and the ones that use it); **Space**, with the planet and comet types
  explored and the anomalies met; and **Recipes**, discovered when one of their kubes is collected. A notice top right says
  what is new and new entries are marked until looked at. It opens at once. In creative everything is known; in the
  tutorial it opens after the hull plating is made.
- **Comets** (port addition): small worlds that visit solar systems for a while (in each 2-hour slot, a system has a 1 in 6
  chance). Scanning one is landing, without using a license. Docking time is limited (1:30 to 15:00 depending on the ship's
  speed; it only runs on the ground) and, when it runs out, you go back to the ship. Taking off loses it. The cinder comet
  has Meteorite Bed rock, Charred Debris, blue etherium veins with Etherium Meteorites and lava, no water.
- No more stops when the start menu appears, on the loading screens, when arriving on a planet or loading the mothership
  (up to nearly a second before, and about 6 s on the first visit to the mothership).
- Falling into quicksand: touching it gives the hit of the fall, as on the ground, and the sand stops the fall (port change:
  in the original the damage came at the end, for the whole fall).
- A block broken in the synthesizer area or in the hangar always drops, even if elsewhere it only drops by chance; a drop
  buried under placed blocks comes out by the side instead of ending on the ship's roof (port changes).
- Away from the main planet, the on-board computer no longer offers "Pilot the ship" (it used to show it and refuse when
  pressed).
- The congratulations at the end of the tutorial go away on takeoff and last 12 s (16 before): they no longer come back on
  the next planet, followed by "this is your main planet".
- Kube editor: in French, the help says "enregistrer" again for Ctrl+S.
- With the ESCorp database open, the key help no longer shows behind its tabs.
- **Kube editor** (port addition): in the start menu, under New game. Draw the faces of a block pixel by pixel in one of the
  shapes the game already draws (cube, 6-sided cube, box, door, plant, panel, column...), watch it turn in 3D and save it as a
  `.kube` file in the `kubes` folder of the game data to send it to us. Any game block can be the starting point.
- The synthesizer computer also works with a block in hand and with right click (port change).
- Two quick clicks place both blocks (port change: the original did not place the second one if it came within 0.47 s).
- During the tutorial the synthesizer only makes aluminium and hull plating: the aluminium can no longer be used up on
  another recipe, leaving the tutorial stuck.
- The tutorial shows the green arrow to the emergency landing planet.
- Opening the on-board computer or the pause menu puts the pointer at the centre of the window.
- The game window opens at its size and with its title (it used to show small for a moment).
- The tall red grass no longer throws white pieces when broken.
- The floor under partial blocks placed together (e.g. four iron or aluminium ingots in the ship) no longer looks black
  (port change: in the original those blocks let no light through; walls and ceilings are unchanged).
- Kube editor: a kube named like a reserved Windows name (con, aux, nul...) can now be saved.
- **ESCorp exploration licenses** (port addition; in the original the server handled them): in adventure, scanning a planet
  uses a license, 4 in all (1 main and 3 exploration); unlimited in creative. The first scanned planet is the main one (with
  the tutorial, its planet). **The ship can only be piloted over the main planet**: elsewhere, the on-board computer does
  not offer "Pilot the ship". There, "Exploration licenses" shows them and lets you change the main planet (free the first
  time, then 1000 credits and 24 real hours between changes); on the map, "Abandon" frees a planet's license. Older saves
  give a license to visited planets and the start planet is the main one.
- The Options volume now applies to the sounds (0 is silence).
- A cascade behind glass is visible; the camera no longer enters the block above when climbing a cascade.
- Blocks can be placed on tall grass (it is trampled) and the placement ghost only shows where a block can go.
- Dropped blocks no longer shake on the ground; herbs drop their own herb.
- Snow only covers blocks on the snow planet and under the open sky.
- Fog depends on the distance and no longer changes when turning the camera.
- The on-board computer, the shop, the contracts and the licenses no longer pause the game (you keep healing in the ship).
- The merchant robot no longer jumps with the ship into a system; opening the map no longer closes the game on a slow PC.
- On-board computer buttons without the notes in parentheses.
- Partial blocks next to a neon light look lit again; the ship stays visible across the edge of the world.

## v0.6 — pre-release
- Repository: the files that only built the Flash version (`client*.hxml`, `build.bat`/`build.sh`, the SWFs in `release/`,
  `libs/heaps` and `libs/format_old`) are removed from `main`. They remain untouched in the `flash` branch. The game does not change.
- **Pilot the ship** (port addition): on the on-board computer, "Pilot the ship" moves it over the planet with WASD or the left
  stick (the mouse or right stick turn the camera) and E, Esc, B or Start leave it there. Always at the same height and free;
  it speeds up and slows down smoothly, turns to face where it goes and banks in turns, and when you leave it, it slows down,
  straightens up and lands by itself. The light beam shows where it will stay: it fades out at full speed and
  comes back when going slowly, stopping or landing. Only on playable planets: not in the mothership, the hangar or during the tutorial.
  The spot is saved per planet, also mid-flight; earlier saved games do not change.
- From **Cornor923** (thanks!, PRs 60-63):
  - **ESCorp contracts** (port addition; in the original they were server-side and are lost): "Contracts (ESCorp)" button on
    the on-board computer with 3 contracts to deliver blocks for credits (one base contract from the original's trivial
    blocks and two orders). The board is the same for everyone and changes every 30 real minutes; deliveries are saved with
    the game. Configured in `contracts.json` without rebuilding. Disabled during the tutorial. Starting credits drop from 500
    to 200, sent by ESCorp at the end of the tutorial (0 during it).
  - Lava makes the ancient bomb explode (port change: the original broke and dropped it, as water still does).
  - With a block in hand, it is placed in front of plants, models and partial blocks (it could not be before), and herbs and
    stalactites are overwritten when placing, as in the original.
  - From inside the ship, a window frame no longer z-fights with a neon light right outside it (back faces culled, like the original).
- Fixes for bugs found by **Sekhmet**: placing a block on top of the highest layer no longer uses it up without placing it; with
  your head inside a cascade source or quicksand you can aim at and dig what is in front, as in the original; quicksand, ice and
  glass no longer look hollow next to a cascade (port change).

## v0.5 — pre-release
- Fixes by Cornor923 (thank you!), merged from their PRs 17-30 (port change): no oxygen use underwater in creative; ice next
  to water is no longer cut into triangles seen from below; the creative palette help fits its panel and no block is marked
  when it opens; no gap under a block on the sea with waves on; after dying you stay in the ship (also when loading a game saved
  at 0 life); no damage in the hangar; trades with the robot are no longer lost when saving in the mothership and play time
  there is counted; on the map the ship has the same colors on every planet, keeps its heading when it stops and is centered
  on the hangar's ship.
- From the original, brought in by **Cornor923** (thank you!, PRs 31-51):
  - the camera and the HUD shake when blocks break and when you land;
  - the mining turbo works (power 3 within 15 blocks, with its HUD icon);
  - you slowly regain life in your ship;
  - the ancient bomb explodes when activated (and sets off the bombs it reaches);
  - Shift+K fades to white for about 3 seconds and puts you in the ship with full life and oxygen;
  - the view sinks when dying, rises with Shift+K and the teleporter, and dips a little when you get hit;
  - under water the field of view narrows and the sky takes the liquid's colour, with no stars;
  - the sea level drops by one block when the water flooding holes fills one layer of the sea;
  - fragments of the block fly off where the laser hits;
  - the original's starry sky on planets, turning as you walk;
  - mipmapped textures: the far landscape no longer flickers (port change: plants do not fade away with distance);
  - a visible selection frame, dropped blocks the original's size, icons and the planet loading bar like the original;
  - F2 saves a screenshot without the HUD and F shows or hides the coordinates and FPS (hidden at the start);
  - the break sound plays once per dropped block, chains included;
  - the canteen window no longer pauses the game and closes when you walk away;
  - the landing beam follows the ground under the ship (digging or building under it no longer leaves it floating);
  - in the hangar: no liquids or bomb, supports work (a door or a neon with nothing holding it falls) and digging is faster
    and needs no charges (port change).
- More from **Cornor923** (thank you!, PRs 52-59, port change unless noted):
  - **new start menu**: Continue opens the saved games list (play, rename, delete); New game asks for name, seed and mode
    (Creative: biome and size; Adventure: tutorial yes/no);
  - **guided tutorial** (port addition) for new adventure games, which start in space with an empty inventory, like the
    original; it can be skipped from the pause menu or the on-board computer;
  - the on-board computer no longer has the test shortcut to the mothership;
  - the selectors' "<" arrow goes to the previous choice; the Dead city shows its name and colour on the map;
  - in creative, a hard fall no longer shakes the screen like a hit;
  - an open ship door no longer counts as a hole in the hangar and doors are saved closed, like the original;
  - fixes lost when merging PRs 31-51 (turbo icon shaking with the HUD, test command help, READMEs).

## v0.4 — pre-release
- **Health and oxygen**, like the original: hard falls, lava, acid water, burning coal and acid herbs hurt; under water
  your oxygen runs out and then you drown; quicksand drowns you too; the healing plant and box heal. Health and oxygen bars
  at the bottom (only shown when not full) and a red or blue flash. When you die you go back to the ship with full health,
  without losing anything. No damage in creative mode.
- Options split into sections (General, Controls, Graphics, Interface): it no longer fitted on one screen.
- Plants and other models: you aim at what you see (their leaves, not the whole cell); with several plants together it is now easy to break the one you look at (port change).
- **Water waves**, the original's; they can be turned off in Options.
- Partial blocks (plates, iron, chests…): per-corner light like the original.
- Menu: a single small background planet; no more stutter while it is generated.
- **Flowing water** (the original `Process.hx`): the sea fills what you dig next to it up to its level; cascades and lava fall,
  spread and disappear without a source; grass gets covered and uncovered; anchored blocks and details break when their
  support is removed. Cascades and the water you place get lower at each step, with a sloped surface (port addition).
- **Merchant robot on the star map:** it travels between the sector's systems; click it and it stops and waits for you, and
  docking takes you into its ship (the mothership), with the shop. Leaving brings you back to the map. On the map, its ship has the
  shape of the mothership seen from above.
- **Taking off is leaving the planet**, like the original: the planet is unloaded (its changes are saved) and nothing is
  drawn behind the map. To go back, you land. If you save or close the game in space (or inside the robot's ship),
  "Continue" brings you back to the map where you were; the save list says "In space".
- Star map: Esc (or the gamepad's Start) opens a pause menu (Resume, Options, Main menu).
- The original **GPS arrows** on the map: they point to the planets you visited (and their systems) and to the robot (in orange).
- Options: a shadow of the block you are about to place and the name of the targeted block (small, bottom right); both can be turned off.
- Creative mode: the four waters (normal, dark, acid and winter) are in the palette.
- Fixes by **Cornor923** (thank you!): the bedrock (layer 0) is drawn and you can build on it; the main menu sticks to the
  edges on wide windows; the synthesizer uses the inventory's blocks first and keeps the area as a template (like the
  original); the game runs as `galaxy55.exe`, with its icon (Discord no longer says "Half-Life"); water and ice are drawn in
  the right order; blocks can no longer be placed inside a cascade source or quicksand; shop, chest, palette and map
  backgrounds cover the whole window; centered labels on the map buttons, clear of the Close button; names for many blocks
  that had none (snowy variants, charges, plants, bonus crystals).
- The block in the hand no longer shakes when walking.
- Fixes reported by Sekhmet (thank you!): key shortcuts (Tab digs and 1-0 are the 10 slots), blocks can be placed underwater,
  no snow under a roof or in caves, ice no longer drops a block when broken, a shadow of the block about to be placed, the name
  of the targeted block, and the freezer freezes nearby water and lava again.
- Linux: the zips use `/` in paths (they used to extract files with `\`); Linux steps from Sekhmet in the zip's `LEEME`.
## v0.3.1 — pre-release
- Options: vertical sync (VSync) and FPS limit (30, 60, 120, 144, 240 or unlimited).
- Fixes by **Cornor923** (thank you!): the liquid veil and menu backgrounds cover windows wider than 16:9, no dark
  patches through ice, the head no longer clips into blocks when falling or hovering, `jugar.bat` uses `hlw.exe` (no
  console) when present, and a French README.

## v0.3 — pre-release
- Hangar: rebuild your ship block by block, like in the original; leave through the teleporter to save it.
- Shop: buy and sell blocks for credits, with the merchant robot.
- Sound: the 12 original effects (footsteps, jump, landing, hard fall, jetpack, laser, breaking and picking up blocks).
- Fixed crosshair in the centre of the screen.
- Complete block names in Spanish, English and French (they used to show in Spanish or mixed).
- Chests: a tap opens them and holding the laser breaks them (their contents drop). In your ship, the computer and the
  doors can't be broken.
- Creative: palette with the gamepad (R3), copy the targeted block (L3 or middle click) and two new blocks, yellow and
  black plating, for hazard stripes.
- Mothership: deep space sky (Milky Way, nebulae, thousands of stars and distant galaxies), bays with hazard-stripe
  borders and an editor (`editar_nodriza.bat`).
- Fewer hitches when breaking or placing blocks, especially in the mothership.
- The ship teleport beam no longer disappears in the winter fog.
- Fixes reported by Sekhmet (thank you!): inside a liquid the screen and fog take its colour, like the original
  (quicksand no longer looks transparent); no snow under water; water has side faces; submerged ice stays behind the
  water; star map texts translated.
- Original French biome names (Terres Rouges, Rocaille sombre, Sables arides), found by Sekhmet on the old Twinpedia.
- Optional DirectX build (`haxe port\game_dx.hxml`, `jugar_dx.bat`), besides the OpenGL one.
- Mothership: unbreakable, better lit, doors closed, laser force fields on the hangars, 10 marked bays, your ship
  parked in yours (you spawn inside and its computer takes you back), and a shop with an animated merchant robot in
  the entrance tunnel.
- Gamepad: chests, shop and slot switching (LB/RB).
- The game no longer freezes for a few seconds at startup.
- `jugar.bat` works even when the PATH has folders with parentheses.

## v0.2 — pre-release
- Star map with the original animations (entering and leaving a system, hyperspace, flashes, server wait), common
  background with maelstrom; systems are generated in the background so it no longer freezes.
- Held block in the hand and break particles, copied from the original.
- Dead city selectable in New game.
- Fixes: deleting saves, removing the cascade source on the ship, dropped block spin, snow inside the ship.
- Changes from the original: the synthesizer uses the blocks in its area; breakable herbs and stalactites; curvature at
  60 %; snow mounds hiding a plant look like snow; camera zooms into the planet when entering.

## v0.1 — pre-release
First published native version: menus and saved games, planets identical to the Flash ones, digging/placing/jetpack,
creative mode, ship (teleporter, doors, synthesizer with the original recipes, computer), star map
(sector, systems, scanning and landing; the universe is part of the saved game) and a portable package with `jugar.bat`.
Known bugs: [`BUGS.md`](BUGS.md).

The earlier Flash version has its own changelog in [`docs/flash/CHANGELOG_flash.md`](docs/flash/CHANGELOG_flash.md) (Spanish).
