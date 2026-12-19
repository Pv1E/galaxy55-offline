# Nouveautés (version native)

[Español : `CHANGELOG.md`](CHANGELOG.md) · [English: `CHANGELOG.en.md`](CHANGELOG.en.md)

## Non publié
- **En multijoueur, le serveur tient la partie** (PR 299, 350-354 et 356-358) : l'endroit où vous êtes, la vie, le vaisseau
  et le robot marchand sur la carte des étoiles, l'étape du tutoriel et la base de données ESCorp (avec ce que le
  synthétiseur a fabriqué et ses tirages) sont gardés par le serveur pendant que vous jouez. Après une expulsion, une coupure
  ou la fermeture de l'onglet, on revient là où on était, avec tout à jour (avant, à la dernière partie envoyée par le jeu,
  vieille de 2 minutes au plus). Le jeu n'envoie plus sa partie : F5 dit toujours qu'elle est sauvegardée et la sauvegarde
  automatique toutes les 2 minutes n'affiche plus aucun message (PR 255). Sur la planète d'un autre joueur, l'endroit est
  gardé et une reconnexion vous y ramène (avant, le chargement suivant pouvait rester bloqué).
- **Galerie des kubes** (ajout du port, PR 279, 281, 283, 294, 313 et 314) : dans la version navigateur, avec le compte
  Eternaltwin, le bouton « Proposer à la galerie » de l'Éditeur de Kubes l'envoie à la galerie du site, avec une description
  facultative (200 caractères) et après avoir accepté sa charte ; la première fois, il donne des conseils pour un bon kube.
  L'équipe le regarde avant de le publier : le kube de face, de dos et de dessous, et ses faces. Seuls les kubes originaux
  sont acceptés : ni la copie d'un bloc du jeu ni le nom d'un bloc ou d'un kube du serveur ; 10 kubes envoyés par jour au
  plus. Mes kubes dit où en est chacun, et enregistrer un kube déjà proposé rappelle de le proposer à nouveau. La page Kubes
  (`/kubes`) montre les kubes acceptés (derniers, au hasard, populaires, recherche par nom ou par auteur), chacun avec sa
  fiche, une vue 3D qui tourne, un « j'aime » par compte et s'il est Implémenté, en Ajout prévu ou en Ajout non prévu dans le
  jeu.
- **Commandes tactiles** (ajout du port, PR 242) : sur un téléphone ou une tablette, le jeu du navigateur affiche ses propres
  commandes : un stick à gauche, glisser pour regarder, toucher une case de la barre pour la choisir, des boutons d'action,
  de saut, pour jeter, l'inventaire, le chat et la pause, et un pour quitter le vaisseau en le pilotant. Les menus prennent
  les touchers comme des clics, avec un bouton Retour, et un champ de texte ouvre le clavier du téléphone. Si le navigateur
  n'a pas de plein écran (iPhone), le jeu prend toute la page ; à la verticale, une ligne demande de tourner l'appareil.
- **Chat dans l'espace** (ajout du port, PR 257) : T ou Entrée ouvrent aussi le chat multijoueur sur la carte des étoiles,
  dans un système et dans le secteur (en pilotant, Entrée quitte toujours le vaisseau ; Entrée l'ouvre aussi sur une
  planète). Pendant la saisie, la carte ne prend pas les clics. Là, le canal de la planète s'appelle Espace et parle à ceux
  qui sont dans l'espace.
- **Anomalies** (ajout du port, PR 241 et 249) : en multijoueur, le premier joueur qui entre dans l'une des six anomalies les
  plus rares (Capsule écrasée, Champignon géant, Grand cratère, Piliers étranges, Pyramide et Robot abandonné) est annoncé en
  doré dans le chat de tous, une seule fois par anomalie. Nouvelle amélioration de l'ESCorp, « Détecteur d'anomalies » (600
  hexalite, s'éteint et se rallume gratuitement) : la première fois que vous passez près d'une anomalie d'un type déjà
  identifié, un message en haut à droite dit « ESCorp · Anomalie à proximité » avec son nom.
- **Barre Eternaltwin** (ajout du port, PR 285 et 288) : en haut de chaque page du site, le portail Eternaltwin et ses 13
  autres jeux à gauche ; à droite les langues et Connexion, ou votre nom, qui ouvre votre compte (Mon compte, Jouer, Kubes,
  Nouveautés avec une pastille tant qu'elles ne sont pas lues, Modération pour l'équipe et Déconnexion). Un lien vers le site
  partagé sur Discord ou un réseau social affiche une carte avec son image.
- Ordinateur de bord (ajout du port, PR 233 et 262) : Piloter le vaisseau et Modifier le vaisseau sont dans le sous-menu
  « Vaisseau ». Pendant le tutoriel, seuls les boutons qu'il permet déjà sont affichés (avant, ils étaient grisés) : d'abord
  Décoller, Vaisseau, Fermer et Passer le tutoriel ; la base de données ESCorp et Contacter l'ESCorp arrivent à leur étape,
  le Stockage et les licences à la fin. Dans le vaisseau-mère, l'ordinateur du vaisseau garé dit « Décoller » (avant,
  « Retourner au vaisseau »).
- Les bouées de sauvetage coûtent 30 hexalite (avant 50) et s'achètent par plusieurs, jusqu'à 20 (PR 237). La « Sauvegarde
  d'équipement : planète principale » protège aussi les autres joueurs : celui qui meurt sur cette planète, ou rentre avec
  Maj+K, garde son équipement tant que le propriétaire l'a allumée (PR 345).
- Le temps de minage ne dépend plus des FPS (PR 264 : avant, il fallait 7 % de plus à 60 FPS, 11 % à 144, 33 % à 24 et
  jusqu'à 1,5 fois plus autour de 32), et certaines durées baissent de 31 ms au plus.
- Nouvelles planètes (générateur version 4 et 5 ; les planètes déjà visitées ne changent pas) : la Terre fertile du Bosquet
  ne reste plus en l'air là où les trous ou un cratère ont vidé le sol (bug de l'original), l'aiguille de roche droite
  d'environ 100 blocs de haut n'apparaît plus (PR 266), et un cratère qui atteint l'eau d'un lac ne laisse plus un damier
  d'eau et de terre sur son bord ni la cime d'un arbre en l'air (PR 275).
- Multijoueur : un nouveau joueur est accueilli dans le chat de tous quand il finit ou passe le tutoriel (PR 232) ; celui qui
  ne fait rien pendant 15 minutes (réglable dans Options multijoueur, aussi sur Jamais ; l'hôte n'est jamais déconnecté)
  quitte le serveur, avec un avertissement une minute avant et un bouton Se reconnecter (PR 269) ; un joueur ne reçoit qu'une
  planète cédée par jour (PR 295) ; un conteneur ouvert passe à un autre joueur qui le demande si celui qui l'a s'est
  éloigné, a quitté la planète ou n'y a pas touché depuis 2 minutes (PR 308) ; sur un serveur hébergé sur un PC, seul le
  propriétaire change le mot de passe, le nom, la visibilité sur le réseau local, l'équipement au sol et le délai
  d'inactivité, et les modérateurs les voient grisés (PR 342). Pause > Menu principal demande avant de vous déconnecter
  (l'hôte apprend que le serveur s'arrête pour tous, PR 235).
- Chat (PR 239) : lisible sur n'importe quel fond (une bande sombre derrière chaque ligne, messages du jeu dans un gris plus
  clair) ; vous voyez votre propre arrivée ; les noms prennent la couleur de leur rôle aussi dans les arrivées, les départs
  et les lignes de planète, qui commencent par l'étiquette [Planète].
