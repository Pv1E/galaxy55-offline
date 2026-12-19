# Port natif (Haxe 4 + Heaps + HashLink)

[Español : `LEEME.md`](LEEME.md) · [English: `README.md`](README.md)

Ce dossier contient le portage du jeu en application de bureau native, sans Flash. C'est un travail en cours (avec des bugs
connus, voir `BUGS.fr.md` à la racine du dépôt) ; le jeu Flash d'origine, avec ses fichiers de compilation et ses SWF, reste intact dans la branche `flash` (ici ne reste que le code original que compile le port).

## Jouer

**Dans le navigateur**, sans rien installer : [galaxy55.eternaltwin.org](https://galaxy55.eternaltwin.org), avec un compte
Eternaltwin. Le menu ouvre le monde multijoueur Eternaltwin (un monde d'aventure partagé par tous, gardé par le serveur) et
jusqu'à 3 mondes en solo gardés dans le compte ; le serveur et son déploiement sont décrits dans
[`eternaltwin/README.md`](eternaltwin/README.md). Sur un téléphone ou une tablette, le jeu affiche des commandes tactiles
(manette à gauche, glisser pour regarder, boutons pour l'action, le saut, l'inventaire, le chat et la pause ; une case se choisit
en la touchant dans la barre) ; le bouton Plein écran occupe tout l'écran, ou toute la page si le navigateur n'a pas de plein
écran (iPhone). L'Éditeur de Kubes du navigateur propose vos kubes à la galerie du site (`/kubes`), qui montre ceux que
l'équipe accepte.

Compilez-le (voir plus bas) et double-cliquez sur `jugar.bat`, ou téléchargez le zip portable depuis la
[release](../../../releases/tag/v1.1) et lancez `Galaxy55.exe`. Le menu de démarrage propose Continuer (la liste des parties : jouer, modifier ou supprimer ; chacune indique avec quelle version du jeu elle a été créée et enregistrée), Nouvelle partie, Multijoueur (ajout du portage, voir plus bas), Éditeur de Kubes (ajout du portage : dessiner de nouveaux blocs et les enregistrer en `.kube` dans le dossier `kubes` des données), Options et Quitter.
Dans Nouvelle partie, vous choisissez le nom et le mode : **Aventure** (comme dans l'original, inventaire vide) ou **Créatif** (notre ajout, avec biome et taille).
Personnaliser fixe la graine (« Seed ») et le dépôt de l'équipement à la mort (ajout du port, activé sauf changement) ; Modifier, dans la liste des parties, le change ensuite.
Les parties (un fichier `.g55` par partie, dans `saves`) et les réglages sont enregistrés dans `%APPDATA%\Galaxy55\` (modifiable avec la variable d'environnement `GALAXY55_DATA`), et les captures d'écran (F2) dans son dossier `screenshots`.
Votre identité du multijoueur (`identite.g55`) et votre liste de serveurs (`multijoueur.json`) y vont aussi ; le serveur d'une partie hébergée garde ses données dans `saves/<partie>.serveur`.
Le jeu y écrit aussi `gpu.txt`, avec la carte graphique et le pilote : joignez-le si vous signalez un bug d'affichage.
Le format des sauvegardes peut changer d'une version à l'autre : ne comptez pas sur le fait que les parties d'aujourd'hui fonctionnent toujours.

## Commandes

Elles se changent dans Options > Contrôles > Personnaliser les touches (ajout du port). Par défaut ce sont celles du jeu original (le déplacement et la physique sont copiés de `ent/Hero.hx` et `Game.moveHero`).

| Action | Touches |
|---|---|
| Se déplacer | W/Z/↑ avancer, S/↓ reculer, A/D et ←/→ de côté (dans les Options, elles peuvent faire tourner, comme dans l'original) |
| Regarder | souris (ou manette) |
| Sauter et jetpack | Espace ou Ctrl ; en l'air, jetpack (consomme du carburant, se recharge au sol) |
| Marcher lentement | X |
| Casque | H l'enlève ou le remet |
| Coordonnées et FPS | F les affiche ou les masque (masquées au départ, comme dans l'original) |
| Creuser ou poser | clic gauche, E ou Maj (maintenir). Main vide : vous creusez ; avec un bloc, vous le posez si quelque chose le soutient |
| Choisir une case | 1–0 ou molette de la souris (passe d'un bout de la barre à l'autre ; se désactive dans Options > Contrôles) ; Tab = laser de minage (main vide) |
| Jeter la pile choisie | R ou Suppr |
| Activer (ordinateur de bord, portes, bombe antique) | viser, appuyer et relâcher. En maintenant jusqu'à ce que le bloc casse, on le creuse : c'est ainsi qu'on ramasse une bombe antique sans la faire exploser (il faut une charge d'etherium, comme pour la roche antique). L'ordinateur du synthétiseur marche aussi avec un bloc en main et au clic droit (changement du portage) |
| Conteneur ESCorp (coffre) | viser, appuyer et relâcher. Le jeu continue : glisser-déposer entre le conteneur et l'inventaire (clic droit la moitié ou un, Maj/Ctrl + clic la moitié/un, double clic rassemble ; ou flèches et Entrée, ou croix, A et X), glisser hors de la fenêtre fait regarder et s'éloigner le ferme (Échap et B aussi) |
| Retourner au vaisseau | Maj+K (laisse ce que vous portez dans un conteneur, voir plus bas), ou entrer dans le rayon de lumière d'atterrissage |
| Piloter le vaisseau (ajout du portage) | ordinateur de bord > Vaisseau > Piloter le vaisseau : WASD ou stick gauche le déplacent au-dessus de la planète, la souris ou le stick droit tournent la caméra, E, Échap, B ou Start le laissent où il est (il freine, se redresse et atterrit tout seul) |
| Inventaire et palette | I : en aventure, l'écran d'inventaire (glisser, partager les piles, jeter dehors) ; en créatif, la palette de blocs (clic = mettre le bloc dans la case choisie, molette = page) |
| Pause | Échap |
| Sauvegarde rapide | F5 |
| Capture d'écran | F2 : un PNG sans le casque ni le HUD, à la taille de la fenêtre, dans `%APPDATA%\Galaxy55\screenshots\` |
| Plein écran | F11, ou Alt+Entrée sur PC (ajout du portage). Dans le navigateur, Échap ferme d'abord ce qui est ouvert sans en sortir |
| Multijoueur (ajout du portage) | T ou Entrée ouvre le chat, sur une planète ou dans l'espace (en pilotant, Entrée quitte le vaisseau ; Tab en écrivant : monde ou planète, dans l'espace les joueurs qui y sont ; `/m pseudo texte` : privé, `/r texte` : répondre, `/clear` : vider le chat, `/help` : commandes du chat ; flèche haut : messages déjà envoyés ; molette ou Page préc./suiv. : historique) ; Tab maintenu affiche les joueurs (un appui court choisit toujours le laser de minage). Ce que disent les joueurs proches s'affiche aussi dans une bulle au-dessus de leur nom. Options > Chat de discussion masque les morts, les connexions et les arrivées sur la planète. En se connectant, on retrouve les derniers messages du monde et ses messages privés ; en arrivant sur une planète, les derniers de son chat |

Il n'y a pas de touche pour courir, comme dans l'original. Manette : stick gauche pour se déplacer, stick droit pour regarder,
A saute et jetpack, B marche lentement, RT creuse, LT pose, RB/LB ou croix droite/gauche changent de case, Y jette, Back casque,
Start pause. Menus : flèches/Entrée/Échap, souris ou manette.

## Multijoueur (ajout du portage)

Menu principal > Multijoueur : les serveurs enregistrés et les parties du réseau local, avec leur état, leurs joueurs, le ping
et s'ils ont votre version. Rejoindre demande le mot de passe s'il le faut et, la première fois, si vous voulez faire le tutoriel :
chaque joueur commence dans sa propre galaxie. Il n'y a pas de compte : votre identité est le fichier `identite.g55` du dossier
des données ; copiez-le pour jouer avec elle sur un autre PC et ne le donnez à personne. Tout le monde, serveur compris, doit
avoir la même version du jeu ; les joueurs Windows, Linux et macOS jouent ensemble.
- **Créer une partie** héberge depuis le jeu une partie enregistrée (ou une nouvelle) : nom du serveur, port (55055 sauf
  changement), mot de passe, « Visible sur le réseau local », « Ouvrir sur Internet (UPnP) » et dépôt de l'équipement à la mort.
  La partie reste la même (la liste la marque « Multijoueur ») et se joue seule, sans réseau. Pour jouer par Internet, il faut
  ouvrir le port (TCP et UDP) sur la box si l'UPnP n'y arrive pas : le jeu dit lequel. Une partie d'aventure partagée ne donne à
  personne le mode créatif ni les licences illimitées, pas même à l'hôte.
- **Serveur dédié** sans fenêtre : `Galaxy55_Serveur.exe` (Windows), `sh galaxy55-serveur.sh` (Linux et zip `-mac`) ou
  `galaxy55-serveur.command` (à côté de l'app macOS), dans chaque téléchargement de la release, avec
  ses données dans le dossier `serveur` ; ou `hl port\out\server.hl --data DOSSIER --port PORT`. Le premier joueur qui entre est
  le propriétaire. Commandes de la console : `help`, `stop`, `list`, `kick`, `ban`, `unban`, `op` et `deop` (gestionnaires),
  `creative`, `nocreative`, `licenses` et `nolicenses` (droits), `say`, `save` et `port`. Ses kubes de l'éditeur sont les `.kube`
  de `serveur/kubes` (dans une partie hébergée, ceux de l'hôte).
- Dossier du serveur : `serveur.json` (options), `gestionnaires.txt` (propriétaire et gestionnaires), `bannis.txt`, `droits.txt`
  (mode créatif et licences illimitées de chaque joueur), `monde.sqlite` (les mondes et les parties des joueurs), `kubes.json`,
  `serveur.log` et `chat.log` (passés en `.1` et `.2` à 10 Mo). `gestionnaires.txt` et `droits.txt` se modifient à la main :
  ils sont relus tout seuls.
- En jeu : chat et liste des joueurs (voir Commandes) et Pause > Options multijoueur, où les gestionnaires nomment des
  gestionnaires, expulsent, bannissent et donnent des droits (seulement ceux qu'ils ont) ; sur un serveur de PC, seul le
  propriétaire change le nom, le mot de passe, le réseau local, le dépôt de l'équipement (l'hôte, aussi le port) et le délai
  d'inactivité (les modérateurs les voient grisés) : un joueur qui ne fait rien
  pendant ce temps (15 min par défaut, `idleMinutes` dans `serveur.json`, 0 = jamais) est déconnecté, avec un avertissement
  une minute avant ; l'hôte, jamais. Dans Droits, ils donnent aussi à un autre joueur le
  nombre de licences bonus qu'ils veulent, et peuvent les lui retirer (sans descendre sous zéro ; il garde ses planètes). Les
  droits et les licences bonus d'un joueur, seuls lui et les gestionnaires les voient. Ordinateur de bord > Accès à la
  planète liste vos invités et les joueurs connectés : un clic donne ou retire l'accès à votre planète, et la céder se fait sur
  la ligne ; les invités construisent, cassent et fabriquent comme le propriétaire. Un invité peut renoncer à une planète
  depuis sa fenêtre sur la carte ou depuis l'ordinateur de bord. Les administrateurs peuvent offrir des blocs à un joueur
  (Administration > Gestion des droits > Cadeau) : un avis s'affiche en haut à droite et le cadeau se récupère dans le
  Stockage de l'ordinateur de bord. Les modérateurs et administrateurs peuvent aussi Rejoindre un joueur sur sa planète
  (Joueurs connectés ou Gestion des droits) : ils arrivent à pied à côté de lui, face à lui (à côté du faisceau de son
  vaisseau s'il est à bord ou dans le hangar), et leur vaisseau s'y pose (un modérateur sans accès ne fait que regarder, un
  administrateur peut tout faire) et au décollage il repart directement dans son secteur. Dans le chat, un administrateur
  peut aussi taper `/join pseudo` pour rejoindre ce joueur (sans recharger la planète s'il y est déjà), et `/seed` pour avoir
  la seed, la taille et la version du générateur de la planète où il est, avec les options d'une partie de test qui la recrée
  (copiées dans le presse-papiers). En créatif, un administrateur peut
  Devenir invisible depuis la palette (I) : les autres ne le voient plus du tout (ni cône, ni nom, ni laser, ni jetpack) et
  la liste des joueurs le met dans l'espace ; lui voit toujours tout le monde, le chat de planète et ce qu'il construit.
  Quitter le créatif le rend de nouveau visible. Dans Administration > Chat, modérateurs et administrateurs relisent les
  messages publics gardés par le serveur (les administrateurs aussi les privés) et les administrateurs règlent le chat du
  serveur : avis de mort et délai entre deux, connexions, arrivées sur les planètes. Un nouveau joueur est accueilli dans le
  chat quand il finit ou passe le tutoriel, et le premier qui entre dans l'une des six anomalies les plus rares est annoncé en
  doré dans le chat de tous. Un joueur ne reçoit qu'une planète cédée par jour.
- Le serveur garde la partie de chaque joueur pendant qu'il joue : l'endroit, la vie, le vaisseau et le robot sur la carte,
  l'étape du tutoriel et la base de données ESCorp. Après une expulsion ou une coupure, on revient là où on était ; le jeu
  n'envoie plus sa partie.

## Compiler

Il faut (Windows) :
1. **Haxe 4.3.x** (https://haxe.org/download/) et **HashLink 1.16** pour Windows (https://github.com/HaxeFoundation/hashlink/releases).
   Ajoutez les dossiers au `PATH` ; `haxe` et `hl` doivent fonctionner dans un terminal.
2. Les bibliothèques Haxe :

       haxelib install format
       haxelib git heaps https://github.com/HeapsIO/heaps
       haxelib git hashlink https://github.com/HaxeFoundation/hashlink
       haxelib dev hlsdl <dossier-où-vous-avez-cloné-hashlink>/libs/sdl

   (`hlsdl` a besoin des sources de HashLink : clonez ce dépôt et faites pointer `haxelib dev` vers son dossier `libs/sdl`.)
   C'est ainsi qu'est configurée la machine de développement (Heaps de la branche principale, HashLink 1.16, sans droits
   d'administrateur). **Ce n'a pas été testé depuis zéro sur une autre machine** : si quelque chose échoue, ouvrez une *issue*.
3. Depuis la racine du dépôt :

       haxe port\game.hxml          jeu complet avec les menus   (-> port\out\galaxy55.hl)
       haxe port\render.hxml        test technique du rendu      (-> port\out\render.hl)
       haxe port\headless.hxml      générateur de planètes sans écran, HashLink
       haxe port\headless_flash.hxml  le même programme pour Flash (référence)
       haxe port\server.hxml        serveur multijoueur dédié (-> port\out\server.hl)
       haxe port\server_node.hxml   le même serveur pour Node.js et PostgreSQL, pour Eternaltwin (-> build\server.js ;
                                    il faut haxelib install hxnodejs ; voir port\eternaltwin\README.md)

`jugar.bat` cherche `hl` dans le `PATH` ; s'il est ailleurs, indiquez d'abord son chemin dans la variable `HL`.

### Version DirectX (optionnelle)

Pour les machines sans OpenGL 3.2 (par exemple des machines virtuelles avec un GPU partagé), il existe une version DirectX 11 :

       haxelib dev hldx <dossier-où-vous-avez-cloné-hashlink>/libs/directx
       haxe port\game_dx.hxml       (-> port\out\galaxy55_dx.hl, à lancer avec jugar_dx.bat)

Problème connu : si les sources de `hldx` sont plus récentes que votre `directx.hdll` (binaire de HashLink 1.16 + hashlink de git),
changer le mode d'affichage échoue avec « Primitive or library is missing ». Corrigez-le dans `libs/directx/dx/Window.hx`,
`set_displayMode` : entourez le corps de `try { ... } catch( e : Dynamic ) { winSetFullscreen(win, mode != Windowed); }`. Utiliser
un `hldx` qui correspond à votre version de HashLink évite le problème.
Le jeu cherche les graphismes d'origine dans `res\` (paquet portable) ou, à défaut, dans `src\G55\fla\client\gfx\` ; la variable `GALAXY55_RES` impose un autre dossier.

### Linux et macOS

La release contient un zip pour Linux (`galaxy55-offline-v1.1-linux.zip` : `sh jugar.sh` dans un terminal ; avec son dossier
`hashlink`, HashLink 1.16 et SDL3, rien à installer sur un Linux 64 bits avec glibc 2.35 ou plus récent) et un pour macOS
(`galaxy55-offline-v1.1-mac.zip` : `sh compilar.sh` compile une fois le jeu sur le Mac avec le HashLink de Homebrew et fabrique
« Galaxy 55.app »). L'app macOS toute prête (`Galaxy55-1.1-macOS.zip`, puce Apple, non signée par Apple : la première fois, il
faut l'autoriser dans Réglages Système > Confidentialité et sécurité) est fabriquée par le workflow `.github/workflows/mac.yml`
pour chaque tag `v*`. Les zips sortent de `port/tools/package.ps1` ; le HashLink de Linux (`port/tools/build-hl-linux.sh`) et le
code C de macOS (`port/tools/build-hlc-sources.sh`) se font sous Linux.

## Contenu du dossier

- `core/` ce que partagent le jeu et le serveur, sans Heaps : données de la planète et écoulement de l'eau (`WorldData`,
  `WorldProcess`), sauvegardes (`SaveData`, `SaveArchive`, `SaveNames`), langues et réglages (`Lang`, `Settings`), noms des blocs
  (`BlockNames`), modèles de blocs (`Models`), inventaire (`Inv`), données du vaisseau (`ShipData`), les comètes (`Comets`,
  `CometGenerator`), licences, marché et contrats (`Licenses`, `Market`, `Contracts`), la base de données ESCorp (`Kubindex`,
  `KubData`), le stockage (`StorageData`), l'équipement laissé à la mort (`DeathDrops`), les améliorations ESCorp
  (`EscorpUpgrades`), les tableaux (`Painting`), les évènements du calendrier (`CalendarEvents`), la version du jeu
  (`GameVersion`), les règles du portage (`PortRules`), les annonces d'anomalies rares (`RareFind`), les lettres accentuées
  (`Accents`) et l'écriture des fichiers sans les laisser à moitié (`AtomicFile`).
- `game/` le jeu : menus (`GalaxyApp`, `Ui`), planète, lumière et maillage (`World`), ciel et brouillard (`Sky`), neige (`Snow`),
  joueur, creuser et poser (`GameView`), barre, écran d'inventaire et palette (`InvBar`, `InvScreen`, `Palette`), effets et objets
  tombés (`Fx`, `Drops`), le vaisseau (`Ship`), la base de données ESCorp (`DatabasePanel` et les vues `Kub*`), conteneur et
  stockage (`Chest`, `ShipStorage`, `SlotGrid`), l'éditeur de Kubes (`KubeEditor`) et ses kubes dans le monde (`EditorKubes`), et
  le multijoueur côté jeu (`MultiServers`, `MultiSession`, `NetGame`, `RemotePlayers`, `ChatBox`, `ForeignMap`), les barres de
  défilement (`ScrollBar`), la molette (`WheelSteps`) et la galerie des kubes de l'éditeur (`KubeGallery`).
- `net/` réseau du multijoueur : messages (`Msg`, `NetReader`, `NetWriter`), chiffrement (`Nacl`, `Channel`, `Handshake`),
  identité (`Identity`), client (`NetClient`), horloge du serveur (`MonoClock`) et filtre de ce qu'envoie le serveur
  (`NetSanitize`).
- `server/` le serveur multijoueur (`GameServer`, `ServerWorlds`, `ServerItems`, `ServerEcon`, `ServerShip`, `ServerKubes`,
  `ServerDb`, `Upnp`), avec la partie que tient le serveur (`ServerMap`, `ServerLife`, `ServerKub`), l'inactivité
  (`ServerIdle`), l'endroit de Rejoindre (`StaffSpot`) et le mot de passe (`PasswordHash`) ; `ServerMain` est le serveur dédié.
- `node/` le même serveur en Node.js pour Eternaltwin (`NodeServer`) : PostgreSQL au lieu de SQLite et du dossier du serveur
  (`PgStore`), TCP (`NodeTransport`, `NodeListener`), HTTP et WebSocket pour le navigateur (`NodeHttp`, `NodeWsListener`,
  `WebStore`) et `NodeCompat`, qui donne à JavaScript les entiers de HashLink (champs qui commencent à 0,
  `Math.ceil`/`floor`/`round` sans -0) : les planètes sortent identiques. On déploie `build/` avec le `package.json` de la
  racine (voir `eternaltwin/README.md`). La galerie des kubes (`KubeGalleryHttp`, `KubeGalleryStore`, `KubeOriginality`) et
  les limites des pages web (`RateLimit`, `PgGate`) y sont aussi.
- `web/` la version navigateur (`web.hxml`, `WebMain`, `WebPage`) : fichiers en mémoire enregistrés dans IndexedDB et dans le
  compte Eternaltwin (`WebFs`, `WebIdbStore`, `WebAccountStore`), le WebSocket vers le serveur (`WsTransport`), les commandes tactiles (`TouchPad`) et le site
  (`index.html`, `site/`), avec un seul onglet par compte (`WebTabLock`), l'envoi à la fermeture (`SaveWorker`) et la vue 3D
  de la galerie (`KubeView`).
- `explore/` la carte stellaire (`Explorer`, avec le robot marchand et les flèches GPS).
- `shim/` couche de compatibilité `flash.*` pour que les générateurs d'origine compilent en HashLink.
- `headless/` programmes de vérification : le générateur (empreinte Adler-32, eau et blocs), le vaisseau, les sauvegardes
  (`SaveTest`, `SaveTool`), le réseau du multijoueur (`NetTest`), le chiffrement (`CryptoTest`) et les noms de la carte
  stellaire (`NameTest`), les rafales WebSocket (`WsFloodTest`) et les familles de blocs (`MineFamiliesTool`). Avec la
  version 0 du
  générateur, les mondes étaient identiques à ceux de Flash ; depuis la version 1 (v0.9), `gen_ref.txt` garde les planètes de
  référence de chaque version (aujourd'hui de la 1 à la 5 ; chaque planète retient la version de sa première visite).

## Différences avec l'original

- La neige du biome d'hiver est un ajout du port : l'original ne l'a pas.
- Le mode créatif et sa palette sont un ajout du port. Une partie créative peut passer en survie et revenir, et la palette a
  aussi les blocs sans prix qui donnent des charges (cristaux d'hexalite, plantes de citronox et d'etherium...). En créatif, la
  touche F dit aussi dans quelle anomalie vous êtes.
- Le menu de l'ordinateur de bord a son propre style, comme dans la version Flash (l'original était une page web).
  Commercer, Contrats ESCorp et Améliorations ESCorp sont dans son sous-menu « Contacter l'ESCorp », et Piloter le vaisseau
  et Modifier le vaisseau dans son sous-menu « Vaisseau » (ajouts du port). Pendant le tutoriel, seuls les boutons qu'il
  permet déjà sont affichés.
- Les améliorations ESCorp sont un ajout du port, payées en hexalite :
  agrandissement du stockage (+2 cases de blocs par niveau, 200 x niveau, jusqu'à 20 cases sur deux lignes), réservoirs du
  stockage (+24 charges de Citronox, +12 d'etherium et +2 roses dans le stockage par niveau, 300 chacun, sans plafond), licence
  d'exploration supplémentaire (une de plus par niveau, 500 x niveau, jusqu'à 10 en plus de la planète principale), sauvegarde
  d'équipement sur les comètes (250) et sur la planète principale (500 ; liée à la principale actuelle, perdue si elle change,
  elle protège aussi les autres joueurs qui y meurent), détecteur d'anomalies (600 : prévient la première fois que vous
  passez près d'une anomalie d'un type déjà identifié), tous trois activables et désactivables gratuitement, et bouées de
  sauvetage (30 l'unité, plusieurs à la fois : une mort ou un Maj+K qui laisserait l'équipement en consomme une et vous
  gardez tout). Les sauvegardes et les bouées n'apparaissent pas si la partie (ou le serveur
  multijoueur) ne laisse pas l'équipement au sol ; la licence, avec des licences illimitées. En multijoueur, le serveur rejoue
  chaque achat. Les cristaux verts n'avaient pas de nom dans l'original : celui d'hexalite est du portage.
- La fenêtre du conteneur ESCorp montre aussi votre inventaire, se manie par glisser-déposer comme l'écran d'inventaire (I en
  aventure, ajout du port lui aussi), se ferme aussi avec Échap, B ou Fermer et se manie au clavier et à la manette (tant qu'elle est ouverte, les flèches déplacent sa sélection et pas le joueur). Son contenu est gardé dans
  la partie (dans l'original, sur le serveur) et tombe au sol quand on le casse.
- La boutique du robot marchand (dans l'original, c'était un panneau web), son vaisseau sur la carte stellaire et la flèche
  GPS orange qui le désigne sont des ajouts du port. Dans le vaisseau-mère, son étal est au milieu du hangar et on parle au
  robot (clic dessus) pour commercer ou discuter. Ses prix sont propres au portage : ce qui est fabriqué ne se revend pas plus
  cher que ses ingrédients et certaines choses sont seulement achetées. Il n'achète ni ne vend la roche antique, les fossiles, la
  bombe antique, le coeur noir ni la lumière noire.
- Les contrats ESCorp (ordinateur de bord > Contacter l'ESCorp > Contrats ESCorp) sont un ajout du port (dans l'original, ils venaient du serveur ; seule
  reste la liste des blocs triviaux des contrats de base). Ils se modifient dans `contracts.json`. Avec une partie des blocs,
  on donne ce qu'on a et le contrat reste en cours : il n'expire plus, prend une ligne du tableau et ne part qu'une fois
  terminé ou abandonné (avec confirmation ; les blocs donnés sont perdus). Les crédits de départ sont de 200 et arrivent à la
  fin du tutoriel (avant : 500 dès le début).
- La lave fait exploser la bombe antique (changement du port) : l'original la cassait et la lâchait, comme l'eau le fait toujours.
- Les licences d'exploration ESCorp sont un ajout du port (dans l'original, le serveur les gérait) : en aventure on scanne
  4 planètes (1 principale et 3 d'exploration, jusqu'à 10 avec l'amélioration ESCorp) et le vaisseau ne se pilote qu'au-dessus
  de la principale. Une licence se libère aussi depuis l'ordinateur de bord (Licences d'exploration > Libérer une licence).
- Les cascades et l'eau posée par le joueur baissent à chaque pas, avec une surface inclinée : ajout du port. La mer remplit
  les trous jusqu'à son niveau et, quand l'eau qui entre atteint le volume d'une couche de la mer, le niveau baisse d'un bloc
  sur toute la planète, comme l'original.
- Les plantes et autres modèles se visent par ce qu'on voit (les pixels de leurs feuilles), pas par toute la case (l'original les traitait comme un bloc entier).
- La bombe antique fait aussi exploser les bombes prises dans son explosion, une par image : l'original avait le code, mais
  une vérification l'empêchait de se déclencher. L'explosion laisse la roche mère (couche 0) en place (l'original l'enlevait
  aussi), la bombe n'explose pas dans le hangar et elle projette 8 éclats par bloc au lieu de 75 pour que le jeu ne se
  fige pas.
- Le fondu d'écran de la bombe antique ne clignote plus (changement du port, pour les personnes épileptiques) : dans une
  chaîne ou avec plusieurs bombes à la suite, il se prolonge au lieu de repartir et ne remonte qu'une fois par seconde au
  plus (l'original flashait en rouge et blanc à chaque bombe).
- Les textures lointaines utilisent des mipmaps comme l'original, mais les plantes ne s'effacent pas avec la distance et chaque
  bloc lointain garde sa couleur (dans l'original, les plantes fines disparaissaient de loin et, plus loin encore, les textures
  voisines se mélangeaient).
- Le rayon de lumière d'atterrissage suit tout changement dans la colonne sous le vaisseau et part du dessus des blocs bas comme
  les plaques (l'original ne le bougeait qu'en cassant un bloc à cet endroit) ; on ne retourne au vaisseau que debout sur sa
  base, pas de plus haut.
- Piloter le vaisseau au-dessus de la planète est un ajout de ce portage (l'original le laissait toujours au même endroit de
  chaque planète) : depuis l'ordinateur de bord, seulement sur les planètes jouables (pas dans le vaisseau-mère, le hangar, les comètes ni
  pendant le tutoriel ; en aventure, seulement au-dessus de la planète principale). Il reste toujours à la même hauteur, sans coût, avec une caméra derrière et au-dessus et un brouillard
  plus léger pendant ce temps ; le rayon de lumière montre où il restera (il s'efface à pleine vitesse et revient en allant
  doucement, à l'arrêt et à l'atterrissage). Il accélère et freine en douceur, se tourne vers où il
  va et s'incline dans les virages ; quand on le laisse, il reprend son orientation habituelle avant d'atterrir (ses blocs,
  coffres et synthétiseurs ne tournent pas). L'endroit est enregistré par planète ; sans le
  piloter, le vaisseau atterrit au même endroit que d'habitude.
- Options ajoutées : ombre du bloc que vous allez poser, nom du bloc visé, cacher le cadre de sélection, désactiver les vagues de l'eau et
  molette en boucle (dans l'original, elle s'arrêtait aux deux bouts de la barre). L'aide des touches à l'écran est désactivée
  par défaut (Options > Interface > Aide à l'écran).
- Le turbo mineur fait creuser trois fois plus vite jusqu'à 15 blocs autour de lui (5 dans l'original) et se récupère quand
  on le casse (dans l'original, il était perdu).
- La capture d'écran de F2 est enregistrée directement dans le dossier `screenshots` et un message indique où (l'original ouvrait la boîte de dialogue de Flash pour l'enregistrer).
- Dans le hangar, on ne peut poser ni liquides (eau, cascades, sable mouvant, lave...) ni la bombe antique : un message dit
  qu'ils ne sont pas autorisés à bord. L'original n'empêchait de poser que ce qui se propage (source de cascade et lave), sans message.
- Dans le hangar, on creuse quatre fois plus vite et sans charges, comme dans les zones de synthétiseur du vaisseau : changement
  du port, pour modifier le vaisseau confortablement. Dans l'original, on y creusait comme sur une planète, avec les charges.
- Tomber dans le sable mouvant (changement du port) : en le touchant, on prend le choc de la chute jusqu'à lui, comme sur le
  sol, et le sable arrête la chute ; en le quittant par le bas, la chute se compte depuis la sortie. Dans l'original, il ne
  faisait que ralentir le temps : la vitesse continuait d'augmenter dedans et les dégâts arrivaient à la fin, ceux de toute la
  chute. Comme dans l'original, le sable fait perdre de la vie quand les yeux sont dedans et, de l'intérieur, on ne vise rien
  en regardant vers le bas.
- La base de données ESCorp (ordinateur de bord) est un ajout de ce portage : le Kubindex avec tous les kubes, les types de
  planète et de comète, les anomalies et les recettes, qui se remplissent en jouant. La marque des nouveautés est une icône de
  Mush (`recent.png`, Motion Twin, CC BY-NC-SA 4.0). La source et la cascade de lave sont des anomalies à part de celles d'eau.
- Les comètes sont un ajout de ce portage : des mondes de 96x96 qui passent un moment dans les systèmes (un tirage fixe par
  système et par tranche de 2 heures, pas le serveur). Elles n'utilisent pas de licence et le temps d'amarrage dépend de la
  vitesse du vaisseau.
- Dans la zone du synthétiseur et dans le hangar, ce qu'on casse tombe toujours (changement du portage : dans l'original, ce qui
  ne tombe qu'avec de la chance était souvent perdu quand on le reprenait là). Un bloc tombé enterré sous des blocs posés
  ressort par le côté ; dans l'original, il montait à travers eux et, dans le vaisseau, finissait sur le toit. La calendula en
  boîte se récupère toujours et la calendula sauvage se lâche 1 fois sur 10 (dans l'original, 9 sur 10 et 1 sur 20).
- Les 77 kubes de Kube (Motion Twin, 2010) sont un ajout de ce portage : des blocs pleins avec les textures de Kube (CC BY-NC-SA
  4.0, dans `NOTICE`), dans la palette créative et la base de données ESCorp (le robot marchand ne les vend ni ne les achète),
  avec un `.kube` par bloc dans `port/kubes`. L'anomalie invisible (des Coffres de Kube entourés de kubes invisibles), les
  gemmes que donne le Coffre de Kube au synthétiseur et les vitres blindées de couleur sont aussi des ajouts.
- Les recettes du synthétiseur donnent plus que dans l'original (le bois, 4 planches ; beaucoup de recettes, 2 au lieu de 1)
  et il y a de nouvelles recettes : colonne en rosh, carrelages en rouge'rosh, de roche douce et du frimas, et le Conteneur
  ESCorp avec 8 fers. Le tronc de lunimeuse se fait avec des lunimeuses mortes (dans l'original, avec de la roche lunaire).
- Une partie avec des blocs que cette version ne connaît pas (enregistrée par une plus récente) demande confirmation avant
  de se charger ; si on accepte, elle est copiée dans `saves/backups` et ces blocs sont supprimés.
- Le stockage du vaisseau (ordinateur de bord > Stockage) est un ajout du port : 4 cases de blocs, comme un conteneur, et les
  charges sans cases (Citronox jusqu'à 24, etherium 12, roses 2), l'hexalite sans limite (et 10 charges roses au plus dans
  l'inventaire), davantage avec les améliorations ESCorp. Celui de l'original était sur le serveur et il est perdu.
- À la mort ou avec Maj+K, ce que vous portez (blocs et charges, pas les crédits) reste dans un petit conteneur ESCorp là où
  vous étiez, qui n'expire pas et est gardé dans la partie (dans l'original, le serveur le laissait, en butin qui expirait, et le
  mode local ne retirait rien). C'est une option de la partie, activée sauf changement ; rien en créatif, dans le tutoriel,
  dans le hangar, dans le vaisseau-mère ni à bord du vaisseau (mourir à bord ne coûte rien, au-dessus de n'importe quelle
  planète ou comète). Les sauvegardes d'équipement ESCorp (sur une comète, sur la planète principale) et les bouées de
  sauvetage l'évitent, dans cet ordre.
- En marchant, on monte sur les dalles (demi-blocs) sans sauter : changement du port, dans l'original elles arrêtaient comme
  un mur.
- Les 16 tableaux de CroqueMotel (Motion Twin, CC BY-NC-SA 4.0, dans `NOTICE`) sont un ajout du port : des plaques accrochées
  à un mur, seulement dans la palette créative. Dans une partie créative, on pose aussi les kubes de l'éditeur (les `.kube` du
  dossier `kubes`).
- Le générateur de planètes (version 1, changement du port) suit les étapes de l'original, mais chaque étape, structure et
  cristal d'hexalite a son propre hasard et les structures sont placées par régions dans un ordre fixe : les planètes ne sont
  plus identiques à celles de la version Flash, et ajouter une structure ne change la planète que dans sa boîte. Les parties
  gardent les blocs par leur nom, donc les nouveaux blocs d'une autre version ne les cassent pas. Dans la version 2, la lave et
  les cascades générées cassent les herbes et les plantes qu'elles rencontrent, dans la 3 les cascades coulent depuis leur
  source, dans la 4 la Terre fertile du Bosquet ne remplace que le sol (dans l'original, elle restait en l'air là où les trous
  l'avaient vidé) et l'aiguille de roche droite disparaît, et dans la 5 un cratère qui atteint l'eau d'un lac la ferme par une
  paroi de terre, sans arbre en l'air ; chaque planète garde la version de sa première visite.
- Le multijoueur est un ajout du portage : parties hébergées depuis le jeu ou sur un serveur dédié, une galaxie par joueur,
  planètes ouvertes à des invités, chat, gestionnaires et droits, et un serveur qui décide de tout ce qui crée ou détruit des
  objets. Voir « Multijoueur » plus haut. Les icônes de cadenas et d'appareil photo de la carte sont de Kube (Motion Twin,
  CC BY-NC-SA 4.0, dans `NOTICE`).
- Les évènements du calendrier sont un ajout du portage. Le premier, du 1er au 31 décembre : le sapin de Noël, une anomalie sur
  environ 1 planète sur 5 découverte ces jours-là, avec les feuilles de Noël (nouveau bloc) et de la neige dessus tant que
  l'évènement dure. Chaque planète garde les évènements de sa première visite.
- Les plantes en boîte sont un ajout du portage : la dryade urticante en boîte, qui blesse, et 7 plantes sous verre, qui ne
  soignent ni ne blessent. Les deux plantes en boîte soignent ou blessent aussi quand on touche un de leurs côtés (dans
  l'original, la calendula en boîte seulement debout dessus).
- La braise solidifiée est un ajout du portage : comme l'azote solidifié, mais au lieu de geler l'eau de sa sphère, elle
  l'enlève et l'empêche d'entrer tant qu'elle reste.
- La charge d'etherium casse la roche antique, les fossiles et la bombe antique, et la rose seulement le coeur noir (changement du
  portage : dans l'original, la charge rose les cassait tous). Miner sans la charge qu'il faut affiche une notification
  (l'original ne disait rien).
- Miner le bloc dessous ne laisse plus flotter la base d'un cristal d'hexalite ni la plante cachée dans la terre glaciale
  (changement du portage : bug de l'original).
- Les escaliers sont un ajout de ce portage : sept escaliers (planches, murs de roche et blindage), posés face au joueur et
  montés en marchant, comme les plaques. Aucun ne compte comme coque au hangar, et les cascades et la lave ne les cassent
  pas.
- Les noms des secteurs, des systèmes et des planètes viennent de la graine du secteur (changement de ce portage : l'original
  avait les mêmes 12 noms de système dans tous les univers). Ils ne sont pas sauvegardés : un univers d'avant la v1.1 prend
  les nouveaux noms.
- Les dalles d'assemblage du vaisseau doivent toutes se toucher, former un carré de 2x2, avoir chacune 2 blocs vides
  au-dessus et s'atteindre à pied (règle de ce portage : avant la v1.1, une dalle accessible suffisait). Les vaisseaux
  sauvegardés avant volent comme avant jusqu'à leur prochaine sauvegarde au hangar.
- La version navigateur et son serveur Eternaltwin sont un ajout de ce portage (l'original se jouait en Flash sur
  galaxy55.com, avec son serveur). Dans le monde Eternaltwin, le serveur garde la partie (la pause n'a pas Sauvegarder), il
  n'y a que les blocs officiels, l'équipement tombe toujours au sol à la mort et on commerce avec le robot marchand. Le site a
  la barre Eternaltwin et la galerie des kubes (`/kubes`), où l'Éditeur de Kubes du navigateur propose des kubes originaux que
  l'équipe regarde : ajouts de ce portage.
- Chaque mort a sa cause et sa phrase, le chat affiche l'heure, les noms en couleur et des bulles au-dessus des joueurs
  proches, il s'ouvre aussi dans l'espace, et les joueurs d'une planète voient qui arrive et qui part : ajouts de ce portage.
  Comme l'accueil des nouveaux joueurs et l'annonce du premier qui entre dans une anomalie très rare.
- Un bloc miné avec une case vide choisie n'est pas reposé tant que le bouton reste appuyé (changement de ce portage : dans
  l'original, il était reposé devant le joueur à l'image suivante).
- Les kubes de l'éditeur peuvent avoir un nom dans chaque langue et une recette du synthétiseur (page Bloc), et l'éditeur a
  la forme Escalier : ajouts de ce portage.
- La Cité morte disparaît : elle n'a jamais été finie (probabilité 0 dans l'original, accessible seulement depuis Nouvelle
  partie, en créatif). Une partie dont le jeu ne connaît pas le biome s'ouvre en Automne.
- En créatif, la roche mère posée par un joueur peut être cassée (en solo par le joueur, en multijoueur par un administrateur
  ou un modérateur) ; celle du terrain, jamais (changement de ce portage).
- Ce qui manque est dans `TODO.fr.md`, les bugs dans `BUGS.fr.md` et les idées pour plus tard dans `IDEAS.fr.md` (racine du dépôt).