- Modérateurs et administrateurs (PR 258 et 268) : « Rejoindre » (Joueurs connectés) les pose à pied à côté du joueur, face à
  lui (à côté du faisceau de son vaisseau s'il est à bord ou dans le hangar). Dans le chat, un administrateur tape
  `/join pseudo` pour rejoindre un joueur et `/seed` pour voir la graine, le type, la taille, la version du générateur et les
  événements de la planète, avec les options d'une partie de test qui la génère à l'identique (copiées dans le
  presse-papiers).
- Interface (PR 278) : barres de défilement sur toutes les listes (elles se glissent, un clic dans la gouttière saute d'une
  page, la molette avance d'une ligne), aussi là où il en manquait : Éditeur de Kubes, historique du chat (Page préc.), liste
  des joueurs (Tab), statistiques de l'administration, améliorations ESCorp, Nouveautés et longues confirmations. Au doigt,
  les listes glissent avec de l'inertie, et la molette ne change plus la case de la barre derrière un panneau ouvert.
- Échap ferme ce qui est ouvert sans quitter le plein écran dans le navigateur ; quand rien n'est ouvert, Échap en sort sans
  ouvrir la pause. F11 (et Alt+Entrée sur PC) met ou enlève le plein écran (PR 273 et 277).
- Texte (PR 230, 246 et 247) : les textes français vouvoient le joueur ; le premier écran s'affiche dans la langue du joueur
  (celle de la page dans le navigateur, celle du système sur PC), pas en espagnol ; le navigateur accepte les lettres
  accentuées de toutes les langues (touches mortes, coller), et celles que la police n'a pas sont dessinées avec leur lettre
  de base au lieu de « ? ».
- Image : les faces des blocs pleins montrent leur texture comme l'original (elles se lisaient à l'envers : le EXIT du
  téléporteur, l'ordinateur du vaisseau ; les flèches du sol du hangar montrent le nez du vaisseau), sans changer les kubes
  déjà faits dans l'éditeur (PR 250 et 253) ; la neige est dessinée dans la scène 3D : elle ne se voit plus à travers un
  tronc, des feuilles ou un toit et garde son motif en passant le bord de la planète (PR 243 et 244) ; deux blocs de feuilles
  collés ne scintillent plus (PR 267) ; le Citronox en main ne se voit plus de l'intérieur (PR 245) ; les cages de l'éditeur
  ne scintillent plus contre les blocs voisins (PR 259) ; la barre d'inventaire repasse au-dessus du casque, les menus aussi,
  et les fondus de coup, de mort, de bombe et de téléportation passent sous le casque, comme dans l'original (PR 231) ;
  Tableau du clair de lune retouché et point d'interrogation du Kube mystère à l'endroit (PR 286) ; les feuilles d'une forêt
  dense coûtent moins à dessiner (PR 276).
- Corrections : les sons partent dans l'image qui les demande (avant, une image plus tard) et, dans le navigateur, le premier
  n'arrive plus en retard (PR 234) ; un bloc miné avec une case vide choisie n'est plus reposé tant que le bouton reste
  appuyé (changement du port : dans l'original, il était reposé aussi, PR 240) ; la molette marche avec un trackpad de Mac ou
  une molette fluide, et Maj + molette change aussi de case (PR 248) ; dans le navigateur, un clic milieu n'avale plus la
  touche suivante, et en multijoueur le hangar et le vaisseau-mère gardent votre mode créatif (clic milieu, palette ; PR
  251) ; les conteneurs du vaisseau n'ont qu'un contenu, celui de bord : dans le hangar ils ne s'ouvrent pas et ne se
  retirent pas pleins, et ce que l'ancien hangar avait laissé sans conteneur revient en cadeau de l'ESCorp (PR 252) ; en
  sortant du hangar en ligne, un vaisseau refusé par le serveur ne reste plus construit (PR 256) ; le laser d'un autre joueur
  ne traverse plus toute la planète près du bord, et les débris de ce qu'il casse apparaissent à côté de lui (PR 260) ; ce
  qui est vendu à la boutique du vaisseau-mère ne revient plus dans l'inventaire en multijoueur (PR 263) ; en ligne, les
  conteneurs s'ouvrent dès qu'on relâche le bouton (PR 270) ; ramasser un tas d'objets au sol n'expulse plus pour « Trop de
  messages » et ne laisse plus de cristaux impossibles à ramasser (PR 349) ; une partie sauvegardée dans le vaisseau y
  revient même si le vaisseau a bougé (PR 310) ; la mer qui baisse ne remonte plus d'une couche au rechargement de la planète
  (PR 311) ; les systèmes des autres joueurs gardent leur place sur la carte (PR 312) ; toute planète cédée peut être
  abandonnée (PR 319) ; l'hôte n'est plus refusé par le mot de passe de son propre serveur (PR 317) et héberger sur un port
  occupé le dit au lieu d'ouvrir un monde vide (PR 300) ; l'ordre de l'inventaire dans le vaisseau-mère ne revient plus en
  arrière (PR 321) ; ce qui reste au sol à bord (sortie du synthétiseur, objets jetés) va dans l'inventaire en partant (PR
  322) ; plusieurs déplacements rapides dans un conteneur ne reviennent plus en arrière (PR 323) ; `settings.json`,
  `multijoueur.json` et les `.kube` ne restent plus vides si le jeu est coupé pendant qu'il les écrit (PR 320) ; une partie
  ou un `settings.json` abîmés, une réponse du réseau local ou un serveur cassé ne ferment ni ne figent plus le jeu (PR
  332-337, 343, 344, 346 et 347).
- Navigateur (PR 236, 272, 297, 298 et 326-331) : après le pilotage, la souris revient d'un clic, et Espace ou Entrée
  quittent le vaisseau ; sur les écrans larges, le jeu prend la largeur de la fenêtre (avant 984 px) ; le jeu s'ouvre dans un
  seul onglet à la fois par compte (un autre onglet propose « Jouer ici ») et un onglet oublié n'écrase plus une partie
  sauvegardée ailleurs ; la partie est envoyée à la fermeture de l'onglet ; un monde supprimé ailleurs ne revient plus ; si
  le compte refuse une sauvegarde ou si le serveur ne répond pas, le jeu le dit ; une connexion morte est remarquée au bout
  de 45 s ; un kube énorme ne fige plus l'éditeur.
- Serveur et sécurité (PR 289-293, 302-306, 315, 316, 318, 340 et 341) : limites sur les connexions, les messages, les
  requêtes web et ce qui est décompressé ; connexion Eternaltwin plus stricte ; les sessions d'un compte banni ou déconnecté
  ferment leur partie ; le mot de passe d'un serveur hébergé est gardé avec PBKDF2 (les anciens sont convertis à la prochaine
  connexion réussie) ; sous Windows, le hasard sûr ne dépend plus de PowerShell ; UPnP ne parle qu'au routeur du réseau local
  et sa redirection dure une heure et se renouvelle ; les journaux de l'hôte ne remplissent plus le disque ; un saut de
  l'heure du système ne déconnecte plus tout le monde ; une erreur n'arrête plus le serveur ni les autres planètes.
- Banc d'essai : temps par image (`perf`), familles de blocs pour la dureté et les charges (sans changement de durée, PR 265)
  et un script ou un test réseau par correctif (voir `port/RESUMEN.md`).
## v1.1
- **Galaxy55 dans le navigateur, sur le serveur multijoueur d'Eternaltwin** (ajout du port, PR 177, 189-197, 199 et
  201-203) : on joue sur https://galaxy55.eternaltwin.org avec son compte Eternaltwin, sans rien installer. Le menu ouvre
  d'abord le monde Eternaltwin, un monde multijoueur d'aventure pour tous que le serveur garde (la pause n'a pas
  « Sauvegarder ») ; il y a aussi jusqu'à 3 mondes en solo, gardés dans le compte. Dans le monde Eternaltwin, il n'y a que
  les blocs officiels, l'équipement tombe au sol à la mort et on commerce avec le robot marchand (« Contacter l'ESCorp »
  depuis le vaisseau garde les contrats et les améliorations, sans « Commercer »). L'Éditeur de Kubes télécharge et importe
  des fichiers `.kube`. Les joueurs restent connectés avec l'onglet caché, et le jeu le dit quand le serveur redémarre. Le
  site présente le jeu, avec un lien vers le Discord, et le menu a un encart Nouveautés. La version PC ne change pas, avec
  son multijoueur et son serveur dédié.
- **Escaliers** (ajout du port, PR 184 et 211) : sept escaliers à l'aspect de leur mur : Escalier en bois, en rosh, en
  rouge'rosh, blindé, du frimas, de roche douce et en briquettes. Recette : 2 blocs du matériau en ligne et 1 au-dessus de
  l'un d'eux donnent 2 escaliers. Ils se posent face au joueur (en visant le côté d'un bloc, la partie haute s'appuie contre
  lui ; au sol ou au plafond, vers où l'on regarde), se montent en marchant, sans sauter, et se descendent sans chute. Les
  cascades et la lave ne les cassent pas ; au hangar, aucun ne compte comme coque (un Escalier blindé dans un mur laisse un
  trou). Le robot les achète mais ne les vend pas. L'Éditeur de Kubes a la forme Escalier.
- **Chat refait** (ajout du port, PR 204, 213, 214 et 222) : messages jusqu'à 255 caractères (avant 200), l'heure sur chaque
  ligne et les noms en couleur (le sien en vert), aussi dans la liste des joueurs (Tab) ; plus d'historique pendant la saisie
  (molette, Page précédente et Page suivante), Haut et Bas pour retrouver ce qui a été envoyé, `/r` pour répondre au dernier
  message privé, `/clear` pour vider le chat et `/help` pour voir tout cela. Ce que disent les joueurs proches s'affiche
  quelques secondes dans une bulle au-dessus de leur nom. Le chat dure toute la session et ce qui a été dit avant revient à
  la connexion et à l'atterrissage. Les arrivées et départs de joueurs sur la planète s'affichent en gris, et Options > Chat
  de discussion masque ses propres morts, celles des autres, les connexions et déconnexions, et les arrivées et départs.
- **Morts par cause** (ajout du port, PR 205) : chute, lave, eau acide, noyade, sable mouvant, braises, dryades urticantes,
  bombe antique ou autre, avec 8 phrases par cause. En solo, la phrase s'affiche en bas de l'écran ; en multijoueur, elle va
  dans le chat de tous, en rouge, au plus une fois toutes les 5 minutes par joueur.
- **Noms d'étoiles** (changement du portage, PR 185 : dans l'original ils étaient les mêmes dans tous les univers) : secteurs,
  systèmes et planètes prennent leur nom de la graine du secteur : une constellation latine pour le secteur (Secteur Lyra), une
  étoile ou une désignation de Bayer pour le système (Capella, Epsilon Lyrae) et, pour la planète, son étoile et son orbite
  (Epsilon Lyrae III) ou un nom mythologique (Thalassa, Hyperion Borealis). La même graine donne toujours les mêmes noms ; les
  univers qui existent déjà prennent les nouveaux noms. Sur la carte du secteur, les noms des systèmes ne se chevauchent plus
  (PR 188).
- **Multijoueur** (ajout du port, PR 198, 206, 207 et 215) : l'accès aux planètes est plus simple : ordinateur de bord >
  « Accès à la planète » liste les invités et les joueurs connectés, un clic donne ou retire l'accès et céder la planète se
  fait sur la ligne ; les invités construisent, cassent et fabriquent comme le propriétaire (plus de rôle de visiteur ; les
  anciennes parties ne donnent à personne plus qu'avant). Un invité peut renoncer à une planète depuis sa fenêtre sur la
  carte ou depuis l'ordinateur de bord. La liste des joueurs dit où est chacun (Espace, Hangar, Robot marchand ou le type de
  planète). Les autres joueurs se fondent dans le brouillard comme le terrain et leur nom se voit à toute distance (avant,
  « ? »). Les administrateurs peuvent offrir des blocs à un joueur connecté : un avis s'affiche en haut à droite et le cadeau
  se récupère dans ordinateur de bord > Stockage. Les rôles s'appellent maintenant Administrateur et Modérateur, et l'équipe
  du serveur a des outils d'administration et de modération (PR 193, 194, 200, 208 et 209).
- **Éditeur de Kubes : page Bloc** (ajout du port, PR 179, 210 et 212) : à côté de Modèle, le nom du kube en français, en
  anglais et en espagnol, « Fabricable » et sa recette du synthétiseur (jusqu'à 4 couches, chacune avec un bloc du jeu ou un
  autre kube de l'éditeur, et combien elle en donne), avec un avertissement si la recette ne peut pas marcher. Le jeu utilise
  ce nom selon la langue et la recette dans le synthétiseur et dans la base de données ESCorp, aussi en multijoueur. À la
  première ouverture de l'éditeur, une fenêtre invite à créer beaucoup de kubes et à les envoyer sur le Discord de Galaxy55.
  Les plantes en boîte ne sont plus dans la liste des kubes du jeu (comme modèle, elles ne donnaient que la boîte).
- Le vaisseau a besoin de ses dalles d'assemblage groupées (changement du portage, PR 186 : avant, une seule suffisait) : elles se
  touchent toutes par un côté, forment un carré de 2x2 comme le vaisseau de départ, et chacune a 2 blocs vides au-dessus et
  s'atteint à pied. Les zones de fabrication sont les dalles qui se touchent (une dalle de plus à côté du carré ne le coupe plus
  en bandes). Les vaisseaux d'avant volent comme avant ; la règle s'applique à la sauvegarde au hangar.
- La Cité morte disparaît, avec ses cinq blocs (PR 182) : elle n'a jamais été finie (probabilité 0 dans l'original) et n'apparaissait
  que dans Nouvelle partie, en créatif. Les autres planètes ne changent pas. Une partie dont le biome est inconnu de cette version
  s'ouvre en Automne, avec ses changements en place, au lieu de fermer le jeu (PR 181).
- En créatif, le joueur (en multijoueur, un administrateur ou un modérateur) casse la roche mère posée par un joueur ; celle du
  terrain reste incassable (PR 183).
- Hangar, carte et menu (ajout du port, PR 223) : au hangar, la fenêtre « quitter sans sauvegarder » répond au clavier et à
  la manette ; sur la carte, la position du vaisseau dans un système solaire est enregistrée ; les vagues de l'eau bougent
  sur la planète du menu principal ; les icônes des petits blocs sont plus grandes et centrées ; l'avertissement des blocs
  inconnus dit quelle version a enregistré la partie.
- Chargements plus rapides (PR 224) : sur PC, les grandes planètes se chargent environ deux fois plus vite (une géante, de
  16-17 s à 7,5 s) et la génération des planètes est environ 40 % plus rapide, avec exactement les mêmes mondes ; la carte
  des étoiles est prête plus tôt et, dans le navigateur, s'ouvre sans figer l'écran de chargement ; l'arrivée dans un système
  ne marque plus d'arrêt ; le premier son de la partie ne fige plus le jeu. Le clavier et la manette utilisés ensemble ne
  doublent plus la vitesse.
- Corrections : en multijoueur, le tutoriel continue après l'atterrissage (il demandait sans fin de descendre par le
  téléporteur, PR 190) ; en multijoueur, poser au hangar un escalier, une porte ou un tableau tourné ne fait plus refuser le
  vaisseau par le serveur (PR 218) ; les coffres du vaisseau ont le même contenu au hangar et dans le vaisseau-mère (ils
  paraissaient vides et un dépôt pouvait se perdre ou se dupliquer) ; le reste d'une pile ramassée en partie reste aux pieds
  du joueur ; en créatif, plus de barre de vie ni de flash bleu de soin ; la carte ne garde plus ses textures en mémoire à
  chaque ouverture ; l'aide à l'écran s'arrête avant les avis en haut à droite ; sous macOS, le bouton « Ouvrir le dossier »
  de l'éditeur de kubes fonctionne (PR 223) ; les kubes de l'éditeur gardent leur nom après un Kube mystère (PR 180) ; les
  avis du bas ne couvrent plus les boutons des menus, des panneaux ni de la carte (PR 216) ; boutons, textes et avis restent
  dans leurs panneaux et dans la fenêtre (pseudos longs, barre d'inventaire sous les menus, fiches de recettes, fenêtre de
  mot de passe ; PR 219) ; le chat et les noms des joueurs ne passent plus par-dessus les écrans de menu (PR 217) ; un émoji
  n'est plus coupé en morceaux à la fin d'un message et s'affiche comme un seul caractère ; le chat et les pseudos retirent
  les caractères invisibles, l'inversion droite-gauche et les accents empilés ; un mot très long ne sort plus du chat ni des
  bulles ; une liste de noms, un historique ou des cadeaux trop longs ne déconnectent plus du serveur (PR 222) ; les options
  ne sont plus réenregistrées quand rien n'a changé (dans le navigateur, plus de « Sauvegarde… » en sortant des options sans
  rien toucher ; PR 227).
- Banc d'essai et serveur (PR 177, 178, 189 et 219) : le serveur multijoueur se compile aussi pour Node.js avec PostgreSQL et
  se déploie avec Katal (`port/eternaltwin/README.md`) ; la base de données ESCorp peut afficher une description pour chaque
  bloc (pas encore de textes), avec un outil d'export et d'import pour qui les écrira ; WsBots vérifie un serveur par son
  WebSocket et `port/dev/ui_fit.ps1` vérifie que rien ne sort de son panneau dans les trois langues et sept tailles de
  fenêtre.
## v1.0
- **Multijoueur** (ajout du port, PR 156) : bouton Multijoueur au menu principal, entre Nouvelle partie et l'Éditeur de Kubes,
  avec les serveurs enregistrés et les parties du réseau local (état, joueurs, ping, version), ajout et modification, mot de
  passe et pseudo. « Créer une partie » part d'une partie enregistrée (ou d'une nouvelle), qui reste la même : la liste la
  marque « Multijoueur », jouée seule sans réseau elle garde ce qui a été fait en multijoueur, et elle se réhéberge. On choisit
  le nom du serveur, le port (55055 sauf changement ; l'hôte le change en cours de partie), le mot de passe, la visibilité sur
  le réseau local, l'UPnP (si la box refuse, le jeu dit quel port ouvrir à la main) et le dépôt de l'équipement à la mort.
  Serveur dédié sans fenêtre : `Galaxy55_Serveur.exe` (`.sh` sous Linux et macOS ; console : `stop`, `list`, `kick`, `ban`,
  `op`, `say`, `port`…). Identité secrète sans compte (`identite.g55`, dans le dossier des données : copie-la pour la garder et
  ne la donne à personne), connexion chiffrée et même version obligatoire pour tous. Les joueurs Windows, Linux et macOS jouent
  ensemble.
- En multijoueur (ajout du port, PR 156, 159 et 174), chaque joueur a sa galaxie. Ses planètes s'ouvrent à des invités
  explorateurs (ils construisent, cassent et fabriquent) ou visiteurs (ils visitent seulement, avec ce qu'on leur permet :
  coffres, blocs, ramasser) ; un gestionnaire peut ouvrir la sienne à la visite de tout le serveur. Une planète se cède (celui
  qui la reçoit doit avoir une licence libre) ou s'abandonne, et le système de l'hôte apparaît sur la carte de l'invité, avec
  les icônes de cadenas et d'appareil photo de Kube. Sur une planète partagée, seul le propriétaire pilote son vaisseau et tout
  le monde atterrit là où il le laisse. Les autres joueurs sont des cônes avec leur nom et leur laser ; chat monde, planète ou
  privé (T ; `/m pseudo texte`), liste des joueurs (Tab maintenu) et Pause > Options multijoueur, où les gestionnaires nomment
  des gestionnaires, expulsent, bannissent et changent le nom, le mot de passe, le réseau local et le dépôt de l'équipement. Le
  mode créatif et les licences illimitées sont des droits à part du rôle de gestionnaire (PR 174) : le propriétaire les a tous,
  un gestionnaire ne donne ou ne retire que ceux qu'il a, et dans une partie d'aventure partagée personne ne les a, pas même
  l'hôte (ils sont gardés dans `droits.txt`). Le serveur décide de tout ce qui crée ou détruit des objets (inventaires, objets au
  sol, coffres, mort, vaisseau, synthétiseur, hangar, boutique, contrats, licences, comètes propres à chaque joueur, tutoriel) :
  pas de duplication, vérifié par un test d'endurance. Les kubes de l'éditeur sont envoyés par le serveur (ceux de l'hôte, ou ceux
  de `serveur/kubes` sur un serveur dédié), sans rien écrire sur le disque du joueur. En multijoueur la pause n'arrête pas le
  monde.
- **Améliorations ESCorp** (ajout du port, PR 164) : l'écran Améliorations ESCorp (ordinateur de bord > Contacter l'ESCorp) a ses
  six premières améliorations, payées en hexalite : « Agrandissement du stockage » (+2 cases de blocs par niveau, 200 x niveau,
  de 4 à 20 cases sur deux lignes), « Réservoirs du stockage » (+24 charges de Citronox, +12 d'etherium et +2 roses par niveau, 300
  chacun, sans plafond), « Licence d'exploration supplémentaire » (+1 par niveau, 500 x niveau, de 3 à 10 ; absente avec des
  licences illimitées), « Sauvegarde d'équipement : comètes » (250) et « Sauvegarde d'équipement : planète principale » (500 ;
  liée à ta planète principale actuelle, perdue si elle change), activables et désactivables gratuitement, et « Bouées de
  sauvetage » (50 l'unité : une mort ou un Maj+K qui laisserait l'équipement au sol en consomme une et tu gardes tout ; leur
  nombre s'affiche à droite de la barre). Les sauvegardes et les bouées n'apparaissent pas si la partie ou le serveur ne laisse
  pas l'équipement au sol. En multijoueur, chaque joueur a les siennes et le serveur rejoue chaque achat.
- **Sapin de Noël** (ajout du port, PR 161 et 175) : le premier évènement du calendrier. Du 1er au 31 décembre, environ 1
  planète sur 5 découverte ces jours-là a un sapin de Noël : tronc de 2x2 en Bois Frimas, trois étages de Touffes de sapin, deux
  guirlandes en spirale, une couronne de Feuilles de Noël (nouveau bloc, avec de petites lumières qui éclairent), 6 Kubes de
  Noël autour du tronc et un disque de Terre glaciale, le tout enneigé ; tant que l'évènement dure, il neige sur lui sur
  n'importe quelle planète. Le sapin reste sur sa planète après décembre (ce qui est construit dessus ne flotte pas et ce qui a
  été cassé ne revient pas) et les planètes déjà visitées n'en ont jamais. La base de données ESCorp le liste tant que
  l'évènement dure, une fois identifié ou si une planète de la partie en a un. Le robot achète les Feuilles de Noël mais ne les
  vend pas. Le jour est celui du PC (en multijoueur, celui du serveur).
- **Plantes en boîte** (ajout du port, PR 169) : « Dryade urticante en boîte » (Fer dessous et Dryade urticante dessus), qui
  blesse comme la plante, et 7 plantes sous verre, un cube de Verre basique avec la plante dedans qui ne soigne ni ne blesse
  (Verre basique dessous et la plante dessus) : Herbe haute, Sbeleleb mauve, Sbeleleb bleue, Dryade urticante, Dryade
  souterraine, Calendula sauvage (elle éclaire toujours) et Tombeline. Elles se récupèrent toujours quand on les casse, les
  liquides ne les cassent pas, et le robot les achète mais ne les vend pas. La Calendula en boîte et la Dryade urticante en boîte
  soignent ou blessent aussi quand on touche un de leurs côtés, pas seulement debout dessus (changement du port).
- **Braise solidifiée** (ajout du port, PR 168) : la jumelle chaude de l'Azote solidifié. Posée, elle enlève l'eau de sa sphère
  (celle du congélateur : rayon 4, 251 cases), la mer, l'eau posée et les cascades, pas la lave ni le sable mouvant, et
  l'empêche d'entrer tant qu'elle reste : sous la mer, elle ouvre une bulle sèche et les cascades passent par-dessus. Quand on
  l'enlève, l'eau revient. Le niveau de la mer ne baisse pas à cause d'elle. On ne pose ni eau ni source de cascade dans sa sphère
  (message en rouge, le bloc reste en main). Recettes : 8 Basalte (deux couches de 2x2), ou Fer dessous et Lave dessus, 2 chacune.
  Le robot l'achète 50 mais ne la vend pas. Il ne neige plus dans une bulle sous la mer.
- **Éditeur de Kubes : ligne et sélection** (ajout du port, PR 167) : outil Ligne (L ou 5), visible pendant qu'on glisse (clic
  droit : gomme ; Maj : horizontale, verticale ou à 45° ; avec le miroir), et Sélection (R ou 6) : glisser un rectangle, le
  déplacer (Ctrl : une copie), Ctrl+C, Ctrl+X, Ctrl+V, Suppr et Ctrl+A, avec les boutons Copier, Couper, Coller et Effacer sous
  les outils. Ce qui est collé flotte là où il a été copié, aussi sur une autre face ou dans un autre kube, jusqu'à Entrée ou un
  clic à côté ; Échap ou Ctrl+Z l'annulent, et ses pixels vides laissent voir ce qui est dessous. Le presse-papiers dure tant que
  le jeu est ouvert.
- **Hexalite** (changement du port, PR 151 et 164 : dans l'original ils n'avaient pas de nom et le port les appelait bonus) : les
  cristaux verts s'appellent maintenant Petit cristal d'hexalite, Cristal d'hexalite et Gros cristal d'hexalite, ce qu'ils
  donnent Hexalite, et leurs anomalies Cristaux d'hexalite et Cristaux d'hexalite souterrains. Les parties ne changent pas.
- **Sources et cascades de lave** (ajout du port, PR 150) : dans la base de données ESCorp, la source de lave des grottes et la
  cascade de lave sont des anomalies à part, Source de lave et Cascade de lave, avec leur notification (avant, elles étaient
  annoncées comme Source souterraine et Cascade, d'eau). Les planètes ne changent pas ; une partie qui a déjà identifié une source
  de lave comme Source souterraine la garde.
- **Générateur de planètes, versions 2 et 3** (changement du port, PR 170 et 171) : la lave et les cascades générées cassent les
  herbes et les plantes qu'elles rencontrent, comme en jeu, au lieu de rester arrêtées dessus ou à côté (flancs des volcans de
  Mars, cascades des Sommets enneigés : avec la version 1, 813 cases arrêtées dans 42 des 260 planètes de test ; avec la 2,
  aucune), et les cascades générées coulent depuis leur source (celles des plafonds des grottes restaient suspendues en un seul
  bloc : 23 planètes sur 240). **Seulement sur les planètes visitées pour la première fois** : celles déjà visitées gardent leur
  version et ne changent pas.
- Libérer une licence (ajout du port, PR 159) : ordinateur de bord > Licences d'exploration > « Libérer une licence » liste les
  planètes sous licence, sauf la principale et celle où tu te trouves, avec leur biome ; en libérer une demande confirmation et
  fait comme Abandonner sur la carte stellaire. En multijoueur, chaque ligne dit qui est sur la planète et a « Accès » ; une
  planète avec d'autres joueurs dessus ne peut être ni libérée ni abandonnée.
- La charge d'etherium casse maintenant la Roche antique et les fossiles (les deux Fossiles), et donc aussi la Bombe antique ; la
  charge rose ne casse plus que le Coeur noir, qui se mine toujours aussi vite (changement du port, PR 173 : dans l'original,
  c'était la charge rose). Le robot marchand n'achète ni ne vend plus la Roche antique, les fossiles, la Bombe antique, le Coeur
  noir ni la Lumière noire (ils sont grisés dans la boutique).
- La Calendula en boîte se récupère toujours quand on la casse et la Calendula sauvage se lâche 1 fois sur 10 (changement du
  port, PR 152 : dans l'original, 9 sur 10 et 1 sur 20). Dans la zone du synthétiseur et dans le hangar, tout se récupère, comme
  avant.
- Mourir à bord du vaisseau, au-dessus de n'importe quelle planète ou comète, ne laisse plus l'équipement dans un conteneur : tu
  le gardes, en solo et en multijoueur (changement du port, PR 164). Les conteneurs déjà laissés à bord se chargent toujours et se
  ramassent.
- Charges roses : 10 au plus dans l'inventaire et 2 dans le stockage du vaisseau (changement du port, PR 164 : avant 20 et 5 ; 20
  dans l'inventaire de l'original). Une partie qui en a plus les garde : elles ne peuvent que baisser. Les compteurs du stockage
  affichent « / 24 », alignés à droite, et « / ∞ » pour l'hexalite.
- Notifications de charges (ajout du port, PR 155) : dans le tutoriel, une charge ramassée pulse avec un halo et « +3 charges de
  Citronox » s'affiche 3 s à côté du compteur. Miner un bloc sans la charge qu'il demande affiche en haut à droite la
  notification « Laser · Charge manquante », avec le nom et l'icône de la charge (l'original ne disait rien) : une seule tant
  qu'on continue de miner, qui part 2,5 s après. Rien en créatif ni sur la zone de synthèse.
- Tutoriel (changement du port, PR 154) : sur la zone du synthétiseur, on ne peut poser que de la Bauxite et de l'Aluminium, ce
  que demandent ses recettes ; un autre bloc n'est ni posé ni dépensé, et la zone dit pourquoi en rouge un instant.
- En créatif, la ligne de la touche F (coordonnées et FPS) affiche en dessous « Anomalie : <nom> » quand tu es dans une anomalie
  ou debout dessus (ajout du port, PR 162).
- L'aide des touches en haut à gauche est désactivée par défaut (PR 157) : elle se remet dans Options > Interface > « Aide à
  l'écran ». Elle se désactive une fois pour tout le monde, anciennes parties comprises, et qui la remet la garde.
- Plus d'images par seconde (PR 163) : les morceaux de la planète hors de la vue ne sont plus dessinés, sans rien changer à ce
  qu'on voit. Sur le PC de test, sans VSync : une planète de taille 3 passe de 71 à 138 FPS debout et de 75 à 190 en marchant ;
  une de taille 1, de 82 à 219 et de 105 à 288 (médianes).
- L'eau vue à travers une autre eau ne change plus selon l'angle (PR 158) : plus de parties pâles ou saturées dans les monticules
  d'eau ni de coupures droites aux bords des morceaux, plus de taches en escalier sur les feuilles immergées des forêts inondées
  des Terres Rouges, ni de cube sombre de la glace immergée vue d'un côté.
- Avec le trackpad d'un Mac, la base de données ESCorp ne remonte plus en haut quand on descend, et la boutique, la palette et la
  barre ne changent plus seules de page ou de case (PR 153). Un geste très lent ne fait rien.
- Miner le bloc sous un Cristal d'hexalite ne laisse plus sa base brune flotter, ni la Plante à citronox de la Terre glaciale
  (PR 166, bug de l'original).
- Moins de travail après avoir utilisé le synthétiseur (PR 172) : les particules des blocs de sa zone ne créent plus 1,5 à 1,8 Mo
  par image (maintenant environ 50 Ko) et les maillages du vaisseau ne grossissent plus à chaque recette. Un joueur avec une
  Intel HD 4600 sous Linux voyait le jeu ralentir en l'utilisant ; ce n'est pas reproduit ici (à confirmer que c'est corrigé).
- Sous Windows, le zip se lance avec `Galaxy55.exe` (OpenGL), `Galaxy55_DX.exe` (DirectX) et `Galaxy55_Serveur.exe` (serveur
  dédié, dans sa console), à la place de `jugar.bat`, `jugar_dx.bat` et `galaxy55-serveur.bat`, qui restent dans le dépôt pour
  lancer ce qu'on compile (PR 156 et 176). Si le serveur ne peut pas démarrer (port déjà pris…), sa console reste ouverte avec
  l'erreur.
- Un kube mystère (bloc inconnu) garde son nom quand on le casse ; une partie d'un générateur plus récent prévient avant de
  s'ouvrir (avant, elle était générée sans rien dire avec celui de cette version) ; un vaisseau jamais piloté ne change plus de
  place si le terrain change, car sa place est enregistrée au premier atterrissage (PR 175).
- Multijoueur, par rapport aux versions de test (PR 160, 165 et 175) : la porte blindée tournée et les tableaux tournés se posent
  en survie ; la limite de licences s'applique et la carte montre toutes les planètes partagées ; Menu principal, Quitter ou
  fermer la fenêtre ferment la session après l'enregistrement (une partie solo jouée ensuite n'était plus enregistrée dans son
  fichier) ; un emoji dans un pseudo, le chat ou un nom ne plante plus le serveur ni le jeu ; tourner longtemps du même côté (à
  la manette), piloter le vaisseau, ou un conteneur de mort qui ne tient pas dans l'inventaire ou vient d'atterrir ne font plus
  expulser du serveur ; le serveur ne s'arrête plus sur une erreur dans un message, sa base de données ou un fichier, et ses
  kubes de l'éditeur ne changent plus quand le jeu a de nouveaux blocs ; « Oui » à la question du tutoriel le lance vraiment ; le
  turbo mineur marche ; casser un bloc fait tomber les lianes, les rideaux de feuilles et les fenêtres au-dessus et couler les
  liquides, comme en solo ; une identité illisible n'est plus remplacée sans prévenir.
- Paquets (PR 156 et 175) : le zip Windows contient le serveur dédié ; Linux a son zip (`-linux`), avec HashLink 1.16 et SDL3
  dans son dossier `hashlink` (rien à installer sur un Linux 64 bits avec glibc 2.35 ou plus récent), et macOS le sien (`-mac`),
  avec le code C et `compilar.sh`, qui fabrique une fois « Galaxy 55.app » sur le Mac. Un workflow GitHub Actions fabrique aussi
  une app macOS autonome (puce Apple) pour chaque tag `v*` et l'ajoute à sa release si elle existe.
- Banc d'essai (PR 156-175) : tests sans écran du réseau (monde, objets, économie, vaisseau, hangar, comètes, tutoriel, kubes et
  endurance) et du chiffrement, `port/dev/multirun.ps1` pour ouvrir plusieurs parties à la fois et scripts `port/dev/mp_*.txt` ;
  `--date=AAAA-MM-JJ` pour les évènements du calendrier ; le vérificateur de planètes compte les liquides arrêtés (`--liquidos`).

## v0.9 — pre-release
- PR 130-139 intégrées : contrat spécial en premier (130), Conteneur ESCorp en glisser-déposer (131), stockage du vaisseau sur
  l'ordinateur de bord (132), à la mort l'équipement reste dans un conteneur, avec une option pour l'enlever (133), les clics hors
  d'une fenêtre n'atteignent plus le menu dessous (134), cristaux verts de bonus et autres blocs de charge dans la palette créative
  (135, 136), molette en boucle (137), une pile jetée de blocs de charge se ramasse (138) et menu « Contacter l'ESCorp » avec
  commerce, contrats et améliorations (139). Tout est ajout ou changement du port.
- Ordinateur de bord (changement du port, fusion de 132 et 139) : Stockage garde son bouton ; Commerce et Contrats passent dans le
  sous-menu ESCorp.
- **Nouveau générateur de planètes** (changement du port, PR 143 et 146) : il suit les étapes de l'original, mais chaque étape,
  chaque structure et chaque bonus a son propre hasard, et les structures sont placées par régions dans un ordre fixe ; ainsi,
  une nouvelle structure ne changera la planète que dans sa boîte, et chaque planète retient la version du générateur de sa
  première visite. Les planètes ne sont plus identiques à celles de la version Flash. **Les anciennes parties changent** :
  leurs planètes sont générées avec le nouveau générateur, ce que tu as construit est toujours là, mais le terrain autour peut
  changer (trous, blocs qui flottent ou se retrouvent enterrés) ; la liste les marque « Ancienne partie » et prévient à
  l'ouverture.
- **Parties en fichiers `.g55`** (changement du port, PR 146) : chaque partie est un seul fichier dans `saves`, qui garde les
  blocs par leur nom. Une partie avec des blocs d'une version plus récente ne perd plus rien : ils s'affichent en kubes
  mystère et sont gardés tels quels (avant, ils étaient effacés, avec une copie). Bien plus petit (une partie de test passe de
  791 Ko à 1,9 Ko) et plus rapide à enregistrer et à lire ; l'ancien fichier n'est remplacé qu'une fois le nouveau complet (si
  le jeu se ferme en cours, l'ancien reste). Les parties `.json` d'avant sont converties quand on les joue, et le `.json` et sa
  miniature passent dans `saves/backups`. Une partie illisible apparaît comme « Partie illisible ».
- **Tableaux** (ajout du port, PR 141) : les 16 tableaux de CroqueMotel (Motion Twin) sont dans la palette créative. Un tableau
  est une plaque fine collée au mur visé, tournée vers le joueur ; il ne se pose ni au sol ni au plafond. Il laisse passer la
  lumière, l'eau et la lave le cassent et, si on enlève son mur, il tombe avec son bloc. L'éditeur de Kubes a une nouvelle
  forme, « Tableau (au mur) », avec trois modèles.
- **Les kubes de l'éditeur dans ton monde** (ajout du port, PR 129) : dans une partie créative, les `.kube` du dossier `kubes`
  (faits dans l'éditeur de Kubes ou déposés là) arrivent à la fin de la palette, avec un coin cyan, et se posent et se cassent
  comme les autres blocs, avec toutes les formes de l'éditeur (la porte qui s'ouvre et le plan qui tourne aussi). Jusqu'à 128
  par partie. Un kube retouché a son nouvel aspect au prochain chargement de la partie ; un kube supprimé devient un kube mystère et revient avec son fichier.
  Les parties en aventure ne les chargent pas et on ne peut pas les poser dans le hangar.
- **Version de chaque partie** (ajout du port, PR 127) : la liste des parties affiche, en bas à droite, la version du jeu qui a
  créé la partie et celle qui l'a enregistrée en dernier (« Version 0.8.1 », ou « Versions 0.7 à 0.8.1 » si elles diffèrent ;
  « ? » pour une partie d'avant ce changement).
- En marchant, on monte sur les dalles sans sauter (changement du port, PR 140 ; dans l'original elles arrêtaient comme un mur) :
  Dalle en bois, Dalle blindée, et une dalle puis un bloc plein en deux pas. La vue monte en douceur. Un bloc plein, ou une
  dalle sous un plafond sans place pour la tête, arrêtent toujours.
- Chargement plus rapide (PR 146) : la planète est générée 2 à 3 fois plus vite et en arrière-plan, sans arrêts de 0,5-1 s sur
  l'écran de chargement, et le maillage d'une grande planète est envoyé en 0,2-0,8 s (avant 2,6-3,7 s).
- La carte des étoiles s'ouvre sans figer le jeu (PR 144) : au décollage, il s'arrêtait environ 9 s ; maintenant l'écran de
  chargement répond toujours et sa barre avance pendant que les fonds se dessinent (8-12 s sur le PC de test). Entrer dans un
  système prend aussi moins de temps (environ 130 ms, avant 200).
- Avec une Intel HD 4600 sous Linux (Mesa), les cascades et les gemmes ne sont plus invisibles ni noires, le verre ne montre
  plus seulement son cadre et le menu principal s'affiche (PR 126 et 128, vérifié sur le PC concerné). Les étoiles ont le même
  aspect.
- L'eau acide vue en rasant n'est plus couverte de fines rayures, comme de la pluie (PR 148) : vue en rasant, l'eau prend la
  couleur moyenne de sa texture ; vue de dessus, elle ne change pas. Les autres eaux perdent aussi leur moiré au loin.
- Éditeur de Kubes : le `datagen.txt` ne donne plus de prix aux variantes d'une porte (tournée, ouverte) ni d'un plan (tourné),
  qui restent ainsi hors de la palette créative, comme les portes et fenêtres du jeu (PR 142).
- L'option « Équipement à terre » s'appelle maintenant « Dépôt de l'équipement à la mort » (PR 147).
- Banc d'essai (PR 145 et 146) : `port/dev/runall.ps1` lance tous les scripts et compare deux compilations ; les scripts
  cherchent ce qui a été généré (`find`) au lieu de coordonnées fixes ; les tests ne s'arrêtent plus sur leur première image.

## v0.8.1 — pre-release
- **Écran d'inventaire** (ajout du port, PR 125) : en aventure, I (ou R3) ouvre un panneau avec les 10 cases de la barre :
  glisser, partager les piles, jeter hors du panneau, comme dans Minecraft. En créatif, I ouvre toujours la palette.
- **Du créatif à la survie** (ajout du port, PR 121 et 125) : une partie créée en créatif peut passer en survie et revenir (bouton
  dans la palette et dans l'écran d'inventaire). Le mode est enregistré avec la partie.
- **Recherche dans la palette** (ajout du port, PR 122) : un champ dans la palette créative filtre blocs et kubes par leur nom.
- **Contrat spécial ESCorp** (ajout du port, PR 123) : une fois par partie, 16 Terre rouge donnent un Conteneur ESCorp, sans
  limite de temps. Nouvelle étape « Contrats » dans le tutoriel.
- La visière du casque suit le redimensionnement de la fenêtre avec l'ordinateur de bord, la pause ou un panneau ouvert
  (changement du port, PR 120) ; il restait des bandes sombres ou ses bords sortaient de l'écran.
- La palette créative ne montre plus deux fois l'Eau acide (PR 124).
- **Touches au choix** (ajout du port, PR 118) : Options > Contrôles > Personnaliser les touches. 28 actions, jusqu'à 4 touches
  ou boutons de souris chacune ; une touche déjà prise par une autre action passe en rouge, et un bouton remet les touches
  d'origine. Enregistrées dans `settings.json`. L'aide à l'écran et le tutoriel montrent les touches choisies. Échap, les
  touches des menus, la molette et la manette ne changent pas. L'option « A/D et flèches » devient « Gauche et droite ».
- **Cadre de sélection** (ajout du port, PR 117) : nouvelle option dans Options > Interface pour cacher le cadre orange du bloc
  visé. Activée par défaut.
- **Plus de 255 blocs différents par monde** (changement du port, PR 116) : chaque case garde son bloc sur deux octets. Plus
  de blocs refusés faute de place. Les sauvegardes ne changent pas. Le monde prend deux fois plus de mémoire.
- Le kube invisible se voit translucide posé au sol et en main (changement du port, PR 119) ; avant il ne se voyait pas.
- Dépôt : la branche `port-hashlink`, une copie de `main`, a été supprimée. Tout le travail est sur `main`.

## v0.8 — pre-release
- **Kubes de Kube** (ajout du portage) : les 77 blocs de Kube (Motion Twin, 2010) sont dans le jeu en blocs pleins, avec
  leurs textures, leur lumière et leur transparence, dans la palette créative et la base de données ESCorp. L'Eau de Kube et
  la Lave de Kube coulent sur leurs faces comme dans Kube, mais ne s'écoulent pas et ne blessent pas. Chacun est aussi dans
  `port/kubes` en fichier `.kube`, pour le retoucher dans l'éditeur de Kubes. Un monde ne garde que 255 blocs différents :
  si un nouveau ne tient plus, il n'est pas posé ni consommé.
- **Anomalie invisible** (ajout du portage) : sur environ 1 planète normale sur 8 (pas sur les comètes), un cube de 4x4x4
  flotte à 10-20 blocs du sol : 8 Coffres de Kube entourés de kubes Invisibles. Le kube invisible a l'air du ciel derrière
  lui et cache ce qui est plus loin ; à travers une vitre blindée teintée ou de la glace noire, il apparaît comme sous une
  lumière noire, avec des arêtes bleues. La base de données ESCorp la compte comme anomalie (repérée en passant dessous ou à
  côté). Les planètes sans elle ne changent pas et les sauvegardes restent valables.
- **Gemmes de Kube** (ajout du portage) : dans le synthétiseur, un Coffre de Kube donne au hasard un Rubis, un Saphir, une
  Émeraude ou une Améthyste (un Kube mystère s'affiche avant la fabrication) ; 8 gemmes identiques font une Ombre et 8 Ombres
  un Téléport, qui ne fait rien pour l'instant. Dans la base de données, la recette du coffre montre ses quatre résultats
  possibles.
- **Vitres blindées de couleur** (ajout du portage) : une vitre blindée avec une gemme dessus donne une vitre blindée teintée
  rouge (Rubis), bleue (Saphir), verte (Émeraude) ou rose (Améthyste). Ce sont des blocs du vaisseau, plus clairs que la
  vitre blindée teintée et, contrairement à elle, ils ne révèlent pas les kubes invisibles. Le robot marchand les achète
  100 et ne les vend pas.
- **Boutique du vaisseau-mère** (ajout du portage) : l'étal du robot marchand est au milieu du hangar, entre les deux rangées
  de baies (avant, dans la proue, loin de tout). C'est un étal ouvert, fait de blocs du vaisseau, avec un mur invisible
  au-dessus du comptoir. Plus d'ordinateur : le robot se tourne vers toi et, en cliquant dessus, on lui parle dans une
  fenêtre comme celle des contrats : 1. commercer (la boutique), 2. discuter (conseils, rumeurs et blagues de robot) et
  3. au revoir, avec les touches numériques, la souris, les flèches ou la manette. Pendant le tutoriel, on ne peut pas
  commercer.
- Une partie enregistrée dans le vaisseau-mère se charge dedans, là où tu étais (avant, elle s'ouvrait sur la carte
  stellaire).
- Synthétiseur (changement du portage) : les recettes donnent plus. Le bois (aussi celui de Grozarb et le bois Frimas) donne
  4 planches (2 avant), 4 planches en carré donnent 4 dalles en bois (1 avant) et beaucoup de recettes donnent 2 au lieu de 1
  (barreaux de fenêtre, colonnes, carrelage en rosh, rideau de feuilles, verre, porte et dalle blindées, agrégats...).
- Recettes et blocs nouveaux (ajout du portage) : **Colonne en rosh** (2 rosh l'un sur l'autre) et **Carrelages en
  rouge'rosh, de roche douce et du frimas** (8 de leur roche en deux couches de 2x2), 2 par recette. Le **Conteneur ESCorp**
  se fabrique avec 8 fers en deux couches de 2x2 et apparaît dans la palette créative (avant, impossible d'en avoir un). Le
  tronc de lunimeuse se fait avec 2 lunimeuses mortes (avant 2 roches lunaires), qui tombent toujours : la recette marche en
  aventure.
- Robot marchand (changement du portage) : ce qui se fabrique avec ce qu'il vend ne se revend plus au-dessus du prix de ses
  ingrédients (planches 3, verre basique 4, lumine et lanterne 12, blindage et vitre blindée 100...). Les charges de
  citronox coûtent 20 (120 avant), le moteur spatial 1000 et le Conteneur ESCorp 400. Il ne vend plus, mais achète toujours,
  les murs et carrelages, les colonnes, les pièces du vaisseau (l'aluminium reste en vente pour les fabriquer), les minerais
  et cristaux trouvés sur les planètes, ce que seules les anomalies donnent et d'autres trouvailles rares. Il ne vend ni
  n'achète les kubes, les blocs spéciaux (sauf le moteur spatial et le conteneur), le vieux citronox et les fragments
  d'etherium bleu.
- **Contrats ESCorp en plusieurs fois** : avec une partie des blocs seulement, « Donner » remet ceux que tu portes et le
  contrat reste en cours en haut du panneau. Il n'expire plus avec le tableau, se termine quand tu veux et la récompense
  entière est payée avec le dernier bloc. Il prend une ligne du tableau (avec 3 en cours, il est plein). « Abandonner »
  demande confirmation : les blocs donnés sont perdus et rien n'est payé. Il est enregistré avec la partie.
- Base de données ESCorp : les kubes suivent un ordre plus proche de l'original : d'abord ceux des planètes, planète par
  planète (dans l'ordre de l'onglet Espace), puis ceux des comètes et ceux que seules les anomalies donnent, les blocs
  fabriqués dans l'ordre de leurs recettes, les blocs spéciaux et les kubes. Les recettes vont par matériau : bois, pierre,
  vaisseau, verre et lumière, agrégats, fer et appareils, charges.
- Éditeur de Kubes : un bouton à côté de « Rotation auto » montre un bloc de 2x2x2 ou de 3x3x3 du même kube, pour voir comment
  ses faces se raccordent. La molette zoome vers le point sous le curseur (de 50 % à 600 %), et + et - du pavé numérique vers
  le centre. En faisant glisser la vue, le kube tourne dans le sens de la souris (avant, à l'envers). Le verre et la glace
  s'affichent comme dans le monde, faces avant seulement (avant, celles de derrière passaient par-dessus).
- Les icônes des blocs sont lisses dans toute l'interface (barre d'inventaire, palette, coffre, boutique, contrats, éditeur
  de Kubes), comme dans la base de données : plus de pixels sautés ni d'icônes crénelées dans une petite fenêtre, et les
  translucides (verre, glace, eau, sable mouvant, HUD blindé, champ de force...) ne paraissent plus creux ni sombres.
- Le fondu d'écran de la bombe antique ne clignote plus (changement du portage, pour les personnes épileptiques) : dans une
  réaction en chaîne ou avec plusieurs bombes d'affilée, il se prolonge au lieu de recommencer et ne remonte qu'une fois par
  seconde au plus (avant, jusqu'à 15-17 flashs rouges et blancs par seconde). Les dégâts et les secousses ne changent pas.
- Charger une partie enregistrée par une version plus récente, avec des blocs que celle-ci ne connaît pas, ne ferme plus le
  jeu : il demande d'abord et, si on accepte, garde une copie dans `saves/backups`, supprime ces blocs et dit ce qu'il a
  supprimé et où est la copie.
- La version DirectX ne se ferme plus à l'ouverture de la base de données ESCorp quand elle contient une nouveauté.
- En arrivant sur une planète, la scène ne devrait plus clignoter quelques secondes sur certains PC (à confirmer sur un PC
  où ça arrivait) : les icônes de réserve de la base de données sont terminées sur l'écran de chargement. Le jeu écrit
  `gpu.txt` (carte graphique et pilote) dans son dossier de données, à joindre quand on signale un bug d'affichage.
- Le conteneur s'appelle « Conteneur ESCorp » (avant « EScorp »).
- `jugar.bat` et `jugar_dx.bat` (à la compilation) trouvent aussi `hl.exe` directement dans `tools-portable\hashlink`.

## v0.7 — pre-release
- **Base de données ESCorp** (ajout du portage), dans l'ordinateur de bord, avec trois onglets : le **Kubindex**, avec tous
  les kubes du jeu par catégorie (viser un kube au laser le repère ; l'avoir dans l'inventaire le récupère, avec le nombre de
  fois où il a été posé, cassé et fabriqué, les recettes qui le donnent et celles qui l'utilisent) ; **Espace**, avec les types
  de planète et de comète explorés et les anomalies croisées ; et **Recettes**, découvertes en récupérant un de leurs kubes.
  Une notification en haut à droite annonce les nouveautés et les nouvelles fiches sont marquées jusqu'à ce qu'on les
  regarde. Elle s'ouvre instantanément. En créatif, tout est connu ; dans le tutoriel, elle s'ouvre après la fabrication
  du blindage.
- **Comètes** (ajout du portage) : de petits mondes qui passent un moment dans les systèmes solaires (à chaque tranche de
  2 heures, un système a 1 chance sur 6). Scanner une comète, c'est y atterrir, sans utiliser de licence. Le temps d'amarrage
  est compté (de 1:30 à 15:00 selon la vitesse du vaisseau ; il ne s'écoule qu'au sol) et, une fois écoulé, on revient au
  vaisseau. Au décollage, elle est perdue. La comète calcinée a un sol de roche de cratère, des débris calcinés, des filons
  d'etherium avec des météorites d'etherium et de la lave, sans eau.
- Plus de blocages à l'apparition du menu de démarrage, sur les écrans de chargement, en arrivant sur une planète ni au
  chargement du vaisseau-mère (avant, jusqu'à près d'une seconde, et environ 6 s à la première visite du vaisseau-mère).
- Tomber dans le sable mouvant : en le touchant, on prend le choc de la chute, comme sur le sol, et le sable arrête la chute
  (changement du portage : dans l'original, les dégâts arrivaient à la fin, pour toute la chute).
- Un bloc cassé dans la zone du synthétiseur ou dans le hangar tombe toujours, même s'il ne tombe ailleurs qu'avec de la
  chance ; un bloc tombé enterré sous des blocs posés ressort par le côté au lieu de finir sur le toit du vaisseau
  (changements du portage).
- Hors de la planète principale, l'ordinateur de bord ne propose plus « Piloter le vaisseau » (avant, il s'affichait puis
  refusait).
- Les félicitations de la fin du tutoriel disparaissent au décollage et durent 12 s (16 avant) : elles ne reviennent plus sur
  la planète suivante, suivies de « voici ta planète principale ».
- Éditeur de Kubes : en français, l'aide dit de nouveau « enregistrer » pour Ctrl+S.
- Avec la base de données ESCorp ouverte, l'aide des touches ne se voit plus derrière ses onglets.
- **Éditeur de Kubes** (ajout du portage) : dans le menu de démarrage, sous Nouvelle partie. On dessine les faces d'un bloc
  pixel par pixel dans une des formes que le jeu sait déjà dessiner (cube, cube à 6 faces, boîte, porte, plante, panneau,
  colonne...), on le voit tourner en 3D et on l'enregistre en fichier `.kube` dans le dossier `kubes` des données du jeu pour
  nous l'envoyer. On peut partir de n'importe quel bloc du jeu.
- L'ordinateur du synthétiseur marche aussi avec un bloc en main et au clic droit (changement du portage).
- Deux clics rapides posent les deux blocs (changement du portage : l'original ne posait pas le second avant 0,47 s).
- Pendant le tutoriel, le synthétiseur ne fabrique que de l'aluminium et du blindage : on ne peut plus gaspiller l'aluminium
  dans une autre recette et rester bloqué.
- Le tutoriel affiche la flèche verte vers la planète de l'atterrissage d'urgence.
- En ouvrant l'ordinateur de bord ou le menu pause, le pointeur va au centre de la fenêtre.
- La fenêtre du jeu s'ouvre directement à sa taille et avec son titre (avant, elle apparaissait petite un instant).
- Les hautes herbes rouges ne lâchent plus de morceaux blancs en cassant.
- Le sol sous des blocs partiels collés (p. ex. quatre lingots de fer ou d'aluminium dans le vaisseau) n'est plus noir
  (changement du portage : dans l'original ces blocs ne laissent pas passer la lumière ; murs et plafonds inchangés).
- Éditeur de Kubes : un kube nommé comme un nom réservé de Windows (con, aux, nul...) peut maintenant être enregistré.
- **Licences d'exploration ESCorp** (ajout du port ; dans l'original, le serveur les gérait) : en aventure, scanner une
  planète utilise une licence, 4 en tout (1 principale et 3 d'exploration) ; illimité en créatif. La première planète
  scannée est la principale (avec le tutoriel, la sienne). **Le vaisseau ne se pilote qu'au-dessus de la planète
  principale** : ailleurs, l'ordinateur de bord ne propose pas « Piloter le vaisseau ». Là, « Licences d'exploration » les
  montre et permet de changer de planète principale
  (gratuit la première fois, puis 1000 crédits et 24 heures réelles entre deux changements) ; sur la carte, « Abandonner »
  libère la licence d'une planète. Les anciennes parties donnent une licence aux planètes visitées et celle de départ est la principale.
- Le volume des Options s'applique enfin aux sons (à 0, plus rien).
- Une cascade derrière du verre se voit ; la caméra n'entre plus dans le bloc du dessus en montant une cascade.
- On pose un bloc sur les hautes herbes (elles sont écrasées) et l'aperçu de pose n'apparaît que là où l'on peut poser.
- Les blocs lâchés ne tremblent plus au sol ; les herbes donnent leur propre herbe.
- La neige ne couvre les blocs que sur la planète enneigée et à ciel ouvert.
- Le brouillard dépend de la distance et ne change plus en tournant la caméra.
- L'ordinateur de bord, la boutique, les contrats et les licences ne mettent plus le jeu en pause (on continue à guérir dans le vaisseau).
- Le robot marchand ne saute plus avec le vaisseau dans un système ; ouvrir la carte ne ferme plus le jeu sur un PC lent.
- Boutons de l'ordinateur de bord sans les notes entre parenthèses.
- Les blocs partiels à côté d'un néon sont de nouveau éclairés ; le vaisseau reste visible en passant le bord du monde.

## v0.6 — pre-release
- Dépôt : les fichiers qui servaient seulement à compiler la version Flash (`client*.hxml`, `build.bat`/`build.sh`, les SWF de
  `release/`, `libs/heaps` et `libs/format_old`) sont retirés de `main`. Ils restent intacts dans la branche `flash`. Le jeu ne change pas.
- **Piloter le vaisseau** (ajout du portage) : dans l'ordinateur de bord, « Piloter le vaisseau » le déplace au-dessus de la
  planète avec WASD ou le stick gauche (la souris ou le stick droit tournent la caméra) et E, Échap, B ou Start l'y laissent.
  Toujours à la même hauteur et sans coût ; il accélère et freine en douceur, se tourne vers où il va et s'incline dans les
  virages, et quand on le laisse il freine, se redresse et atterrit tout seul. Le rayon de lumière montre où il restera : il s'efface à pleine vitesse
  et revient en allant doucement, à l'arrêt et à l'atterrissage. Seulement sur les planètes jouables : pas
  dans le vaisseau-mère, le hangar ni pendant le tutoriel. L'endroit est enregistré par planète, même en plein vol ; les
  parties précédentes ne changent pas.
- De **Cornor923** (merci !, PR 60-63) :
  - **Contrats ESCorp** (ajout du portage ; dans l'original ils étaient gérés par le serveur et sont perdus) : bouton
    « Contrats (ESCorp) » de l'ordinateur de bord avec 3 contrats pour livrer des blocs contre des crédits (un contrat de base
    parmi les blocs triviaux de l'original et deux commandes). Le tableau est le même pour tous et change toutes les 30 minutes
    réelles ; les livraisons sont enregistrées avec la partie. Réglable dans `contracts.json` sans recompiler. Désactivé pendant
    le tutoriel. Les crédits de départ passent de 500 à 200, envoyés par l'ESCorp à la fin du tutoriel (0 pendant).
  - La lave fait exploser la bombe antique (changement du portage : l'original la cassait et la lâchait, comme l'eau le fait toujours).
  - Avec un bloc en main, il se pose devant les plantes, les modèles et les blocs partiels (impossible avant), et les herbes et
    stalactites sont écrasées en posant, comme dans l'original.
  - Depuis l'intérieur du vaisseau, le cadre d'une fenêtre ne se mélange plus avec un néon collé dehors (faces arrière cachées, comme l'original).
- Corrections de bugs trouvés par **Sekhmet** : poser un bloc au-dessus de la couche la plus haute ne le consomme plus sans le
  poser ; la tête dans une source de cascade ou dans des sables mouvants, on peut viser et creuser ce qui est devant, comme dans
  l'original ; les sables mouvants, la glace et le verre ne paraissent plus creux à côté d'une cascade (changement du port).

## v0.5 — pre-release
- Corrections de Cornor923 (merci !), intégrées depuis leurs PR 17-30 (changement du port) : pas de consommation d'oxygène sous
  l'eau en créatif ; la glace près de l'eau n'est plus découpée en triangles vue d'en dessous ; l'aide de la palette créative
  tient dans son panneau et aucun bloc n'est marqué à l'ouverture ; plus de bande sans eau sous un bloc sur la mer avec les
  vagues ; après la mort on reste dans le vaisseau (aussi en chargeant une partie sauvée à 0 de vie) ; pas de dégâts dans le
  hangar ; les échanges avec le robot ne sont plus perdus en sauvegardant dans le vaisseau-mère et le temps de jeu y est compté ;
  sur la carte, le vaisseau a les mêmes couleurs sur toutes les planètes, garde son cap à l'arrêt et est centré sur celui du hangar.
- De l'original, apporté par **Cornor923** (merci !, PR 31-51) :
  - la caméra et le HUD tremblent quand un bloc casse et à l'atterrissage ;
  - le turbo minier fonctionne (puissance 3 à moins de 15 blocs, avec son icône dans le HUD) ;
  - dans ton vaisseau, tu récupères de la vie peu à peu ;
  - la bombe antique explose quand on l'active (et fait sauter les bombes qu'elle atteint) ;
  - Maj+K fait un fondu blanc d'environ 3 secondes et te remet au vaisseau avec la vie et l'oxygène pleins ;
  - la vue baisse quand tu meurs, remonte avec Maj+K et le téléporteur, et plonge un peu quand tu prends un coup ;
  - sous l'eau, le champ de vision se resserre et le ciel prend la couleur du liquide, sans étoiles ;
  - le niveau de la mer baisse d'un bloc quand l'eau qui inonde les trous remplit une couche de la mer ;
  - des éclats du bloc jaillissent là où frappe le laser ;
  - le ciel étoilé de l'original sur les planètes, qui tourne quand tu marches ;
  - textures avec mipmaps : le paysage lointain ne scintille plus (changement du port : les plantes ne s'effacent pas au loin) ;
  - cadre de sélection visible, blocs lâchés à la taille de l'original, icônes et barre de chargement de la planète comme l'original ;
  - F2 enregistre une capture sans le HUD et F affiche ou cache les coordonnées et les FPS (cachés au départ) ;
  - le son de casse joue une fois par bloc lâché, chaînes comprises ;
  - la fenêtre de la cantine ne met plus le jeu en pause et se ferme quand tu t'éloignes ;
  - le rayon d'atterrissage suit le sol sous le vaisseau (creuser ou poser des blocs dessous ne le laisse plus flotter) ;
  - dans le hangar : pas de liquides ni de bombe, les supports fonctionnent (une porte ou un néon sans appui tombe) et on
    creuse plus vite, sans charges (changement du port).
- Encore de **Cornor923** (merci !, PR 52-59, changement du port sauf mention) :
  - **nouveau menu de démarrage** : Continuer ouvre la liste des parties (jouer, renommer, supprimer) ; Nouvelle partie demande
    le nom, la graine et le mode (Créatif : biome et taille ; Aventure : tutoriel oui/non) ;
  - **tutoriel guidé** (ajout du port) pour les nouvelles parties aventure, qui commencent dans l'espace avec l'inventaire vide,
    comme l'original ; on peut le passer depuis la pause ou l'ordinateur de bord ;
  - l'ordinateur de bord n'a plus le raccourci de test vers le vaisseau-mère ;
  - la flèche « < » des sélecteurs va au choix précédent ; la Cité morte a son nom et sa couleur sur la carte ;
  - en créatif, une forte chute ne secoue plus l'écran comme un coup ;
  - une porte ouverte du vaisseau ne compte plus comme un trou dans le hangar et les portes sont sauvées fermées, comme l'original ;
  - corrections perdues lors de l'intégration des PR 31-51 (icône du turbo avec le tremblement, aide des commandes de test, README).

## v0.4 — pre-release
- **Vie et oxygène**, comme l'original : les grosses chutes, la lave, l'eau acide, le charbon ardent et les herbes acides
  blessent ; sous l'eau l'oxygène s'épuise, puis tu te noies ; les sables mouvants noient aussi ; la plante et la boîte de
  soin soignent. Barres de vie et d'oxygène en bas (visibles seulement si elles ne sont pas pleines) et éclair rouge ou bleu.
  Quand tu meurs, tu reviens au vaisseau avec toute ta vie, sans rien perdre. Pas de dégâts en mode créatif.
- Options séparées en sections (Général, Commandes, Graphismes, Interface) : tout ne tenait plus sur un écran.
- Plantes et autres modèles : on vise ce qu'on voit (leurs feuilles, pas toute la case) ; avec plusieurs plantes ensemble, on casse facilement celle qu'on regarde (changement du port).
- **Vagues de l'eau**, celles de l'original ; on peut les désactiver dans les Options.
- Blocs partiels (plaques, fer, coffres…) : lumière par coin comme l'original.
- Menu : une seule petite planète de fond ; plus de saccades pendant sa génération.
- **L'eau s'écoule** (le `Process.hx` d'origine) : la mer remplit ce que tu creuses à côté d'elle jusqu'à son niveau ; les
  cascades et la lave tombent, s'étendent et disparaissent sans source ; l'herbe se couvre et se découvre ; les blocs
  accrochés et les détails cassent quand on retire leur support. Les cascades et l'eau que tu poses baissent à chaque pas,
  avec une surface inclinée (ajout du port).
- **Robot marchand sur la carte stellaire :** il voyage entre les systèmes du secteur ; clique dessus et il s'arrête pour
  t'attendre, et en t'amarrant tu entres dans son vaisseau (le vaisseau mère), avec la boutique. En sortant, tu reviens sur la carte. Sur la
  carte, son vaisseau a la forme du vaisseau mère vu d'en haut.
- **Décoller, c'est quitter la planète**, comme dans l'original : la planète est déchargée (ses changements sont enregistrés)
  et rien n'est dessiné derrière la carte. Pour revenir, tu atterris. Si tu sauvegardes ou fermes le jeu dans l'espace (ou dans
  le vaisseau du robot), « Continuer » te ramène sur la carte là où tu étais ; la liste des parties indique « Dans l'espace ».
- Carte stellaire : Échap (ou Start sur la manette) ouvre un menu de pause (Reprendre, Options, Menu principal).
- Les **flèches GPS** d'origine sur la carte : elles pointent vers les planètes visitées (et leurs systèmes) et vers le robot (en orange).
- Options : ombre du bloc que tu vas poser et nom du bloc visé (petit, en bas à droite) ; les deux peuvent être désactivés.
- Mode créatif : les quatre eaux (normale, sombre, acide et d'hiver) sont dans la palette.
- Corrections de **Cornor923** (merci !) : la roche mère (couche 0) est dessinée et on peut construire dessus ; le menu
  principal se colle aux bords des fenêtres larges ; le synthétiseur utilise d'abord les blocs de l'inventaire et garde la zone
  comme modèle (comme l'original) ; le jeu se lance en `galaxy55.exe`, avec son icône (Discord n'affiche plus « Half-Life ») ;
  l'eau et la glace sont dessinées dans le bon ordre ; on ne peut plus poser de bloc dans une source de cascade ni dans les
  sables mouvants ; les fonds de la boutique, du coffre, de la palette et de la carte couvrent toute la fenêtre ; textes
  centrés dans les boutons de la carte et sans chevaucher le bouton Fermer ; des noms pour beaucoup de blocs qui n'en avaient
  pas (variantes enneigées, charges, plantes, cristaux bonus).
- Le bloc tenu en main ne tremble plus en marchant.
- Corrections signalées par Sekhmet (merci !) : raccourcis clavier (Tab creuse et 1-0 sont les 10 cases), on peut poser des blocs
  sous l'eau, il ne neige plus sous un toit ni dans les grottes, la glace ne laisse plus de bloc en la cassant, ombre du bloc à
  poser, nom du bloc visé, et le congélateur gèle de nouveau l'eau et la lave proches.
- Linux : les zips utilisent `/` dans les chemins (ils extrayaient des fichiers avec `\`) ; étapes Linux de Sekhmet dans le `LEEME` du zip.
## v0.3.1 — pre-release
- Options : synchronisation verticale (VSync) et limite d'images par seconde (30, 60, 120, 144, 240 ou illimité).
- Corrections de **Cornor923** (merci !) : le voile des liquides et les fonds des menus couvrent les fenêtres plus larges
  que 16:9, plus de taches sombres à travers la glace, la tête ne rentre plus dans les kubes en tombant ou en flottant,
  `jugar.bat` utilise `hlw.exe` (sans console) s'il est présent, et un README en français.

## v0.3 — pre-release
- Hangar : refais ton vaisseau kube par kube, comme dans l'original ; on sort par le téléporteur pour l'enregistrer.
- Boutique : achète et vends des kubes contre des crédits, auprès du robot marchand.
- Son : les 12 effets de l'original (pas, saut, atterrissage, chute violente, jetpack, laser, casser et ramasser des kubes).
- Viseur fixe au centre de l'écran.
- Noms des kubes complets en espagnol, anglais et français (avant, ils sortaient en espagnol ou mélangés).
- Cantines : une pression les ouvre et maintenir le laser les casse (leur contenu tombe par terre). Dans ton vaisseau,
  l'ordinateur et les portes ne se cassent pas.
- Créatif : palette à la manette (R3), copier le kube visé (L3 ou clic du milieu) et deux nouveaux kubes, blindage jaune
  et noir, pour des bandes de danger.
- Vaisseau-mère : ciel d'espace profond (Voie lactée, nébuleuses, des milliers d'étoiles et des galaxies lointaines),
  places avec des bordures à bandes de danger et un éditeur (`editar_nodriza.bat`).
- Moins d'à-coups en cassant ou en posant des kubes, surtout dans le vaisseau-mère.
- Le rayon du téléporteur du vaisseau ne disparaît plus dans le brouillard de l'hiver.
- Corrections signalées par Sekhmet (merci !) : dans un liquide, l'écran et le brouillard prennent sa couleur, comme dans
  l'original (le sable mouvant ne paraît plus transparent) ; il ne neige plus sous l'eau ; l'eau a des faces latérales ;
  la glace immergée reste derrière l'eau ; textes de la carte stellaire traduits.
- Noms français originaux des biomes (Terres Rouges, Rocaille sombre, Sables arides), retrouvés par Sekhmet sur
  l'ancienne Twinpedia.
- Version DirectX en option (`haxe port\game_dx.hxml`, `jugar_dx.bat`), en plus de la version OpenGL.
- Vaisseau-mère : incassable, mieux éclairé, portes fermées, champs de force laser sur les hangars, 10 places marquées,
  ton vaisseau garé à la tienne (tu apparais dedans et son ordinateur te ramène), et une boutique avec un robot marchand
  animé dans le tunnel d'entrée.
- Manette : cantines, boutique et changement de case (LB/RB).
- Le jeu ne se fige plus quelques secondes au démarrage.
- `jugar.bat` fonctionne même si le PATH contient des dossiers avec des parenthèses.

## v0.2 — pre-release
- Carte stellaire avec les animations de l'original (entrée et sortie d'un système, hyperespace, flashs, attente du
  serveur), fond commun avec tourbillon ; les systèmes sont générés en arrière-plan, donc plus de blocage.
- Kube tenu en main et éclats en cassant, copiés de l'original.
- Cité morte au choix dans Nouvelle partie.
- Corrections : supprimer des parties, retirer la source de cascade du vaisseau, rotation des kubes lâchés, neige dans
  le vaisseau.
- Changements par rapport à l'original : le synthétiseur utilise les kubes de sa zone ; herbes et stalactites cassables ;
  courbure à 60 % ; les monticules de neige qui cachent une plante ressemblent à de la neige ; la caméra zoome sur la
  planète en y entrant.

## v0.1 — pre-release
Première version native publiée : menus et parties enregistrées, planètes identiques à celles de Flash,
creuser/poser/jetpack, mode créatif, vaisseau (téléporteur, portes, synthétiseur avec les recettes de l'original,
ordinateur), carte stellaire (secteur, systèmes, scan et atterrissage ; l'univers fait partie de la partie enregistrée)
et un paquet portable avec `jugar.bat`. Bugs connus : [`BUGS.md`](BUGS.md) (anglais).

L'ancienne version Flash a son propre historique dans [`docs/flash/CHANGELOG_flash.md`](docs/flash/CHANGELOG_flash.md) (espagnol).
