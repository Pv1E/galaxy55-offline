# Resumen del port de Galaxy 55 (leer esto primero)

> Notas técnicas para quien desarrolla. Para jugadores: [`README.md`](../README.md), errores en [`ERRORES.md`](../ERRORES.md), lista de tareas en [`PENDIENTES.md`](../PENDIENTES.md) (los tres se mantienen a la vez que esta lista).

## Qué estamos haciendo
Galaxy 55 (Motion Twin, 2012) era un juego de bloques en Flash. Este repo lo hacía funcionar sin servidor.
Flash está muerto, así que estamos **portándolo a una aplicación nativa de escritorio**: Haxe 4 + Heaps moderno + HashLink
(el mismo motor y lenguaje con el que se hizo el original, y con el que Motion Twin hizo Dead Cells).
Metas: menú de inicio con guardado y carga, fidelidad al original, y a futuro Steam y multijugador.
Desde el 2026-10-14 la versión nativa es la oficial: está en `main` (la rama `port-hashlink`, que era una copia, se borró el 2026-11-12). La versión Flash sigue intacta en la
etiqueta `flash-version` y la rama `flash`, con sus SWF y archivos de compilación. Desde el 2026-10-26 esos archivos (`client*.hxml`,
`build.*`, `release/`, `libs/heaps`, `libs/format_old`) ya no están en `main`: el port no los usa (usa el Heaps actual). El README avisa de las dos versiones y de los errores conocidos.

## Cómo lo hacemos
- **Reutilizar, no reescribir:** los generadores de planetas originales (`src/G55/fla/client/src/gen`) se compilan tal cual.
  Una capa `port/shim/` imita `flash.Memory`, `Vector`, `ByteArray`. Los cambios al código original son mínimos y con `#if flash`.
- **Verificación contra Flash:** el mismo programa se compila a SWF y a HashLink y se comparan mundos
  (hash Adler-32 + agua + recuento de bloques). Los 4 mundos de referencia son idénticos.
- **Render y juego nuevos** en `port/game/` (Heaps moderno): mallado por chunks 16x16, cielo y niebla con los colores
  originales de cada bioma, jugador con la física del original (`Hero.doMove`), casco, jetpack, menús, guardado.
- **Pruebas automáticas:** `galaxy55.hl --shot=<png> --screen=main|new|load|options|pause|game|jet|phys` genera capturas
  o números sin molestar (ventana fuera de pantalla); se leen los PNG para comprobar la interfaz.

## Estado actual (todo funciona y está probado, salvo lo marcado)
- Menú: Continuar (lista de partidas con miniatura que se desplaza: jugar, renombrar, borrar), Nueva partida (nombre, semilla, modo; en
  creativo bioma y tamaño, en aventura tutorial sí/no), Opciones, Salir. es/en/fr.
  Ratón, teclado y mando. Fondo = el juego visto desde dentro, recorriendo varios biomas con fundido.
- Partidas en `%APPDATA%\Galaxy55\` (miniatura incluida, autoguardado, F5). Captura con F2 en `screenshots\` (`GalaxyApp.takeScreen`,
  como `Render.takeScreenShot`: sin HUD, casco, caja de selección ni bloque en la mano). Opciones: idioma, sensibilidad, FOV, volumen,
  pantalla completa, invertir eje vertical, A/D girar (original) o desplazar.
- Jugador: caminar, X despacio, saltar, jetpack con combustible, colisiones, casco (H), barra de combustible. Sin correr ni vuelo.
- Biomas jugables: Otoño, Luna, Marte, Cumbres nevadas (con nieve, añadido nuestro), Bosque ácido.
- Mundo: da la vuelta como el original (toroide, copias vecinas hasta 180 bloques); luz como `Builder.relight` (sol por bioma, cuevas, `BFLight`, suavizado por vértice); modelos de bloque (`Models.hx`, copia de `initModels`), bloques parciales y extendidos; hielo/cristal con alfa.
- Planeta redondo: `curve = 2/tamaño` como `AbstractGame`; el shader (`Sky.FogShader.vertex`) baja cada vértice `(dx²+dy²)·curve` respecto a la cámara. Solo visual: física y selección no lo usan (el original corrige la selección con la curva, pendiente al hacer romper/colocar: `Render.pick`).
- Excavar y colocar (copia de `Game.checkAction/blockBreak`, `Level`, `Dummy`, `Inventory`): rayo del centro con la curva (`GameView.pick`), tiempo de rotura `requiredPower*40/miningPower` por tmod, cargas rápidas (`quickBreaks`), sueltos con probabilidad (`BFDropChance`), reglas de ancla/imán al colocar. Barra de inventario arriba al centro (`InvBar`, casillas de 40 px cada 44, la 0 es el excavador, cargas a la izquierda, icono 3D con `IconMesh.Icons`). Efectos del original en `Fx`: caja naranja, cubo que tiembla al excavar, cubo con la casilla (51,0) si no se puede romper, rayo con 4 texturas según la carga. Cambios de terreno e inventario van en el guardado (`SaveInfo.inv/edits`). Luz y malla se rehacen por zona (`World.setBlock/flush/relightRegion`). Teclas: clic/E/Mayús, 1-0 y rueda, Tab, R.
- Nave (parte 1; `Ship.hx`, `ShipData.hx`, `World` con `ship`): la partida nueva empieza dentro de la nave (DUCK-01, 17x17x12), un volumen en z>=130 sobre el punto de aterrizaje (`World.startPlace` = `Level.getStartPlace`, fijo por semilla). Teletransportador (BShipEntry) y haz de luz del aterrizaje con las condiciones de `ShipLogic.update` y fundido blanco (1,5); Mayús+K vuelve a la nave. El ordenador de a bordo abre su menú (despegar/hangar/comerciar aún no disponibles); las puertas (`BFToggle`, modelos de `door.md`) se abren y cierran. El casco no se puede apuntar, salvo las **zonas de sintetizador** (`ShipData.CraftArea`, hueco libre sobre las losas `BCrafter`, aquí 2x2 con 2 de alto): ahí se coloca sin apoyo y se excava x4 sin cargas (`ShipLogic.checkSelect`). Los cambios en la nave y las puertas abiertas se guardan (`SaveInfo.shipEdits`). Pruebas: `--tele`, `--door`, `--computer`, `--listnear`.
- Modo creativo (añadido nuestro, se elige en Nueva partida y se guarda en `SaveInfo.creative`): bloques sin gastar, rotura instantánea (0,25 s entre bloques), sin sueltos, jetpack infinito, y paleta con los 146 bloques de la tienda del original (tecla I, `Palette.hx`, clic = poner en la casilla elegida, rueda = página). Prueba: `--creative`, `--screen=palette`.
- Pruebas: `--screen=mine|place|cont [--n=frames --slot=N --at=x,y,yaw,pitch --deny --save]`, `port/savetest.hxml`.
- Falta del original (inventario de bloques: 213; ~85 eran modelos, ya dibujados): puertas de nave (`door.md` binario), vida/daño/curación/oxígeno/lava, bloques activables y contenedores, líquidos que fluyen, romper/colocar, y los modos nave, hangar y mapa de exploración (`fla/explore`).
- No probado en ventana real por mí: ratón/teclado/mando en vivo, ni el movimiento de la nieve (solo capturas y números).
- Pilotar la nave (2026-10-26, añadido del port, rama `pilotar-nave`): botón "Pilotar la nave" del ordenador de a bordo (solo si
  `GameView.canPilot`: planeta jugable, sin nave nodriza, hangar, tutorial ni fundido). `Ship.slide` mueve el volumen de la nave
  (`fx/fy` con decimales, `World.shipDX/shipDY` redondeados) a la misma altura (z 130: por debajo chocaría con el planeta);
  `Ship.land` la deja en celda entera con el punto de aterrizaje dentro del planeta (el planeta da la vuelta). El jugador y los
  sueltos de la nave (`Drops.shiftShip`) van con ella; mientras se pilota no hay física del jugador ni de los sueltos. Cámara
  detrás y arriba (`GameView.pilotCamera`, apunta compensando la curva de `Sky.FogShader`) y niebla más suave
  (`Sky.setPilotFog`); el haz marca dónde quedará. Se guarda en `SaveInfo.shipAt` y `UniPlanet.shipAt` (opcionales: sin ellos,
  el sitio de siempre); a mitad de vuelo se guarda el sitio en que aterrizaría con el jugador movido lo mismo. E/Esc/B/Start
  la dejan. Textos `computer.pilot` y `hud.pilot`. Guiones `pilotar`, `pilotar_casos`, `pilotar_camara`, `pilotar_tuto`,
  `pilotar_sintetizador`, `pilotar_vuelo`, `pilotar_lados`. Los hashes de los mundos no cambian.
  Segunda vuelta (tras probarlo Pvie: "no gira hacia la dirección" y "demasiado tosco"): velocidad con inercia
  (`GameView.pilotStep`: aceleración 1.8/s, frenado 3.5/s al dejarla, máximo 18 bloques/s), rumbo hacia donde va con inclinación
  en las curvas (`Ship.setPose`, solo la imagen: gira `world.root` sobre la columna de la entrada, así el haz sigue debajo del
  teletransportador; morro hacia +x, como lo dibuja el mapa). Al dejarla (E/Esc/B/Start, `stopPiloting`) frena, vuelve al rumbo
  0 y se centra en su celda; luego `finishPiloting` aterriza. Los sueltos de la nave se ocultan en vuelo (`Drops.setShipVisible`).
  Arreglo: al aterrizar el jugador está sobre el teletransportador y bajaba solo al planeta; ahora `enteringShip = -1` como en
  `gotoShip`. Órdenes nuevas: `pilotkeys`, `pilotland`.
  Tercera vuelta (Pvie: el haz molesta en vuelo, pero hace falta para saber dónde aterriza): el haz se desvanece con la velocidad
  (`GameView.pilotBeam`, `Ship.setBeamFade`: entero hasta 3 bloques/s, nada desde 9, entero al aterrizar).
- PR 60-63 de Cornor923 (fusionados 2026-11-02):
  - 60, contratos de la ESCorp (añadido del port): `Contracts.hx` (tablero sorteado con el número del periodo UTC como semilla,
    1 contrato de base de `Data.BASIC_BLOCKS` + 2 encargos, recompensa 1,5x el mejor precio de venta del robot + cargas),
    `ContractPanel.hx`, datos en `src/G55/fla/client/gfx/contracts.json` (copiado por `package.ps1`), `SaveInfo.contracts`
    opcional. Botón del ordenador de a bordo desactivado en el tutorial. `Market.START_CREDITS` 500 -> 200, entregados en
    `Tutorial.finish`. `showToast` acepta duración (aviso de la ESCorp 7 s). Guiones `contrats`, `contrats_tuto`, `contrats_json`.
  - 61, la lava hace explotar la bomba antigua (cambio del port): `WorldProcess.flowBreak` -> `GameView.lavaBomb` (a `bombQueue`;
    en hangar y nodriza se rompe). El agua la sigue soltando como el original. Guion `bomb_liquids`.
  - 62, poner delante de modelos y bloques parciales (como `Render.pick` del original): `GameView.pick` toma la celda por la que
    llega el rayo; con bloque en la mano se ignoran los que `Block.canOverride` permite pisar; `place` usa `canOverride`. Guion `place_front`.
  - 63, pasada opaca de `BTAlpha` (marco del cristal) con `culling = Back` como el original (`World.hx`). Guion `ventana_neon`.
- Fallos de Sekhmet (2026-11-02): `GameView.pick` no apunta con un bloque en la mano si la celda donde iría está en z >= 127
  (`Game.update` del original: `select.z >= ZSIZE - 1`) y `place` no gasta el bloque fuera de 1..126; la celda de la cámara no
  cuenta al apuntar (`Render.pick` empieza el rayo en su borde): con la cabeza en una fuente de cascada se apunta lo de delante;
  `World.openAlphaNear` (cambio del port): las caras de un `BTAlpha` que no es cascada se dibujan contra la cascada, que aquí baja
  de altura y dejaba ver a través de la arena movediza. Guiones `altura_max`, `fuente_excavar`, `cascada_arena`. La nave que
  cambia de sitio (ERRORES #15): ya arreglado en 167cc91 (v0.5, `World.shipPlace` antes de `applySaved`). Comprobado con
  `nave_sitio`: con el código actual la nave sigue en 124,21 tras cavar, recargar y guardar dentro; quitando esa línea salta a
  74,110 y se queda allí, como contó Sekhmet. Pasa con partidas de la v0.4 o anteriores.
- PR 64-78 de Cornor923 (2026-11-04): volumen (`Snd.applyVolume`), poner sobre hierba alta (`PortRules.placeOver`,
  `GameView.canPlace`, que ahora tiene la guarda de 1..126), cámara bajo el techo (`CAMERA_GAP`), sueltos quietos, hierbas que
  se sueltan a sí mismas, nieve solo en BIWinterPeaks a cielo abierto, niebla por distancia (`Sky.FogShader`), ordenador sin
  pausa, robot en el salto del mapa, vigilante de HashLink pausado al construir el mapa, textos del ordenador, luz por cara
  junto a un neón, `World.openCascade` (cascada contra cristal), `Ship.updateWrap` y licencias (`Licenses.hx`, añadido del
  port). Añadido al fusionar: la pantalla `licenses` deja correr el juego como `computer` (guion `licencias_vida`).
- PR 79-86 de Cornor923 (2026-11-05): editor de kubes (`KubeEditor.hx`, `KubeData.hx`, pantalla `kubes` del menú de inicio,
  añadido del port; guarda `.kube` en `Settings.dir()/kubes`), ventana creada ya a W x H con título (`hxd.System.createWindow`
  en `main`), corte de alfa de los trozos 0.03 (`Parts`, cambio del port), flecha del tutorial (`Explorer.tutoTarget` con
  setter), `Tutorial.craftAllowed` en `Ship.checkCraft`, pausa tras poner anulada al soltar (`GameView`, cambio del port),
  ordenador del sintetizador con bloque en la mano y clic derecho (`GameView.synthAimed`, cambio del port) y puntero al centro
  en ordenador y pausa (`GalaxyApp.centerMouse`, `Screen.holdHover`). Arreglado al fusionar: `print mouse` (PR 86) usaba
  `sdl.Sdl` sin guarda y el build DirectX no compilaba; ahora va en `#if hlsdl`. Después: la ayuda del editor (`kube.help`)
  se acorta en ES y FR para que quepa en una línea.
- Revisión posterior (2026-11-05): `World.cornerLight` (cambio del port) da a las esquinas de las caras de arriba la luz más
  alta alrededor de un bloque parcial (BTReduced) vecino en vez de 0: el suelo entre cuatro lingotes salía negro. Solo caras
  de arriba; comparado píxel a píxel con el build anterior en luz_parcial, luz_neon, ventana_neon, snow_cover, hangar, mother,
  homebay, zones y sintetizador_mano (solo cambia ese suelo). `GalaxyApp.TEST_RUN`: con --script/--shot no se captura el ratón
  ni se mueve el cursor del sistema (Heaps lo llevaba a la ventana de prueba al soltar la captura). `KubeData.slug` añade
  "-kube" a los nombres de dispositivo de Windows (con, aux, nul, prn, com1-9, lpt1-9).
  Con TEST_RUN la ventana además se crea fuera de la pantalla (-10000,-10000): devrun la pedía minimizada, pero SDL la mostraba
  en el centro del escritorio (pasaba ya antes de estos PR); las capturas salen igual.
- Arena movediza (2026-11-05, Cornor923). **A propósito, se quedan como el original** (no "arreglarlo"): el daño dentro
  (`Hero.doMove`: con los ojos dentro, 1 de cada 20 pasos de física, `hit(dt * 5)`, unos 6-8 por segundo) y que mirando abajo
  desde dentro no se apunte nada (`Render.pick` para en la arena y `Game.update` no deja apuntar a la celda de los pies ni a la
  de encima; el original tampoco apuntaba nada mientras se estaba aturdido). Cambio del port en la caída: el original solo
  frenaba con `dt *= 0.3`; la gravedad seguía creciendo y el daño llegaba al final, el de toda la caída. Ahora tocar la arena
  cayendo es como aterrizar (`GameView.fallImpact`, el mismo golpe que en el suelo) y la gravedad vuelve a 0; al salir por
  debajo se sigue a la velocidad que se veía dentro (`SAND_SLOW`, `inSand`), así que la caída se cuenta desde la salida.
  Desde z=76 sobre una losa de 2 y 6 de aire: al tocarla 67.8 (11 sobre roca: 69.9), abajo 63.6 (original: 100 al tocarla,
  47.0 abajo). Desde z=75 sobre un pozo de 3: 32.0 al tocarlo, 22.9 en el fondo por la arena (original: 46.4 en el fondo).
  Guion `arena_movediza`.
- "Pilotar la nave" fuera del planeta principal (2026-11-05, Cornor923): en aventura el ordenador de a bordo ya no lo ofrece
  (`GalaxyApp.pilotOffered`: `canPilot` y `pilotLicensed`) en vez de sacarlo y avisar al pulsarlo (se quita el texto
  `license.pilotmain`); en creativo, en todos. El menú guardado se rehace al volver de las licencias si ha cambiado
  (`showComputer`). Guiones `licencias` y `licencias_creativo`.
- PR 87-94 de Cornor923 (2026-11-05; el 88 y el 91 tienen su entrada arriba):
  - 87: en francés la ayuda del editor de kubes (`kube.help`) vuelve a decir "enregistrer" para Ctrl+S.
  - 89: `Tutorial.takeoff()` (desde `GalaxyApp.buildExplorer`, tras `space.takeoff()`) pone `doneTime = 0`: las
    felicitaciones y el aviso del planeta principal ya no se quedan parados en el mapa ni vuelven en el planeta siguiente.
    `DONE_TIME` 16 -> 12 s, `MAIN_TIME` igual. Guion `tuto_despegue` (a 30 fps: los avisos cuentan tiempo real).
  - 90, cometas (añadido del port): `Comets.hx`: franjas de 2 h de hora real (`Licenses.now`) desplazadas por sistema y una
    tirada fija (semilla del sector, sistema y franja) con 1 de 6; nada se guarda por cometa. Id `sistema * 10 + 9`, fuera de
    `ExpSystem.planets` (ni el sector ni las licencias lo cuentan); `UniInfo.comets` guarda los visitados y `SaveInfo.comet`
    el tiempo que queda. `CometGenerator.hx` (`BICometCinder` al final de `BiomeKind`, proba 0 en `DataGen`): mundo de 96
    (múltiplo de 16 por los chunks; la nave sigue en 128 y aterriza a 12 o más del borde). Amarre según `Hangar.speedOf`
    (`Hangar.check` lee los bloques por función): 1:30 a 0,2 PC/s o menos, 15:00 como mucho. `GameView.updateComet`: cuenta
    atrás solo abajo, vuelta de emergencia como Mayús+K, teletransportador en rojo. `Explorer.cometStart`: al despegar la nave
    sale donde estaba el cometa. Escanearlo no gasta licencia; nunca es principal ni se pilota. Guiones `cometa`,
    `cometa_terreno`.
  - 92, Base de datos ESCorp (añadido del port): `Kubindex.hx` (`SaveInfo.kub`: vistos, recuperados, estadísticas, planetas,
    cometas, recetas fabricadas, anomalías y nuevos; por nombre de constructor de `BlockKind`), `KubData.hx` (categorías y
    sitios, en `res/kubindex.json`, que copia `package.ps1`), `DatabasePanel` y las vistas `KubBlocksView`, `KubPlanetsView`,
    `KubRecipesView`, `KubDetail`, `KubCell`, `KubScroll`, `KubNotify`, `KubText`. `DetailsGenerator.placed` /
    `World.anomalies()` para saber qué anomalía se cruza. En creativo todo se sabe, nada se cuenta y no salen los contadores
    (`Kubindex.full`). En el tutorial se abre desde el paso DATABASE (`Tutorial.databaseAllowed`, `databaseOpened`).
    Sin parón al abrirla (antes 3 a 4,7 s con todo sabido): el contorno de los iconos se hace en la GPU (`IconAlphaSum`,
    `IconOutline`, la misma aritmética entera que `BitmapData.glowCommon`: 431 de 436 iconos idénticos, los 5 de lava a
    1/255), sin leer de vuelta; los iconos grandes se hacen unos pocos por imagen (`Icons.pump`; los de reserva, `Icons.warm`,
    en la pantalla de carga, con sus tres shaders compilados uno por imagen); las pestañas se guardan mientras está abierta
    (`Kubindex.version`) y `KubScroll` no dibuja lo que no se ve. Toda la interfaz dibuja los bloques con `Icons.bitmap`
    (Base de datos, barra del inventario, paleta, cofre, tienda, contratos, editor de kubes), no hay otra manera: el mismo
    icono de 256 px con mipmaps, liso a cualquier tamaño de ventana y con los translúcidos bien hechos. Marca de nuevo:
    `mush_recent.png` (`img/icons/ui/recent.png` de Mush, WebGamesArchives de Motion Twin, CC BY-NC-SA 4.0, en `NOTICE`;
    dentro del .hl con `-resource`). Guiones `kubindex`, `kubindex_guardar`, `kubindex_cometa`, `kubindex_anomalias`,
    `kubindex_tuto`, `iconos_lisos`.
  - 93, sin parones: los buffers de cada chunk se crean al construirlo (`World.emitMesh`) y no todos en la primera imagen
    (primera imagen del menú ~740 -> ~110 ms); `ChunkPrim` guarda solo el buffer de floats y sus límites (el GC ya no recorre
    millones de objetos); `bgComputeAlt` guarda la altura de cada columna para sus 11 caminos (110-170 -> ~15 ms); la nave del
    aterrizaje se construye en la pantalla de carga (`Ship.prepare`, imagen de llegada ~550-700 -> ~90 ms); los pasos largos del
    generador se reparten (`Generator.jobs`, mismo orden; las versiones de una vez se quedan para Marte; mismos Adler-32 en
    `port/headless`); la luz por partes (`World.lightTask`; `--lighttime` da su suma, igual antes y después); la nodriza por
    pasos (`GalaxyApp.loadSteps`, `World.placeCells`, `SpaceSky.build` como tarea, mismas caras píxel a píxel): 440-880 ms en
    cada visita y ~6 s la primera -> 90-97 ms, 163 ms la primera.
  - 94 (cambios del port): `GameView.breakBlock` suelta siempre en las zonas de sintetizador y en el hangar
    (`GameView.inCraftZone`, la que ya usaba `mine()`); `Drops.unbury` saca por un lado (el más cercano al jugador) un suelto
    enterrado con otro bloque sólido encima; sin lado libre, en la nave va al jugador. Guiones `recuperar_zona`, `suelto_enterrado`.
- PR 96-112 de Cornor923 (2026-11-06 a 2026-11-11):
  - 96: `Icons.bitmap` es la única manera de dibujar un bloque en la interfaz (ver el 92 arriba); `Icons.get` y su caché de
    90 px ya no existen. Los iconos que faltan se hacen unos pocos por imagen (`Icons.pump`, 8 ms con la Base de datos o la
    paleta abiertas); la barra del inventario hace al momento el que le falta. Guion `iconos_lisos`.
  - 97 (añadido del port): los 77 kubes de Kube como `BKube*` después de `BMother*` (`client2/blocks.ods`). Texturas de
    `client/gfx.swf` a 32x32 en las filas 40 y 41 de `texture.png` (caras laterales en espejo, como pide el atlas para los
    cubos); opacos, calados (`BTTransp`) o translúcidos (`BTAlpha` con `BFAlpha`); luz en la lava y las gemas, salto
    (`BFJump 0.6`) en el Muelle. Nombres franceses de `client2/client.xml`, inglés y español en `BlockNames` (los que se
    llamarían como un bloque de Galaxy 55 llevan otro nombre: compartirían su ficha). Un `.kube` por bloque en `port/kubes`.
    Con ellos hay más de 255 tipos y la celda guardaba su id local en un byte: `World.hasRoom` no ponía (ni gastaba) el que ya no
    cabía en ese mundo (hasta el PR 116, ver abajo). `BFScroll(velocidad)`: el agua (6 px/s) y la lava (3,5 px/s) de Kube bajan por su casilla en el shader
    (`World.TileScroll`, 4 pasos de 2 px por segundo), en mallas propias con el atlas sin mipmaps. Licencia en `NOTICE`.
    Guion `kube_blocks`.
  - 98: `Market.wares` se salta los `BKube*` (`KubeData.isKube`, por el prefijo del constructor). Guion `kubes_tienda`.
  - 99: `game_dx.hxml` incluye `mush_recent.png` con `-resource`, como `game.hxml`; sin él, la versión DirectX se cerraba
    ("Resource not found") al abrir la Base de datos con algo nuevo. Guion `kubindex_nuevo`.
  - 100: `CraftRule` con una segunda salida opcional (`extra`, `extraCount`) y `Data.craftOutputs` para el sintetizador y la
    Base de datos; recetas con más rendimiento. Bloques nuevos al final de `BlockKind` (los números guardados no se mueven):
    `BRockColumn`, `BHardRockWallSquare`, `BAcidWallSquare` y `BWinterWallSquare` (fila 42 de `texture.png`); receta 62
    (cantina, 8 de hierro), 63 y 64; la 57 pide 2 `BMoonLightDead`. La cantina sale en la paleta. Guion `recetas_cantidades`.
  - 101: orden de la Base de datos: por planeta (`KubData.PLANETS`, compartido con la pestaña Espacio), recetas por
    `recipeOrder` de `kubindex.json`, los fabricados en el orden de sus recetas. `print kuborder`. Guion `kub_orden`.
  - 102: "Conteneur ESCorp" en `BlockNames.FR_EXTRA` y en `LISEZMOI`.
  - 103 (cambio del port): `Market.PRICES`, `NOT_SOLD` (solo los compra), `NOT_TRADED` (ni los vende ni los compra),
    `SPECIAL_TRADED` (motor espacial y cantina, especiales pero a la venta) y `SHELF_MOVES` (orden del estante). `print shelf`.
  - 104 (cambio del port, WCAG 2.3.1): el fundido de la bomba se alarga desde su opacidad y su color actuales y solo vuelve a
    subir si ha pasado 1 s, con el color más rojo (como mucho 1 destello por segundo, 2 en un segundo cualquiera); sin el
    parpadeo aleatorio. El fundido de muerte conserva `lock`, `dz` y `done`. `fadelog on|off`. Guion `bomb_flash`.
  - 105: `UnknownBlocks.hx`: al jugar una partida con bloques desconocidos se pregunta; con Sí se copia (json y miniatura) a
    `saves/backups`, sus celdas pasan a aire, se vacían esas casillas del inventario y de las cantinas, se quitan sus precios
    del robot, se guarda y se carga con un mensaje. `savecopy`, `unknownsave`, `print unknown`. Guion `bloques_desconocidos`.
  - 106: los contratos en curso se guardan por nombre de constructor de `BlockKind`, con copia de cantidad y recompensa por si
    cambia `contracts.json`; las partidas antiguas cargan. `contracts ...`, `print contracts`. Guion `contrats_parciales`.
  - 107 (añadido del port): anomalía invisible en `DetailsGenerator`, generada la última con su propio generador aleatorio
    (los planetas sin ella son idénticos byte a byte): 8 `BKubeChest` dentro de una capa de `BKubeInvisible` (4x4x4). Solo
    el kube invisible se dibuja como el cielo (`Sky`); a través de `BShipGlassBlack` o `BBlackIce`, con pasadas de stencil
    en la de alfa, antes del agua. Anomalía "invisible" en `kubindex.json`. Guion `anomalia_invisible` (semilla 30: 112,2,51
    a 115,5,54).
  - 108 (añadido del port): `CraftRule.random` y `Data.craftRoll`: el Cofre de Kube da una de las cuatro gemas; en el
    sintetizador se ve `BKubeMystery` (casillas [62,41] y [63,41]), sin precio y oculto en `kubindex.json`. `KubStat.r`
    cuenta lo que dio el cofre (se guarda). Recetas de Kube al final (`recipeOrder` "kube"). `print roll N`. Guion `cofre_kube`.
  - 109 (añadido del port): `BShipGlassRed`, `BShipGlassBlue`, `BShipGlassGreen` y `BShipGlassPink` al final de `BlockKind`;
    texturas pintadas al cargar (`Atlas.gemGlassTiles`, casillas [54,61] a [57,61]) desde el vidrio blindado oscuro, con el
    vidrio del color de la gema y un 25 % más transparente; `texture.png` no cambia. Recetas 71 a 74. Guion `vitres_gemmes`.
  - 110: los iconos de reserva de la Base de datos (`Icons.pump`) solo se hacen en la pantalla de carga, que los espera (30 ms
    por imagen en vez de 3 con el mundo listo): ya no hay renders fuera de pantalla con `glGenerateMipmap` al empezar a jugar,
    la causa probable del parpadeo del vídeo de Pvie (2026-11-09). Sin confirmar en un PC afectado. `gpu.txt` en la carpeta
    de datos. `print icons`. Guion `iconos_carga`.
  - 111: vista previa del editor de kubes en mosaico de 1x1, 2x2 o 3x3 (caras entre vecinos quitadas como en
    `World.buildChunk`), zoom con la rueda (50 % a 600 %) y con + y - del teclado numérico; arrastrar gira hacia donde va el
    ratón. Guion `kube_mosaique`.
  - 112: la vista previa usa las tres pasadas de `World.emitMesh` para `BTAlpha`, con las caras de detrás quitadas. Guion
    `kube_translucide`.
- PR 116-119 de Cornor923 (2026-11-12):
  - 116 (cambio del port): `World.cells` guarda el id local de cada celda en dos bytes (`cell(p)` / `setCell(p, id)`, con
    `getUInt16` / `setUInt16`); el generador sigue escribiendo un byte y `World.wideCells` lo ensancha una vez al cargar.
    Quitados `World.hasRoom` y su comprobación en `GameView.canPlace`: hasta 65 535 tipos. Los guardados no cambian (ya
    usaban 16 bits). La malla del mundo ocupa el doble de memoria. `print ids`. Guion `mas_de_255`.
  - 117 (añadido del port): opción `Settings.selectBox` (Opciones > Interfaz > Marco de selección) que quita el marco de
    `Fx` sobre el bloque apuntado y la celda donde se pone; el cubo que parpadea en un bloque irrompible se queda.
  - 118 (añadido del port): teclas configurables. Tabla central `Keys.hx` (28 acciones, hasta 4 teclas o botones cada una,
    con Mayús/Ctrl/Alt), pantalla `KeysScreen.hx` (Opciones > Controles > Personalizar teclas), conflictos en rojo y botón
    para restablecer; en `settings.json` (`keys`) solo las que cambian. `Keys.fill` pone las teclas elegidas en las ayudas y
    el tutorial. Fijas: Esc, las teclas de menús y paneles, la rueda y el mando. Guiones `teclas`, `teclas_guardadas`,
    `teclas_paleta`.
  - 119: el kube invisible (y la niebla de Kube) suelto y en la mano se dibujan con mezcla y sus 6 caras
    (`IconMesh.seeThrough`), porque `killAlpha 0.5` descartaba todos sus texeles. Guion `kube_invisible_suelto`.
- PR 126-129 y 140-148 de Cornor923 (2026-11-13 a 2026-11-22):
  - 126: cascada invisible y luego negra con una Intel HD 4600 (Mesa 25.2, crocus). `World.AlphaCut` (umbral como parámetro:
    0.9, 0.25 y 0 en la pasada de color) sustituye a `killAlpha` (constante de hxsl) en las tres pasadas de `BTAlpha` y en la
    vista previa del editor: un solo programa GLSL, así que la misma profundidad en cualquier controlador. `World.keepColor`
    (mezcla `Zero, One`) sustituye a `setColorMask(false x4)` en la pasada de profundidad, en la marca de stencil del vidrio
    que revela el kube invisible y en la vista previa. Guion `cascada_negra`. En el PC afectado no bastó (ver 128).
  - 127 (añadido del port): `GalaxyApp.VERSION` (el menú se hace con ella), `SaveInfo.createdWith` (`SaveData.create`) y
    `savedWith` (`SaveData.write`, con la fecha); la lista de partidas los muestra abajo a la derecha (`save.version`,
    `save.versions`). Los dos campos son opcionales. Guion `version_partidas`.
  - 128: las estrellas (`StarShader`) y el cielo que pinta el kube invisible (`InvisibleSkyShader`) leen una textura 2D RGBA
    con `faceUV` (la cara por el eje mayor) en vez de un cube map (`SamplerCube` R8, el único del juego): con el controlador
    crocus salía mal lo que se dibujaba justo después (cascadas, gemas, vidrio, menú principal). Mismas estrellas. Comprobado
    por el jugador del PC afectado. Guiones `estrellas`, `anomalia_invisible` y `cielo_liquido`.
  - 129 (añadido del port): `EditorKubes.hx` pone los `.kube` de la carpeta `kubes` en las partidas creativas. Tipo nuevo
    `BKubeEditor` al final de `BlockKind`; cada kube cargado añade 4 bloques al final de `Block.all` al arrancar (sus índices
    nunca se guardan) y sus caras van a casillas libres del atlas (`Atlas.updateTiles`, con sus mipmaps). El guardado los lleva
    por nombre de archivo en `editorKubes`, con aire y casillas vacías en los campos de siempre (`EditorKubes.encode`). Como
    mucho 128 por partida; el hangar los rechaza. Guion `kubes_editeur_monde`.
  - 140 (cambio del port): en `GameView.doMove`, la sonda de pared a la altura de los pies ya no empuja si `canStepOn` dice
    que el obstáculo acaba como mucho `STEP_UP` (0,5) por encima de los pies, con sitio para el cuerpo y la cabeza; `viewZ`
    baja lo que sube el jugador y `updateViewZ` lo devuelve a 1,5. Guion `escalon`.
  - 141 (añadido del port): `BFOnWall(turn)` (`Block.wall`, `Block.onWall`): un cuadro son 4 bloques seguidos, uno por pared,
    y se pone el de la cara que toca el rayo (`GameView.placedBlock`). Modelo `Painting.hx` (por `Models.of`), choque solo con
    su placa (`World.collidePoint`), se rompe con su pared (`WorldProcess.onSet`). Forma `painting` en el editor (`KubeData`,
    tres modelos). Los 16 cuadros de CroqueMotel (`BKubePainting*`, `BKubePortrait*` y sus `Turn1..3`) van al final de
    `BlockKind`, después de `BKubeEditor`, en la fila 43 de `texture.png`; sus `.kube` en `port/kubes` y el crédito en
    `NOTICE`. Guion `tableaux`.
  - 142: `KubeData.line()` recibe el precio y `dataGen()` pone `null` a las variantes de puerta (Y, Open, YOpen) y de plano
    (Y). Guion `kube_variantes_prix`.
  - 143 (añadido del port): `Generator.VERSION` (0 = el generador de hoy) y `Generator.version`; las líneas de anomalías de
    `addDetails` y `addCaveDetails` pueden llevar `since` / `until` y `DetailsGenerator.forVersion` las filtra (misma lista y
    mismas tiradas para una versión antigua). `SaveInfo.genVersion` y `UniPlanet.genVersion` guardan la versión de la primera
    visita (sin campo = 0). `port/headless/gen_ref.txt`: 17 planetas de referencia. Guion `version_generador`.
  - 144: el `Explorer` arranca oculto y un solo hilo prepara los marcos de la nave (`Ship.finishFrame`), el fondo común, el del
    sector y el sistema de la nave, ya en píxeles de textura; la pantalla de carga sigue su barra y `Explorer.prepare` sube
    las texturas. Un hilo por fondo tardaba más (se pelean por el GC de HashLink). Sin la parada de 9-12 s (`--frametime=50`);
    entrar en un sistema, ~130 ms (antes ~200). Mismo dibujo, píxel a píxel (`explore` y `cometa` con `--rngseed=1`).
  - 147: `deathdrop.option` en francés pasa a « Dépôt de l'équipement à la mort ».
  - 145: `GalaxyApp.finishLoading` ya no imprime `World.debugStats()` en cada `--script` / `--shot`: contaba todas las celdas
    dentro del fotograma que acaba la carga (0,4-1,2 s en tamaño 3). Solo con `--blockcount`. Guion `primer_fotograma`.
  - 146 (cambio del port, seis pasos que salen juntos):
    - Herramientas: `port/dev/runall.ps1` pasa todos los guiones con datos nuevos, limpia la salida, apunta las líneas
      inestables y compara con una referencia (texto, HTML y hojas); `devrun.ps1 -OutFile -Shots`; GenMain `--profile`,
      `--steps`, `--compare` y `--census`; `--loadtime`; órdenes `find` y `bench`.
    - Guiones que buscan lo generado (`find ship`, `find anomaly`, `find shore`, `tuto spot`) en vez de coordenadas fijas.
    - Generación más rápida con los mismos mundos: cada generador y su Perlin leen su propio `hl.Bytes` (sin `flash.Memory`
      ni comprobación de límites; `-D genCheck` la vuelve a poner) y `smooth3D` es incremental. Sumas por paso iguales en 875
      planetas; tamaño 3, 5 semillas por bioma: 117-130 s antes, 44-55 s después.
    - Partidas `.g55` (`SaveArchive.hx`, `SaveNames.hx`): un zip con `meta.json`, `thumb.png`, `game.json`, `planets/*.bin`,
      `ship.bin` y `shipdata.bin`; bloques y cargas por nombre (tablas de nombres); los desconocidos salen como kubes
      misteriosos y se vuelven a escribir con su nombre; escritura segura (`.tmp` / `.bak`, se recupera tras un cierre); la
      lista solo lee `meta.json`; los `.json` de antes se migran al leerlos (`SaveData.migrate`, el `.json` y su `.png` a
      `saves/backups`). `mothership.bin` pasa al formato `G55P` (nombres de bloque, sin el corte a 255). `SaveTool dump` y
      `SaveTest` (194 comprobaciones). Partida de prueba: 791 274 a 1 870 bytes, escribir 81 a 29 ms, leer 59 a 6 ms.
    - Generador versión 1 (`Generator.VERSION = 1`): azar por nombre (`gen/Rng.hx`: cada paso, estructura y bonus tiene su
      propio azar) y registro de estructuras (`gen/Structures.hx`, 40) puestas por regiones de 128x128 en etapas de orden
      fijo. Bucles acotados (el hangar de tamaño 3 se genera en 1 s) y arreglos (bordes en el suavizado, `holesRow`,
      `removeBlobs`, `checkWater` hasta el nivel del mar). La versión 0 ya no existe: sus planetas se generan con la 1 y la
      partida sale como "Partida antigua" (`oldGeneration` en `meta.json`) y avisa al abrirla. Comprobado con GenMain
      `--locality`, `--allstructures`, `--fuzz`, `--registry` y `gen_ref.txt` v1 (21 casos).
    - Carga: el planeta se genera en un hilo (`--nothread` lo quita, `--gencheck` comprueba que sale igual) y las mallas de
      los trozos van directas a búferes planos (subir la de un planeta de tamaño 3: 2,6-3,7 s antes, 0,2-0,8 s después).
    - Último commit: los cañones de Marte excavan como el original (cada pasada de `holesRow` se para en la primera celda de
      aire de la columna); solo cambian las dos líneas de Marte de `gen_ref.txt`.
  - 148: shader `WaterGrazing` en el material del agua (`World.hx`), antes de la niebla: de refilón (coseno entre la vista y la
    cara de 0,5 a 0,1, es decir de 60° a 84°) el agua toma el color medio de su casilla, el último nivel de `Atlas.mipped`;
    `Atlas.MIP_LEVELS` pasa a público. Guion `agua_refilon` (`--bgbiome=BIAcidForest`).
- PR 150-175 de Cornor923 (2026-11-22 a 2026-11-29):
  - 150: `StructureDef.lavaGroup`, el tipo de anomalía de una estructura cuando sale con lava: `detCaveCascade`,
    `detCaveCeilCascade` y `detCascade` ponen `DetailsGenerator.poseLava` según el bloque que tiran y `pose()` usa `lavaGroup`.
    Anomalías nuevas `cavelava` y `lavafall` en `kubindex.json`, cada una tras su versión de agua (la lava y el basalto apuntan a
    ellas); nombres cortos para que quepan en la notificación (`KubNotify`, 300 px). Solo nombres: las sumas de `gen_ref.txt` no
    cambian (sí los nombres de 4 líneas); 160 cascadas bien etiquetadas en 720 planetas. `GenMain --registry` conoce
    `lavaGroup`. Índices de `kub nav` corridos uno en `kubindex`, `kubindex_anomalias` y `anomalia_invisible`. Guion
    `anomalies_lave` (`--seed=76 --size=2`).
  - 151 (cambio del port): `BBonusSmall`, `BBonusMedium`, `BBonusLarge`, `BBonusCharge` y la carga `CBonus` se llaman hexalita
    (`BlockNames`, `KubText`, `kubindex.json`, `upgrades.*` de `Lang`); `EscorpUpgrades.bonus()` pasa a `hexalite()`. Se quedan
    los identificadores `BBonus*` / `CBonus` (las partidas guardan por nombre), el paso `bonus` del generador, sus flujos de azar
    y los ids de anomalía `bonus` / `cavebonus` (cambiarlos cambiaría los planetas; lo dice un comentario de
    `DetailsGenerator`). Guiones `bonus_names`, `palette_bonus`, `contacter_escorp` y `stockage_vaisseau`.
  - 152 (cambio del port): `PortRules.DROP_CHANCE` sustituye el `BFDropChance` de `BHealBox` (100 %) y de `BHealPlant`
    (10 %); `DataGen.hx` no cambia y la Base de datos lee el mismo `getDropChance()`. Guion `calendula_suelta` (20 cajas, 20
    sueltos; 200 caléndulas, 18).
  - 153: hlsdl 1.16 (SDL3) da la rueda en float y `sdl.c` la guarda en un int: los gestos lentos del trackpad llegan como
    `wheelDelta = 0`, que contaba como un paso hacia arriba. `GalaxyApp.onWindowEvent` y la lista y el zoom del editor de kubes
    ignoran el 0. Guion `rueda_trackpad`.
  - 154 (cambio del port): `Tutorial.synthRule` solo acepta en la zona del sintetizador los ingredientes de las recetas que
    permite `Tutorial.craftAllowed` (bauxita y aluminio); lo demás no se pone ni se gasta y la zona lo dice en rojo, como el
    hangar. Guion `tuto_sintetizador_poner`.
  - 155 (añadido del port): en el tutorial, una carga que sube late con un halo y su aviso sale 3 s junto al contador
    (`InvBar`); la carga que falta para picar va a las notificaciones de la Base de datos (`KubNotify.missingCharge`, 2,5 s,
    franja roja con `KubNews.bar` = `Theme.DANGER`) y `KubNews.key` conserva la que ya está en pantalla. Las cargas se nombran
    por su bloque (`charge.got.*`, `charge.name.*`). Guion `cargas_aviso`.
  - 156 (añadido del port, multijugador: 46 commits y tres fusiones de `main`):
    - Núcleo `port/core` (sin Heaps): `WorldData` (celdas, generación, cambios guardados, mar) separado de `World` (luz, mallas,
      cielo), que lo extiende por ganchos; `WorldProcess`, las partidas (`SaveData`, `SaveArchive`, `SaveNames`,
      `UnknownBlocks`), licencias, cometas, mercado, contratos, Base de datos, almacén y la preparación del tutorial pasan al
      núcleo, con sus partes de juego en `DeathDropsPlay`, `TutoSeed` y `ShipStorage`. Generador v1 en `WorldData` (hilo solo en
      el juego; cada generador con su búfer, sin mutex). `GameVersion.VERSION` (`GalaxyApp.VERSION` es un alias) y
      `GameVersion.contentHash()` (versión, generador, bloques, biomas y recetas), que el servidor y los clientes comparan.
    - Red `port/net`: protocolo `Msg` con lector acotado (`NetReader`), TweetNaCl en Haxe puro (`Nacl`, con vectores de
      prueba), canal cifrado X25519 + XSalsa20-Poly1305 (`Channel`, `Handshake`), clave Ed25519 por servidor, identidad
      (`Identity`, `identite.g55`) y `NetClient`.
    - Servidor `port/server`: `GameServer` (propietario, gestores, prohibidos, contraseña, chat registrado, descubrimiento en la
      red local por UDP en el 55055), `ServerWorlds` (planetas generados y simulados en el servidor, cambios por trozo en una
      transacción por segundo), `ServerItems` (inventarios, sueltos con la física del juego, cantinas, contenedores de muerte,
      puertas y bombas), `ServerEcon` (tienda, contratos, licencias y planeta principal con `CEcon` y `SPatch`), `ServerShip`
      (la nave de cada jugador, `CShipSet`, `CShipCraft`, almacén), hangar comprobado (`CSaveShip`), cometas y tutorial de cada
      jugador, `ServerKubes` (kubes del editor como píxeles en bruto, `SKubeDef`, números fijos en `kubes.json`), `ServerDb`
      (SQLite en WAL, `monde.sqlite`), `Upnp` (SSDP, WANIPConnection / WANPPPConnection, en un hilo), `ServerFiles`
      (`serveur.json`, `gestionnaires.txt`, `bannis.txt`, registros en inglés) y `ServerMain` (dedicado: `--data`, `--port`,
      consola).
    - Juego: `MultiServers` (`multijoueur.json`, sondeo de la red local), `MultiSession` (anfitrión dentro del proceso o
      cliente TCP; datos en `saves/<id>.serveur`), `NetGame`, `RemotePlayers` (conos con nombre y láser), `ChatBox`,
      `ForeignMap` (sistemas de otros jugadores en el mapa, iconos de Kube en `mp_icons.png`), pantallas Multijugador, Crear una
      partida, accesos del planeta y Pausa > Opciones multijugador; punto de aterrizaje compartido (`CShipMove`, `SShipMove`);
      partida con servidor jugada sin red (insignia "Multijugador"); puerto cambiable (`GameServer.setPort`,
      `Settings.hostPort`); el servidor del anfitrión toma el terreno que su juego ya generó (`WorldData.adoptGenerated`).
    - Paquetes: `server.hl` (en Windows `svboot.dat` de `Galaxy55_Serveur.exe`; `galaxy55-serveur.sh` en Linux y macOS),
      `sqlite.hdll`, `ssl.hdll` y los exe de Windows (`Galaxy55.exe`, `Galaxy55_DX.exe`, ver Traspaso); zip de Linux con HashLink 1.16 y SDL 3.4.12 (`port/tools/build-hl-linux.sh`, hecho en ubuntu:22.04,
      glibc 2.35 o más); zip de macOS con HashLink/C (`build-hlc-sources.sh` en Linux con la imagen haxe:4.3.7, que renombra los
      archivos que solo se distinguen por las mayúsculas; `build-hlc.sh` pasa a `compilar.sh`, con `-ffp-contract=off`, libuv,
      un `alc_reopen_device_soft` vacío y "Galaxy 55.app"); workflow `.github/workflows/mac.yml` con `mac-app.sh`
      (dylibbundler, firma ad hoc, sin `LC_RPATH` repetido). `package.ps1` ya no vacía una salida en uso o con datos de un
      servidor.
    - Pruebas: `port/headless/NetTest.hx` (red, mundo, objetos, economía, nave, hangar, cometas, tutorial y kubes; resistencia
      de 30 s con 6 bots y un libro de 120 rocas, `--soak=S`), `CryptoTest.hx`, `GenMain --interleave`, `--rngseed`,
      `--fixeddt`, `--mpprof`, `port/dev/multirun.ps1` y los guiones `mp_*.txt` (`mp_multios` entre sistemas, `mp_dedicated`
      con un servidor dedicado). Al fusionarse: GENREF OK (21), SaveTest 195/0, NetTest 388 comprobaciones.
  - 157: la ayuda de teclas se guarda como `helpText` (desactivada por defecto) y se ignora el `showHelp` de los
    `settings.json` de antes, que siempre la guardaban a `true`. Guion `ayuda_por_defecto.ps1`.
  - 158: `World.addLiquid` separa las caras del agua en dos mallas, contra el aire y contra otro bloque (`waterTouchBuf`), y
    `emitMesh` dibuja el agua en tres pasadas: `LAYER_WATER` (contra el aire, sin escribir profundidad), `LAYER_WATER_DEPTH`
    (`waterDepth()`, solo profundidad, como `water0` del original) y `LAYER_WATER_TOUCH` (contra otros bloques, `LessEqual`,
    como `water1`). `LAYER_INVIS*` pasan a -9..-7. Mismos FPS (126-167). Guion `agua_capas` (`--bgbiome=BIAutumn`).
  - 159 (añadido del port): ordenador de a bordo > Licencias > Liberar una licencia (`Licenses.abandon`, como Abandonar). En
    multijugador el servidor rechaza `CAbandon` con jugadores dentro (`mp.abandon.occupied`), quitar el acceso expulsa
    (`mp.planet.removed`) y el cliente aplica el abandono con el `SPatch "licenses"` del servidor, también el de un planeta que
    el servidor nunca cargó. `Msg.PROTOCOL` 10. Guiones `licencias_liberar` y `mp_liberar_host` + `mp_liberar_guest`.
  - 160: `ServerItems.placesFrom`: una variante (la puerta en Y por `BFFlip`, los giros de cuadro por `BFOnWall`) sale de la
    casilla de su bloque principal (`Block.getMain`), en `CPlace` y `CShipSet`. 7 comprobaciones en NetTest.
  - 161 (añadido del port): `port/core/CalendarEvents.hx` (eventos por días del año, `--date=AAAA-MM-DD`); `Generator.events`,
    `StructureDef.event` y `DetailsGenerator.placeEvents` (las estructuras de un evento van después de todo: sin evento, los
    planetas son idénticos byte a byte y `Generator.VERSION` no cambia). Estructura `christmastree` (`detChristmasTree`: tronco
    de 2x2 de `BWinterWood`, `BWinterLeaves`, guirnaldas y corona de `BChristmasLeaves`, 6 `BKubeNoel` y un disco de
    `BWinterSoil`), en el 19,6 % de 20 000 semillas. `StructureDef.snow` (radio 11), `Snow.area` y `GalaxyApp.snowArea` (nieve
    sobre la anomalía mientras dura su evento). Bloques `BChristmasLeaves` (`BFLight(12, 3)`) y `BChristmasLeavesCover` (tiene
    que ir justo detrás, `BFCoverable`), fila 44 del atlas; el robot los compra y no los vende. `kubindex.json`: anomalía con
    campo `event`. Guion `sapin_noel` (`--date=2026-12-15 --seed=1234 --size=1`).
  - 162 (añadido del port): `GameView.anomaliesHere()` (dentro de la caja del generador, `PlacedAnomaly.box`, sin margen, o hasta
    2 bloques encima) y la línea `hud.anomaly` bajo las coordenadas, solo en creativo. Guion `anomalia_aqui`.
  - 163: la raíz del mundo es un `ChunkRoot` cuyo `sync()` llama a `World.cullChunks` antes que a sus hijos: cada malla de trozo
    (y sus copias `meshExtra`) se prueba contra los 4 planos laterales de la vista, con una esfera que cuenta la curvatura
    (`Sky.FogShader`) y 1 bloque de olas, en coordenadas del mundo (la raíz de la nave se mueve y gira, `Ship.placeRoot`); sin
    asignar memoria. Tamaño 3: 71 → 138 FPS de pie, 75 → 190 andando; tamaño 1: 82 → 219 y 105 → 288 (`--novsync
    --frametime=50`, medianas de 6 lecturas).
  - 164 (añadido del port): `port/core/EscorpUpgrades.hx` con cuatro tipos (niveles, interruptor, contador, una vez) y seis
    mejoras; campos opcionales de la partida `upgradeLevels`, `upgradesOff` y `keepMainPlanet`; `CEcon EUpgrade` (id y acción),
    `ServerEcon` repite las reglas y manda `SPatch "escorp"`; `Msg.PROTOCOL` 11. `DeathDrops.fate`, una regla para solo y
    servidor (a bordo, exento, salvaguarda del cometa, del principal, salvavidas, contenedor); el servidor copia su opción
    `deathDrop` en cada jugador (`SPatch "dropOnDeath"`). `StorageData.BASE_CHARGES` 24 / 12 / 2 / sin límite, carga rosa de
    `DataGen.CHARGES` de 20 a 10, `LimitText` (`Ui.hx`) dibuja el ∞; morir a bordo no deja nada (los contenedores `"s"` de antes
    se cargan); icono `bouee.png` de Kube en `NOTICE` y en `package.ps1`. SaveTest 207. Guion `ameliorations_escorp`;
    `baseline.ps1`: 22 de 27 guiones iguales y los otros 5, cambios esperados.
  - 165: `ServerDb.allPlanets()` lee primero todas las claves: en HashLink cada `request` de SQLite cierra la anterior de la
    conexión (`finalize_request`) y el `getPlanet` dentro del bucle lo cortaba tras la primera fila (el límite de licencias
    nunca se alcanzaba y el mapa solo mostraba un planeta compartido). `planetListTest` en NetTest.
  - 166: `WorldProcess.onSet` solo pone el resultado de un `BFTransform` si tiene el apoyo que pide (`supported()`): debajo
    para un detalle o un ancla `Down`, encima para `Up`. Antes `BBonusMediumRemain` y el `BYellowPlant` de `BWinterHidden`
    quedaban flotando (fallo del original, mismo orden en `Process.hx`). Guion `hexalita_pie` (6 casos).
  - 167 (añadido del port): `KubeEditor`, herramientas Línea (L / 5, vista previa en el lienzo y en 3D, Mayús a 0, 45 o 90°,
    espejo) y Selección (R / 6, mover, Ctrl para copiar, bloque flotante con borde naranja que se aplica con Intro, un clic
    fuera, cambiar de cara o de herramienta, guardar o cargar; portapapeles estático que sobrevive al cambio de idioma). Guion
    `kube_selection_ligne` (capturas `port/out/kubesel_*.png`).
  - 168 (añadido del port): `BHeater` al final de `BlockKind`, casillas 0-1 de la fila 46 del atlas y abajo la `[18,4]` del
    congelador; recetas 90 y 91. `WorldProcess`: `repelled`, `heated`, `heatNear` (para el cliente multijugador, que no tiene
    proceso propio), `addHeater` / `dry` / `removeHeater` y `checkHeaters`; `WorldData.removeFlood` para que el mar no baje.
    `GameView.place` / `canPlace` y `ServerWorlds` rechazan el agua y las fuentes en la esfera (`place.heat_water`). `Snow.stops`
    para también en el agua. Guiones `braise_mer` (3375 → 3124 → 3375 bloques, nivel del mar 32), `braise_flujo` y
    `braise_craft`.
  - 169 (añadido del port): `BAcidHerbBox` (casilla [0,45], `BFDamage(2.0)`, receta 82, 150 y solo compra) y 7 `BGlassBox*` con
    la bandera nueva `BFInBox(planta)` → `Block.inBox`: cubo de vidrio `BTAlpha` [15,1] con el modelo de la planta dentro
    (`World.buildChunk`, `IconMesh.box`, `Hand`), recetas 100-106, precio de la planta + 10. `PortRules.SIDE_CONTACT` y
    `GameView.touched` (a 0,47 del centro en 8 direcciones, a la altura de los pies y de la cabeza). Paleta y `recipeOrder`.
    Recetas 83-99 y 107 y siguientes libres. Guiones `boites_plantes`, `boites_plantes_craft` y `boites_plantes_rendu`.
  - 170 (cambio del port): `Generator.VERSION` 2: lo que un líquido rompe en el juego (`Generator.flowBreaks`) cuenta como aire
    en `addPropagate` (813 celdas paradas en 42 de 260 planetas con la v1, 0 con la v2); `Generator.MIN_VERSION` 1
    (`SaveData.isOldGeneration`). Guion `lava_hierbas` (`--bgbiome=BIMars --seed=40 --size=2`).
  - 172: las partículas guardan sus floats en un `FloatBuffer` que se reutiliza (`Parts.PartsPrim`): de 1,5-1,8 MB a unos 50 KB
    por fotograma y de 4,3-5,4 a 3,5-3,8 ms (40 recetas seguidas); `World.freeMeshes` reutiliza las casillas libres de
    `World.meshes` (la nave se queda en 12; antes, 2772 tras 40 recetas). Guion `sintetizador_repetido`. Sin probar en una Intel.
  - 171 (cambio del port): `Generator.chainOrder` corre cada cadena de `coverAll` desde su fuente (`BCascadeSource`,
    `BCascadeFall`, `BCascadeFall2`...); al fusionar `main` (ya con el 170) pasó a `Generator.VERSION` 3. Cascadas colgadas en 23
    de 240 planetas con la v1, ninguna después. Guion `cascada_fuente` (`--bgbiome=BIWinterPeaks --seed=16 --size=1`).
  - 173 (cambio del port): la carga de eterium rompe las materias `BAlienRock` y `BMarsRockFossil` (y así `BMarsCactusFossil` y
    `BArtiBomb`); `BBlackIceLight` es su propia materia, con potencia 2,5. `Market.NOT_TRADED`: esos bloques y `BBlackLight`.
    `KubData.chargeFor` sigue la materia. Guion `cargas_antiguo`.
  - 174 (añadido del port): derechos `Msg.Grant` (modo creativo y licencias sin límite) aparte del papel de gestor:
    `droits.txt` (se vuelve a leer como `gestionnaires.txt`), `GameServer.adventureWorld` (en una partida de aventura compartida
    no los tiene nadie; lo pone `MultiSession.host`), órdenes de consola `creative`, `nocreative`, `licenses` y `nolicenses`;
    `NetPlayer` lleva los derechos: `Msg.PROTOCOL` 12. Guiones `mp_droits_host` + `mp_droits_guest` y `mp_droits_aventura`.
  - 175 (revisión antes de la release, un commit por tema):
    - Eventos por planeta: `SaveInfo.events`, `UniPlanet.events`, columna `planets.events` y campo de `SPlanetData`
      (`Msg.PROTOCOL` 13); día local. `shipAt` en el primer aterrizaje, aviso `newgen.ask` para una partida de un generador
      más nuevo, y los bloques de relleno guardan su índice en las celdas. `gen_ref.txt`: 9 líneas `events=`.
    - `SafeText` corta por carácter (como `NetReader.string`) en los campos de texto, el chat, el pseudo, los nombres de
      servidor y de kube y `say`; `NetWriter.string` cambia los sustitutos sueltos por U+FFFD.
    - `SecureRandom` (semilla de 64 bytes escrita con tmp + rename), identidad ilegible que no se sustituye
      (`mp.identity.unreadable`), clave completa del servidor fijada (`Handshake.pin`), canal que se cierra antes de que su
      contador de nonces dé la vuelta; asignaciones del cifrado por fotograma de 52 a 14.
    - `ServerDb` formato 2: tablas de nombres de los bloques y las cargas en `meta` y renumeración en una transacción si
      cambian (`dbNamesTest`).
    - El servidor repite las reglas de solo: cometas, topes de cargas y de montones, planetas abandonados y cedidos, tutorial,
      láser en `CBreak` y coordenadas dentro del planeta.
    - Sin expulsiones: yaw en -PI..PI, desplazamiento de la nave módulo el tamaño del planeta y como mucho 10 veces por segundo,
      contenedores de muerte sin retraso negativo ni peticiones en bucle; turbo minero en multijugador; `onSet` tras las roturas
      del servidor.
    - Menú principal, Salir y cerrar la ventana cierran la sesión después de guardar (`CBye`); `NetSanitize` valida lo que
      llega del servidor; borrar una partida borra su `.serveur`.
    - Servidor: ninguna excepción lo para (sesión cerrada, transacción deshecha, guardados reintentados), `SRecord` sin el
      terreno (va en `SPlanetData`, que puede pasar de 4 MiB), `CSaveRecord` limitado (quitado en el PR 358), conexiones
      pendientes acotadas, archivos y `kubes.json` escritos de forma atómica.
    - Rendimiento: un solo búfer GPU para las partículas, texturas del láser y del aterrizaje compartidas, `WorldProcess.heated`
      por cubos de 8x8 columnas.
    - Workflow de macOS: en las etiquetas `v*` o a mano (versión de la etiqueta, de la entrada o de `GameVersion.VERSION`);
      solo sube la app a una release que ya existe.
    - GENREF OK (72), SaveTest 247/0, NetTest FIN OK (587), CryptoTest FIN OK. Guiones `mp_menu_solo`, `mp_login_planet` y
      `mp_turbo_contenedor`.
- PR 177-195 de Cornor923 (2026-12-04 a 2026-12-11):
  - 177 (añadido del port): el servidor multijugador también se compila a JavaScript (`port/server_node.hxml`,
    `build/server.js`) para Node.js y PostgreSQL: `ServerDb` lee sus filas de un `ServerStore` (`SqliteStore` en HashLink,
    `PgStore` en Node: todo en memoria al arrancar, cada transacción escrita en orden y reintentada mientras PostgreSQL no
    responde); los archivos de la carpeta del servidor son filas de `server_files` y los kubes del editor, de `kubes`.
    `NodeCompat` (macro) da a JavaScript los enteros de HashLink: `gen_ref.txt` y 188 planetas más salen idénticos. `NetZip`
    con el zlib de Node. Despliegue con Katal (`package.json` en la raíz, `build/server.js` en el repositorio, `katal:build`,
    `katal:db:sync` = `--db-sync`). Pruebas `RemoteTest`, `gen_node.hxml` y `crypto_test_node.hxml`;
    `port/eternaltwin/README.md`.
  - 178: sección `descriptions` de `kubindex.json` (fr/en/es, vacía), `KubData.description()` y su cuadro en `KubDetail`;
    `KubDescTool` (`port/kubdesc.hxml`: `--export`, `--import`, `--check`). Guion `kubindex_descripciones`.
  - 179 (añadido del port): pestañas Modelo y Bloque del editor de kubes; `kube.json` con `names`, `craftable` y `recipe`;
    `KubeCore.setNames`, `KubeRecipes.layout`; recetas `Data.EDITOR_CRAFT` con id 100000 + número del kube; `CraftEngine`
    compara índices de bloque; `SKubeDef` lleva nombres y receta (protocolo 14). Guiones `kube_bloc_recette` y
    `mp_kubes_host/guest`.
  - 180: `BlockNames.table(lang)` solo cubre `BlockKind`; los demás bloques dan su nombre con `Block.getName`;
    `EditorKubes.rebuild` sin atlas (servidor, SaveTest). Guion `kube_noms_remplacement`.
  - 181: `SaveNames.biome` y `SaveNames.DEFAULT_BIOME` (Otoño) para un bioma desconocido en la partida, la lista, el servidor
    (`ServerDb.getPlanet`/`allPlanets`) y los mapas de otros jugadores (`ServerWorlds`). SaveTest 256/0; guion
    `bioma_desconocido` con `port/headless/fixtures/legacy_bioma_desconocido.json`.
  - 182: fuera `BIDeadCity` y sus cinco bloques (`BDeadRock`, `BDeadSoil`, `BDeadSwamp`, `BDeadTree`, `BDarkLeaves`), su caso
    de `BiomeGenerator`, `EXTRA_BIOMES`, sus nombres y `hiddenBiomes` de `kubindex.json`. `SaveNames.UPSTREAM` conserva los
    cinco nombres (en una partida `.json` antigua salen como bloque sustituto). GENREF 62 casos idénticos, 280 planetas
    idénticos con `GenMain --steps`, SaveTest 248/0.
  - 183 (cambio del port): `PortRules.operatorBreaks`: la roca madre puesta por un jugador la rompe en creativo el jugador en
    solitario, o el propietario o un gestor en multijugador; la del terreno (y las 3 capas de abajo de una cometa), nunca.
    Guiones `roca_madre_creativo`, `roca_madre_cometa` y `mp_roca_madre_*`.
  - 184 (añadido del port): escaleras, 7 x 4 bloques al final de `BlockKind` (`BFStair(turn)`, `Block.stair`/`stairTurn`);
    geometría en `Stair.hx` (`World.addStair`, `IconMesh.stair`, caras partidas a media altura y profundidad, `Stair.inset`);
    colisión de dos cajas (`WorldData.collidePoint`, `GameView.pick`), subida con `canStepOn` y bajada con
    `GameView.stepDown`; recetas 75-81; ninguna cuenta como casco en el hangar; las cascadas y la lava no las rompen;
    `Sky.FogShader` interpola la caída de la curvatura. Guiones `escaliers` y `escaliers_craft`.
  - 185 (cambio del port): `StarNames`: nombres de sector, sistema y planeta según la semilla del sector (1976 sistemas y
    14204 planetas posibles; cada elección es el nombre libre con el hash más alto); no se guardan. `NameTest`; guion
    `noms_etoiles`.
  - 186 (cambio del port): `Hangar.check` pide losas juntas con un 2x2, 2 de aire encima y accesibles (`need_craft`,
    `access_craft`, `craft_isolated`); `ShipData.groupCrafts` = losas que se tocan; `Hangar.speedOf` no cambia. Guion
    `hangar_losas_motores`.
  - 188: `SectorLabels` coloca los nombres de los sistemas sin que se toquen (debajo, encima, una línea más abajo o más
    arriba). Dev `expinfo`, `explabels`; guion `nombres_sector`.
  - 189 (añadido del port): versión del navegador: `port/web.hxml` (Heaps en WebGL), `port/web` (`WebFs` en memoria,
    IndexedDB y `/api/files` de la cuenta; `fflate`), el mundo de Eternaltwin primero, hasta 3 mundos en solitario, sin
    Salir; `NodeHttp` (OAuth de Eternaltwin, sesión `g55_session` guardada con hash 30 días en `web_sessions`, `/api/files`
    con versiones, `If-Match` y cuotas de 2 MiB por archivo y 50 MiB por cuenta en `web_files`), `NodeWsListener` (`/ws`,
    Origin y cookie), mundo de aventura con bloques oficiales (`adventureWorld`, `officialKubesOnly`, `requireAccount`);
    iconos sin texturas float (`--packedicons`); `build/web` en el repositorio (`port/tools/web.ps1 -Release`); `WsBots`.
  - 190: el paso del aterrizaje del tutorial avanza en cuanto el jugador está en el planeta con la nave, aunque ponga los
    bloques el servidor (`SPatch "tuto"`).
  - 191: páginas con el título Galaxy55 y el icono de galaxy55.com (`port/web/favicon.ico`, en `NOTICE`).
  - 192: el servidor de Node hace ping a cada WebSocket cada 10 s y `Transport.heardAt` cuenta como mensaje antes de echar a
    un jugador (30 s).
  - 193: `GALAXY55_OPERATORS` (ids de cuenta de Eternaltwin).
  - 194: licencias de bonificación (`UniInfo.licenseBonus`, `CAdmin ALicenseBonus`, `Licenses.BONUS_MAX`, `SPatch
    "licenseBonus"`, protocolo 15).
  - 195: `build/server.js` y `build/web` reconstruidos desde fuentes con LF.
- Lote Eternaltwin de Cornor923 para la v1.1 (2026-12-11 a 13, PR 196-227; protocolo 22):
  - PR de Pv1E, en el orden de fusión: 196 `fix/web-perlin-noise`, 197 `fix/map-click-freeze`,
    198 `fix/remote-players-display`, 199 `fix/eternaltwin-playtest`, 200 `feat/eternaltwin-admin`,
    201 `feat/site-nav-discord`, 202 `feat/clean-urls`, 203 `feat/web-news`, 204 `feat/chat-kube`, 205 `feat/death-messages`,
    206 `feat/planet-access-simple`, 207 `feat/player-places`, 208 `feat/staff-join`, 209 `feat/admin-invisible`,
    210 `fix/kube-editor-no-boxed-plants`, 211 `fix/kube-editor-stairs`, 227 `fix/options-save`,
    212 `feat/kube-editor-discord`, 213 `feat/chat-options`, 214 `feat/admin-chat-log`, 215 `feat/gifts`,
    216 `fix/toast-over-buttons`, 217 `fix/chat-behind-screens`, 218 `fix/hangar-stair-turns`, 219 `fix/ui-fit-pr`,
    220 `chore/eternaltwin-build`, 221 `feat/anticheat`, 222 `fix/chat-safety-pr`, 223 `fix/solo-followups-pr`,
    224 `perf/loading-pr`, 225 `docs/release-v1.1` y 226 `chore/eternaltwin-build-v1.1`.
  - `fix/web-perlin-noise` (el ruido Perlin de la web empieza en cero: el mapa salía negro), `fix/map-click-freeze`
    (`ExpSteps`: el sistema se genera a pasos, unos por fotograma en la web; Perlin con una tabla por octava) y
    `fix/remote-players-display` (los demás jugadores con el shader de niebla y su nombre a cualquier distancia; guion
    `mp_lejos`).
  - `fix/eternaltwin-playtest`: Escape y ratón en la web, una fila de jugador solo se selecciona, confirmaciones, desbanear
    (`AUnban`), papeles Administrador y Moderador, derechos en el mundo de Eternaltwin (`adventureGrants`), opciones fijas
    (`fixedOptions`), Escape al pilotar, sin Comerciar ni Guardar en el mundo de Eternaltwin, aviso de reinicio del servidor.
  - `feat/eternaltwin-admin`, `feat/staff-join` y `feat/admin-invisible`: Pausa > Administración (también desde la pausa del
    mapa); `ServerStats` y el historial de anomalías en `meta`; mensajes `CAdminUid`, `CAdminQuery`, `CStaffJoin`, `CHide` y
    `SHidden`.
  - `feat/site-nav-discord`, `feat/clean-urls` y `feat/web-news`: menú del sitio (Presentación, Jugar, Discord), la página
    del juego en `/play`, recuadro Novedades (`port/web/site/news.json`) y versión del menú legible.
  - `feat/chat-kube`, `feat/chat-options` y `feat/admin-chat-log`: `ChatBox` con hora, colores, historial, `/r`, `/help` y
    burbujas; Opciones > Chat (`Settings.chatMyDeath`, `chatDeaths`, `chatJoins`, `chatPlanet`); `Msg.TALK_ARRIVE` y
    `TALK_DEPART`; `ServerChatLog` en `meta`, reglas del chat del servidor, `SChatReplay` y `/clear`
    (`Settings.chatCleared`).
  - `feat/death-messages`: `DeathCause` (9 causas, 8 líneas por causa), `CDied`, un aviso por jugador cada 5 min
    (`ServerItems.DEATH_NOTICE_GAP`). Guiones `muertes`, `muertes_recorrido` y `mp_muertes_*`.
  - `feat/planet-access-simple` (`CLeaveAccess`, un solo papel de invitado) y `feat/player-places` (`CWhere`,
    `NetPlayer.place`; guiones `mp_lieux_*`).
  - `fix/kube-editor-no-boxed-plants`, `fix/kube-editor-stairs` (forma Escalera al final de `KubeCore.SHAPES`) y
    `feat/kube-editor-discord` (ventana del Discord, una sola vez: `Settings.kubeInvited`; dev `kubeinvite`).
  - `fix/options-save`: `Settings.save` solo escribe `settings.json` si `Settings.json()` ha cambiado desde lo leído o
    escrito (`Settings.stored`); en la web ya no sale "Sauvegarde…" al salir de las opciones sin tocar nada. Guion
    `port/dev/opciones_sin_cambios.ps1`.
  - `feat/gifts`: `GiftScreen`, `CGiftSend`, `CGiftClaim` y `SGifts`, guardados en `meta` (`gifts:<uid>`).
  - `fix/toast-over-buttons` (`placeToast`), `fix/chat-behind-screens` y `fix/ui-fit` (`UiFit`, `port/dev/ui_fit.ps1`).
  - `fix/chat-safety` (lote C, protocolo 24; PR desde `fix/chat-safety-pr`, sobre `feat/anticheat`): `Msg.CHAT_MAX` 200 ->
    255 en puntos de código; `SafeText.cut` no deja trozos de emoji y `SafeText.clean` quita invisibles, U+202E, saltos de
    línea y marcas apiladas (más de 4) en chat, privados, pseudos y nombres de servidor y de kube; `Theme.shown` dibuja un
    emoji como un solo glifo y `Theme.breakLong` corta las palabras largas; todo texto o lista codificado se corta a lo que
    lee el otro lado. NetTest `chatSafetyTest` (y `net_test.hl --textos`), guiones `mp_seguridad_host/guest` y
    `port/dev/web_seguridad.js` (contra un servidor de Node).
  - `fix/hangar-stair-turns` (lote C, desde upstream/main): `Hangar.delta` gasta lo puesto como su `getMain()`, como
    `ServerItems.placesFrom`; una escalera girada (`…StairsTurn1-3`), una puerta en Y o un cuadro girado puestos en el hangar
    hacían que el servidor rechazara la nave (`counts (…: has 0, could have -1)`). NetTest `hangarTest`: escalera girada
    puesta y quitada.
  - `fix/solo-followups` (lote C; para el PR, `fix/solo-followups-pr`: sus 15 commits sobre la pila): ventana de salir del
    hangar con teclado y mando, posición de la nave en el sistema guardada, cofres de la nave iguales en el hangar y en la
    nave nodriza, resto de una pila recogida a los pies, sin barra de vida ni curación en creativo, olas del agua en el menú,
    texturas del mapa liberadas al cerrarlo, ayuda en pantalla antes de los avisos, iconos de los bloques pequeños, versión
    en el aviso de bloques desconocidos, Abrir carpeta en macOS; `print gpu`/`find lake` en los guiones dev, BOM ignorado,
    `headless_dbg.hxml` compila.
  - `feat/anticheat` (lote C, sobre la pila; protocolo 23: `SCorrect` 44, `SAdminCheats` 45, `QCheats` 4): `ServerAnticheat`
    en el servidor (teletransporte, velocidad, vuelo, atravesar bloques andando o cayendo, sin daño de caída, sin aire, más
    daño que la vida (lava, ácido, caídas, bombas), cadencia del láser, turbo minero lejos de un turbo, bloque que el láser
    no alcanza, lugar de guardado inventado, quitado con `CSaveRecord` en el PR 358) con los límites de
    `port/core/HeroStats.hx` (velocidad, salto, jetpack, vida, oxígeno, láser, pilotaje; `GameView` y `Ship` los usan, misma
    física; el teclado y el mando juntos ya no se suman).
    Corrige en vez de bloquear o expulsar (`ac.denied`, "Acción prohibida"): vuelta al último sitio bueno, bloque sin romper
    o muerte; si el juego no aplica una muerte, el servidor la aplica 5 s después (`ServerItems.forceDeath`, `SCorrect`
    `KHurt`) y no deja tocar nada hasta la vuelta a la nave. Ante la duda no cuenta nada: el tiempo bajo el agua y en la lava
    sale de las actualizaciones del juego, una puerta que se cierra o un solo bloque no visto no cuentan. Lo apunta en
    `ServerCheatLog` (tabla `meta` "cheatlog"), que se ve en Administración > Antitrampas. `GALAXY55_ANTICHEAT`: activo por
    defecto en el servidor de Node (0 lo apaga), apagado en los demás salvo con 1. NetTest `--triche`, guiones
    `mp_triche_host/guest`. No se anuncia a los jugadores (ni changelog ni README del juego).
  - `perf/loading` (lote C; PR desde `perf/loading-pr`: sus 11 commits sobre la pila): mapa por pasos cortos y texturas de
    un sistema subidas durante el vuelo, filtros de los fondos más rápidos (mismos píxeles), capas de estrellas y nubes en
    una sola baldosa, audio abierto en un hilo al arrancar, mallas de los trozos de un planeta en varios hilos (mismas
    mallas), 144 fps como máximo mientras otro hilo genera; generador: agujeros 3D columna a columna, pasadas de cobertura y
    de flujo solo en las columnas con su bloque, separación de los árboles del bosque ácido y `removeBlobs` más cortos, con
    los mismos mundos (GENREF OK, sumas por paso iguales). Sin cambio de protocolo, de generador ni de partidas.
- PR 228-349 de Cornor923 (2026-12-13 a 2026-12-18): casi todos en su orden (ver TRASPASO); los `chore/eternaltwin-build-*`
  solo reconstruyen `build/`. Protocolo 24 -> 29 (25 con el 252, 26 con el 258, 27 con el 268, 28 con el 269 y 29 con el
  345); generador 3 -> 5 (266 y 275).
  - 228 `fix/mac-infinity-field` (dentro de la etiqueta `v1.1`): `LimitText.INFINITY` cambia de nombre (chocaba con la macro
    de `math.h` y rompía el build HashLink/C de la app de macOS) y `mac-app.sh` lee la lista de recursos de
    `port/tools/resources.ps1`, así la app vuelve a tener su `res/`.
  - 230 `fix/vouvoiement`: la columna francesa de `Lang.hx`, `TutoText`, `KubText` y la cronología del sitio tratan de vous,
    y `LISEZMOI.md` también; la pregunta del tutorial al entrar por primera vez en un servidor (`mp.tuto.warn`) dice que es
    la primera vez y que es corto. Ninguna clave de `Lang` añadida, movida ni reordenada.
  - 231 `fix/inventory-bar-over-helmet`: las capas 2D de `GalaxyApp` se crean en el orden del original (`Render.render` y la
    `Interface` de Flash): velo del líquido, nieve, fundidos de teletransporte y de golpe, casco, brillo del jetpack, barra
    de inventario, menús, barras de combustible, vida y oxígeno, cruz y textos. Guion `barra_casco`.
  - 232 `feat/first-join-welcome`: `STalk` en el canal `CServer` (`Msg.TALK_WELCOME`) al acabar o saltar el tutorial, o en el
    acto sin tutorial; estado en `meta` (`welcome:<uid>`: 1 = en el tutorial, 0 = hecho), nunca para el anfitrión, un
    administrador oculto ni con `ChatRules.JOINS` apagado. Sin cambio de protocolo. NetTest `welcomeTest`.
  - 233 `feat/computer-ship-menu` (añadido del port): submenú Nave (`computer.ship`, `GalaxyApp.buildShip`) con Pilotar y
    Modificar la nave; en el tutorial los botones que no permite se ocultan y el menú se rehace cuando cambian sus botones.
    Orden `shipmenu [botón]`; `licencias.txt` pulsaba Liberar en vez de Volver desde el PR 159: arreglado.
  - 234 `fix/web-audio-latency`: `Snd.play` llama en el acto a `hxd.snd.Manager.update()` (unos 0,02 ms; antes el canal
    empezaba en el bucle siguiente); en la web, `Snd.open` crea el `AudioContext` en el primer `pointerdown` o `keydown` y
    una señal constante inaudible lo mantiene despierto. Del `Snd.play` a la salida: navegador 65,6 -> 47,4 ms, PC 70 -> 32,6
    ms (ventana de prueba a 36 ms por fotograma).
  - 235 `feat/online-main-menu-confirm`: Pausa > Menú principal pregunta en línea (`mainmenu.online.ask`, `warn` y `host`).
    Guiones `mp_menu_principal_host/guest`.
  - 236 `fix/web-pilot-mouse`: tras Esc al pilotar, el ratón de Heaps se queda en modo relativo (el clic siguiente vuelve a
    capturarlo); Espacio e Intro dejan también la nave (`Keys`); se ignoran el primer movimiento tras la captura, sus
    primeros 0,1 s y los saltos de 400 px o más. Guion `pilotar_casos`.
  - 237 `feat/buoys-price-bulk`: `EscorpUpgrades` BUOY 50 -> 30; ventana con Cantidad (de 1 a lo que paga la hexalita, 20
    como mucho); cada salvavidas sigue siendo una compra `CEcon EUpgrade`. Las descripciones dicen "vuelta de emergencia" en
    vez de la tecla. Guion `ameliorations_escorp`.
  - 239 `fix/chat-readability`: `ChatBox` con una franja oscura (alfa 0,7) detrás de cada línea con el chat cerrado, fondo
    del historial 0,4 -> 0,7 y línea de entrada 0,55 -> 0,8, líneas del juego en 0xC3CDE6 y hora en 0xA3AFCB; tu propia
    llegada una vez por conexión (primer `SPlayers`); colores de papel en llegadas, salidas y líneas de planeta, que empiezan
    con la etiqueta [Planeta]. Guiones `mp_chat_lisible_host/guest`.
  - 240 `fix/mine-empty-slot` (cambio del port): `GameView.handBlock` deja la mano vacía mientras sigue pulsado el botón que
    empezó a excavar con esa casilla (el `Game.checkAction` del original volvía a poner el bloque); `Fx`, el modelo de la
    mano y el nombre apuntado siguen la misma mano. Guiones `mine_casilla_vacia` y `mp_mine_casilla_vacia`.
  - 241 `feat/rare-anomaly-announce` (añadido del port): `ServerStats.found` (rehecho al arrancar) y `GameServer.rareFind`,
    un `STalk` `find:<anomalía>:<línea>` (`RareFind`, 4 líneas por anomalía y por idioma) para las seis anomalías más raras,
    una vez por anomalía, nunca en creativo. NetTest `--anomalias`, guiones `mp_anomalia_rara_host/guest`.
  - 242 `feat/web-mobile` (añadido del port): `port/web/TouchPad.hx` (palanca, mirar, barra, botones con acciones de `Keys`;
    Esc, T, Intro y Retroceso como teclas), teclado del teléfono por un campo oculto, sin bloqueo del puntero con el dedo,
    pantalla completa de reserva en toda la página y en horizontal, 1,5 píxeles por píxel CSS como mucho en los teléfonos.
  - 243 `fix/snow-planet-wrap` (con el commit del 244, `fix/snow-through-leaves`): `Snow` dibuja cada copo como un cuadrado
    de cara a la cámara en la escena 3D (pasada alfa, sin escribir profundidad, bajado por la curva de `Sky.FogShader`); la
    rejilla mide el divisor del tamaño del planeta más cercano a 44 (`Snow.gridSize`: 42,67 en los planetas, 48 en un
    cometa). Orden `snowtime S|off`; guiones `nieve_tapada`, `nieve_sapin` y `nieve_vuelta`.
  - 245 `fix/citronox-hand-bottom`: `Hand` con prueba de profundidad y la profundidad apretada en 0..0,01 (`HandDepth`, como
    el `depthScale` 0,01 del original). Guion `citronox_mano`.
  - 246 `fix/first-message-lang`: `Settings.firstLang` (el idioma de la página en la web, el del sistema en PC, inglés si no
    es ninguno de los tres; las pruebas lo ignoran salvo con `--syslang=xx`). Órdenes `boot print|shot`; guion
    `arranque_idioma`.
  - 247 `fix/accents`: `Accents` y `SafeText` (letras sin glifo dibujadas con su letra base, una letra y su acento separado
    juntados) y `WebTextInput` (un textarea oculto: teclas muertas, IME, pegar). Guiones `mp_acentos_host/guest`.
  - 248 `fix/mac-wheel`: `SDL_MOUSE_INTEGER_MODE=2` en `GalaxyApp.main` (SDL suma las fracciones de la rueda); en la web,
    `WheelSteps` (un paso por evento de una rueda con muescas, uno cada 50 px en los gestos continuos; Mayús + rueda).
    Órdenes `webwheel`, `print wheels` y `waitfor wheelsN`; pruebas `rueda_mac.txt` y `rueda_sdl.ps1`.
  - 249 `feat/anomaly-detector` (añadido del port): mejora `ANOMALY_DETECTOR` (interruptor, 600); `Kubindex.approach`,
    llamado por `GameView.updateAnomalies`, apunta cada anomalía en `KubInfo.near` (número del planeta en la galaxia +
    semilla + índice) y da el aviso `kub.nearanomaly`; nada en creativo; botones de la pantalla de mejoras 42 -> 38 px.
    `print kub` con `cerca=`; guion `detecteur_anomalies`.
  - 250 y 253 `fix/hangar-arrow`: las caras de los bloques enteros muestran su baldosa como `Builder.addQuad` del original
    (arriba y abajo traspuestas, los lados en espejo), también en `IconMesh`; la flecha del hangar ya no es un caso aparte.
    `.kube` formato 2: uno de formato 1 se lee con sus caras laterales vueltas, en el juego y en el servidor (`KubeCore`);
    los `.kube` del repositorio pasan a formato 2 sin cambiar. Guiones `caras_orientacion` y `hangar_flecha`.
  - 251 `fix/hangar-middle-click`: `WebMain` anula la acción por defecto del botón central en el lienzo; en multijugador el
    hangar y la nave nodriza toman el modo y el derecho del servidor (`SMode`, `GCreative`) y la paleta y el clic central
    piden el bloque al servidor (`CCreative`). Órdenes `press mousemiddle`, `mp creative SLOT Bloque N` y `mp serverinv ID`;
    guiones `hangar_clic_central`, `mp_hangar_creatif_host/guest` y `web_clic_central.js`.
  - 252 `fix/ship-chests-one-content` (protocolo 25): `ShipChests` y `NetChest` (compartido con `NetGame`); el hangar no abre
    las cantinas de la nave ni quita una llena (`hangar.chest_closed`, `chest_full` y `chest_synth`), `CWhere(WHangar)`
    recibe `SPatch "chests"` y `ServerShip.saveShip` rechaza una nave que quita una cantina llena; lo que se quedó sin
    cantina vuelve como regalos de la ESCorp (`ServerGifts`, uno por 4 casillas). NetTest `--cantinas`; guiones
    `cantinas_nave` y `mp_cantinas_nave` (`cofre_nave_hangar.txt` quitado).
  - 255 `fix/mp-autosave-silent`: sin aviso para el autoguardado de 2 min en multijugador. Orden `autosave`; guion
    `guardado_auto_mp`.
  - 256 `fix/hangar-ship-refused`: al salir del hangar en línea se espera el `SInventory` que repite el `seq` del `CSaveShip`
    (con `SPatch "ship"` antes si el servidor la rechaza). Órdenes `print shipsig` y `mp servership`; guiones
    `mp_hangar_refus_host/guest`.
  - 257 `feat/chat-in-space` (añadido del port): `ChatBox` también en el `Explorer` (sistema y sector), canal Espacio, Intro
    abre el chat y el botón táctil del chat sale en el mapa. Guiones `mp_chat_espace_host/guest`.
  - 258 `feat/staff-join-to-player` (protocolo 26, servidor 46 `SJoinSpot`): `StaffSpot` elige una celda libre y segura a
    1,5-5 bloques del jugador (misma cueva o sala, suelo firme, nada dañino, en seco y a la vista si se puede), junto al haz
    de su nave si está a bordo o en el hangar, y otra vez al llegar si se ha movido; el antitrampas la espera. NetTest
    `--rejoindre`, `print join`, guiones `mp_rejoindre_pres_host/guest` y `mp_rejoindre_web_cible`.
  - 259 `fix/model-streaks`: la forma jaula (`MCrossBox`) queda 1/256 de bloque dentro de la celda. Guion `jaula_caras`.
  - 260 `fix/remote-beam-wrap`: `RemotePlayers.update` toma el final del láser en la copia del planeta más cercana a quien
    dispara; `Parts` guarda la columna de cada trozo (`RemotePlayers.breaker`). Órdenes `waitfor mplaser|partsN` y
    `print parts`; guiones `mp_rayo_vuelta_host/guest` (láser de 126,7 a 4,5).
  - 261 `fix/anticheat-jetpack-false-positives`: el tiempo en el aire es tiempo de juego contado desde los estados (0,1 s
    como mucho cada uno), y una corrección o el sitio de Rejoindre aplicados tarde no son teletransporte. NetTest `--triche`
    y `--rejoindre`; `mp_triche_guest` a 4 y a 1 fotogramas por segundo.
  - 262 `fix/mother-computer-takeoff`: el ordenador de la nave aparcada en la nodriza dice `computer.takeoff`;
    `computer.back` quitado. Guion `nodriza_ordenador`.
  - 263 `fix/mothership-sell-dupe`: un `else` mal emparejado en `openShop` dejaba la tienda de la nodriza sin `onTrade`;
    ahora manda `CEcon`. Orden `mp sync ID`; guion `mp_nodriza_venta`, NetTest `--eco`.
  - 264 `fix/mining-fps-independent`: `GameView` suma `minePower × tmod` en cada imagen, sin la pausa de un tick, con una
    tolerancia de 1e-9 (las duraciones siguen 1,25 × dureza segundos; algunas bajan un tick, 31 ms).
  - 265 `feat/mining-families`: `DataGen.FAMILIES` (29 familias por material) da la dureza y la carga exigida;
    `Block.initBlocks` resuelve `requiredPower`, `PRequireCharge` y `quickBreaks`; `HeroStats.mineSeconds`;
    `port/mine_families.hxml` (`MineFamiliesTool`). 405 bloques idénticos antes y después.
  - 266 `fix/gen-v4-grove-pillar` (generador 4): `DetailsGenerator.detForest` solo pone la Tierra fértil sobre suelo lleno
    (`ground`; en el original la línea estaba fuera del `if`); el relieve `pilars` solo hasta la versión 4. GenMain
    `--bosquet`, líneas v4 en `gen_ref.txt`.
  - 267 `fix/leaves-zfight`: los cubos `BTTransp` (hojas, hierba de Kube, sintetizador) van a su propia malla (tipo 7) con
    culling Back, como el original. Guiones `hojas_rincon` y `hojas_vistas`.
  - 268 `feat/admin-chat-commands` (protocolo 27; cliente 46 `CJoinByName`, servidor 47 `SJoinGo`): `/join pseudo` y `/seed`
    (clave del servidor, tipo, semilla, tamaño, versión del generador y eventos del planeta, con las opciones `--genversion=`
    y `--events=` de las partidas de prueba). NetTest `--commandes`, orden `mp chat TEXTO`, guiones `mp_commandes_host/guest`
    y `mp_commandes_web_cible`.
  - 269 `feat/afk-kick` (protocolo 28; cliente 47 `CActive`, `RIdle`, `AIdle`): `ServerIdle`, `idleMinutes` en `serveur.json`
    (15; 0 = nunca), aviso un minuto antes; cuentan moverse, mirar, las acciones y `CActive`, no los pings ni los estados
    repetidos; el anfitrión nunca sale. NetTest `--inactividad`, `waitfor toasttext`, guiones `mp_inactif_*` con
    `GALAXY55_IDLE_SECONDS`.
  - 270 `fix/ship-chest-open-delay`: las cantinas en línea se piden al pulsar y se abren al soltar; una cantina de la nave se
    abre en gris con el último contenido conocido hasta el `SChest`. Órdenes `print chest` y `mp lag MS`; guiones
    `mp_cantina_planeta_host/guest`.
  - 272 `fix/web-resolution`: por encima de 1040 px el marco del juego crece con la ventana (16:9 de la altura que queda), en
    `site.css`.
  - 273 `fix/fullscreen-keyboard-lock`: `navigator.keyboard.lock()` con la lista de teclas del juego, así Esc y F11 quedan
    para el navegador.
  - 275 `fix/crater-damier-eau` (generador 5): `dryCraterFloor` rellena de tierra el suelo cavado y solo sella el borde con
    el lago; `dropFloatingTrees` quita los árboles cortados que ya no se apoyan en nada. Líneas v5 en `gen_ref.txt`, guion
    `crater_agua`.
  - 276 `perf/planete-terre-rouge`: `GameRenderer` ordena la pasada opaca (lo opaco antes que lo recortado, luego por
    material y de cerca a lejos con `ChunkMesh.key`); `--nochunksort` y `chunksort` lo quitan. Órdenes `perf start|stop` y
    `print meshstats|meshhide`; guion `perf_arboleda` (semilla 291856).
  - 277 `fix/escape-fullscreen`: con un menú, una pantalla, un panel, el chat o el mapa abiertos, la página bloquea Esc
    (Keyboard Lock) y lo devuelve 400 ms después de soltarlo; F11 en la web, F11 y Alt+Intro en PC.
  - 278 `fix/scrollbars`: `ScrollBar` común (6 px, 10 al pasar el ratón, asa de 24 px como mínimo) en todas las listas;
    arrastre táctil con inercia; en la web la rueda vuelve a la página si el menú no tiene lista. Guiones `barras_*`.
  - 279, 281, 283, 294, 313 y 314 (añadido del port): galería de kubes. Tablas `kube_gallery`, `kube_gallery_likes`,
    `kube_gallery_sends` (sin uso desde el 283) y `kube_gallery_backs` (281), `KubeGalleryHttp` y `KubeGalleryStore`,
    `KubeGallery` en el editor web, página `/kubes` (`kubes.js`), moderación para `GALAXY55_OPERATORS` (`kubes-staff.js`,
    servido solo a ellos) y una vista 3D aparte (`port/kubeview.hxml`, `kubeview.js`). 283: `KubeOriginality` rechaza las
    caras de un bloque del juego y el nombre de un bloque o de un kube del servidor (`texture.png` entra en `server.js`,
    `AtlasPatch` pasa a `port/core`). 294: 10 kubes enviados al día por jugador, en cualquier estado. 313: un moderador borra
    para siempre un kube retirado o rechazado. 314: ruta `/api/kubes/staff/<id>/<cur|old>.model` con las caras del `.kube`, y
    el `/model` público solo lleva las caras que dibuja su forma.
  - 285 `feat/link-previews`: etiquetas Open Graph y Twitter Card en `index.html`, imagen `site/img/link_preview.jpg`
    (1200x630).
  - 286 `feat/moonlight-mystery-textures`: `texture.png` (Cuadro del claro de luna, 21 píxeles; Kube misterioso, baldosas
    [63,41] y [62,41]).
  - 287 `fix/anticheat-laser-false-positives`: `PlanetInstance` crea su `WorldProcess` después de aplicar los cambios
    guardados, así `turboNear` ve los turbos mineros guardados.
  - 288 `feat/eternaltwin-toolbar` (añadido del port): `bar.js`, iconos en `site/img/etwin`, `/api/session` con `portal`
    (`ETERNALTWIN_URL`); créditos en `NOTICE`.
  - 289 `fix/ws-8.23.3`: `ws` 8.23.3 (GHSA-w7p6-25gg-jppr y GHSA-rx28-c24h-x234).
  - 290 `fix/node-error-handlers`: `uncaughtException` para el servidor como SIGTERM (código 1), `unhandledRejection` solo se
    apunta y un error en un upgrade de WebSocket responde 500.
  - 291 `fix/world-position-bounds`: `WorldData.wrapCoord`; sueltos y contenedores nacen dentro del planeta; un try/catch por
    planeta en `ServerWorlds.tick`. NetTest `--posiciones` (también contra un servidor de Node local).
  - 292 `fix/ws-empty-messages`: `NodeWsTransport` rechaza los mensajes vacíos y cierra una conexión con más de 4096 sin
    leer. `port/headless/WsFloodTest.hx` (`ws_flood_test_node.hxml`).
  - 293 `fix/kube-upload-bombs`: `KubeCore` lee los `.kube` con un inflado limitado (sin descriptores de datos, entradas y
    tamaño acotados, IDAT según IHDR). NetTest `--kubes`.
  - 295 `fix/planet-transfer-daily-limit`: `CTransfer` rechaza un segundo planeta al mismo jugador el mismo día del servidor
    (`meta` `transfer:<uid>`). NetTest `--cesiones`.
  - 298 `fix/web-save-refused-notice` (con el commit del 297, `fix/web-save-conflict`): tras un 412 la pestaña deja de mandar
    el archivo cambiado en otro sitio y ofrece recargar (`#notice`); 409, 507 y 413 se dicen una vez por archivo.
  - 299 `fix/foreign-planet-position`: `uni.visit` (gkey) y `foreignAt` en la partida, `enterVisit` al conectar y
    `ForeignMap.mapIdOf`; `GameView` mete dentro del mundo un sitio cargado fuera de él. NetTest `--ajeno`.
  - 300 `fix/host-save-port-taken`: `ServerFiles.hasPlayers` (`gestionnaires.txt`), `MultiSession.host` para un servidor que
    no arranca, `mp.create.busy`. NetTest `--hospedar`.
  - 302 `fix/real-ip-trust`: `X-Real-IP` solo desde esta máquina y si es una dirección de fuera; una IPv6 cuenta por su /64.
    `WsFloodTest` y `WsBots`.
  - 303 `fix/game-socket-limits`: `Channel` con un presupuesto de 64 KiB/s antes de descifrar; 16 MiB en espera como mucho
    (antes 160 MiB); 2 conexiones sin sesión por cuenta de Eternaltwin. NetTest `--limites`.
  - 304, 305 y 306 (apilados, fusionados en ese orden): `/oauth/login` guarda cada `state` (un solo uso, 10 min) y está
    limitado por IP (`RateLimit`); `/api` y `/ws` limitados por IP y por cuenta (429), `PgGate` (2 de las 4 conexiones de
    PostgreSQL para las páginas web); una cuenta vetada recibe 403 en `/api`, cerrar sesión cierra su partida, comprobación
    cada 60 s, `Origin` obligatorio en PUT, POST y DELETE. `port/dev/web_seguridad.js` y `port/eternaltwin/README.md`.
  - 307 `fix/hangar-where-check`: con `CWhere` en el hangar o la nodriza el servidor ignora los estados y rechaza las
    acciones del planeta (salvo las cantinas de la nave aparcada). NetTest `--fuera`.
  - 308 `fix/server-action-checks`: el agua que pone un jugador lleva el nivel del juego (`WorldProcess.PLACED`), solo se
    rompe lo que alcanza el láser (`PCanPick`), una acción rechazada devuelve la celda y el inventario, un visitante no tira
    nada, lo tirado a bordo se queda en la nave y una cantina abierta se suelta (lejos, fuera de la vista del planeta o 2 min
    sin tocarla). NetTest `--acciones`.
  - 309 `fix/client-record-limits`: en `CSaveRecord` (quitado en el PR 358), un `kub` de más de 256 KiB, una versión de más
    de 32 caracteres o una posición de más de 3 números se ignoran, y los sitios del tutorial siempre vienen del servidor.
    NetTest `--partida`.
  - 310 `fix/save-in-moved-ship`: `WorldData.inShip`; un sitio guardado en la zona de la nave que ya no está dentro de ella
    vuelve sobre el teletransportador. Orden `shipat`; guion `nave_movida`.
  - 311 `fix/sea-drop-saved`: `seaEditCleared` marca el trozo para guardar; una celda de mar guardada por encima del nivel
    carga como aire. NetTest `--mar`.
  - 312 `fix/foreign-map-ids`: `ForeignMap.slotOf` (galaxia y sistema, desde BASE + 1000) y la lista ordenada por galaxia.
    SaveTest "mapa de otros jugadores".
  - 315 `fix/upnp-mapping`: `Upnp` solo acepta un `LOCATION` privado igual a la dirección que responde, respuestas de 64 KiB
    y 10 s como mucho (`UpnpReply`), redirección de 3600 s renovada cada 20 min y nada abierto al parar.
  - 316 `fix/host-password-kdf`: `PasswordHash` (PBKDF2-HMAC-SHA256, 20 000 iteraciones, `pbkdf2-sha256$20000$<hex>`); el
    SHA-256 de antes se cambia en el siguiente inicio bueno; una comprobación por segundo. NetTest `--contrasena`.
  - 317 `fix/host-own-password`: `GameServer.login` no pide la contraseña a la sesión local del anfitrión.
  - 318 `fix/windows-random`: `SecureRandom.tlsEntropy` (el ClientHello de mbedtls por `127.0.0.1`, que sale de
    `BCryptGenRandom`), PowerShell solo de reserva; `SecureRandom.osSource`. `CryptoTest`.
  - 319 `fix/abandon-received-planet`: Abandonar un planeta cedido manda `CLeaveAccess(pub, pid)`; el código de abandono pasa
    a `ServerWorlds.abandonPlanet`. NetTest `--cesiones`.
  - 320 `fix/atomic-settings-kube-writes`: `AtomicFile` (`.tmp` y `.bak`, `found`, `restore`) para `settings.json`,
    `multijoueur.json` y los `.kube`. NetTest `--archivos`.
  - 321 `fix/mothership-inventory-layout`: la pantalla de inventario de la nodriza manda `CInvLayout(0, …)`. Guion
    `mp_nodriza_orden`.
  - 322 `fix/ship-synth-output-saved`: `ServerShip.keepLoot` en `onLeave` pasa lo suelto a bordo al inventario. NetTest
    `--sintetizador`.
  - 323 `fix/canteen-fast-moves`: `NetChest.moving`: cada movimiento va sobre la versión que tendrá la cantina y las
    respuestas más viejas no se aplican (10 s como mucho). Guion `mp_cantina_rapida`.
  - 326-331 (cliente web, ramas sin apilar, fusionadas del 331 al 326): `haxe.zip.Uncompress` de la web por trozos con
    `Inflate` y `Unzlib` de fflate, y los `.kube` del editor con los límites de `KubeCore` (326); `NetClient` corta a los 45
    s sin nada del servidor y `WsTransport` cierra con más de 2 × `PLANET_FRAME` o 262 144 mensajes en espera (327); al
    cerrar la pestaña, la partida en línea sale en el acto y los guardados grandes por `save-worker.js` (`SaveWorker`) (328);
    "El servidor no responde por ahora" con Reintentar (329); un mundo borrado en otro sitio borra también su `.bak` y su
    `.tmp` (330); `WebTabLock` (un Web Lock por cuenta, "Jugar aquí") y `navigator.storage.persist()` en cuanto hay kubes del
    editor (331).
  - 332-337 (el cliente ante datos rotos u hostiles): respuestas de la red local acotadas (332), valores de `settings.json`
    dentro de lo que permiten las Opciones (333), cambios guardados filtrados por `NetSanitize.netEdits` (334), tamaño de
    planeta de 1 a 8 trozos (335), tamaños declarados por un `.g55` acotados (336) y sitios del tutorial del servidor
    filtrados (`NetSanitize.tutoSpots`, 337). SaveTest.
  - 339 `fix/fastmine-burst`: `MINE_BURST` 2,5 -> 4 s.
  - 340 `fix/monotonic-server-clock`: `MonoClock` (`sys_timestamp_ms` de HashLink) para los tiempos del servidor y de UPnP.
  - 341 `fix/host-log-limits`: `ServerFiles.logConnection` (20 líneas cada 10 s para las conexiones sin sesión, el resto
    contado en una línea); `serveur.log` y `chat.log` pasan a `.1` y `.2` antes de los 10 MB. NetTest `--registros`.
  - 342 `fix/host-owner-settings`: `APassword`, `AServerName`, `ALanVisible`, `ADeathDrop` y `AIdle` piden el papel `Owner`
    en un servidor de PC (Eternaltwin sin cambios); `TextField` desactivado de verdad. NetTest `--opciones`, guiones
    `mp_opciones_moderador_host/guest`.
  - 343 `fix/hostile-patch-keys`: `NetSanitize` lee cada `SPatch` con los lectores de `SaveData` y `sanitizeRecord` acota el
    `SRecord`; `Licenses.migrate` con un mapa. NetTest `--parches`.
  - 344 `fix/star-names-exhausted`: `StarNames.starCode` vuelve a empezar después de 1976 nombres, con un mapa de los códigos
    usados (70 veces más rápido al final). NameTest.
  - 345 `feat/main-planet-keep-guests` (protocolo 29, `SSharedKeep`): `DeathDrops.fate` con `GearSpot.shared` ->
    `GKeptShared`; `ServerWorlds.sharedKeep(row)` lee la partida del propietario. NetTest `--sauvegarde`, guiones
    `mp_sauvegarde_partagee_host/guest`.
  - 346 `fix/hostile-foreign-map`: `ForeignMap.inject` sin bucle infinito; `NetSanitize.foreign` (cada galaxia una vez, 40
    planetas por galaxia como mucho).
  - 347 `fix/hostile-contract-list`: `NetSanitize.contracts` deja como mucho `Contracts.config.count` contratos en curso.
    Orden `mp fakecontracts ID N`, guion `mp_contratos_largos`.
  - 349 `fix/pickup-flood`: `NetGame.canPick` con un `TokenBucket` de 30 por segundo; una recogida sin respuesta se pide otra
    vez a los 5 s (`NET_ANSWER`). Orden `mp loose ID Bloque N`; guiones `mp_recogida_monton_host/guest`.
  - `build/server.js` y `build/web` reconstruidos (`chore/eternaltwin-build-*`): 238 (230-237), 254 (239-253), 271 (255-270),
    274 (273), 280 (278 y 279), 282 (281), 284 (283), 296 (285-288), 301 (289-300), 324 (302-323), 325 (306 y 315) y 348 (309
    y 326-347).
- PR 350-358 de Cornor923 (2026-12-18 a 2026-12-20): el servidor lleva la partida multijugador y el juego ya no la manda
  (protocolo 36). Orden de fusión: 350, 351, 355, 356, 357, 353, 352, 354, 358.
  - 350 `fix/leave-position`: `ServerWorlds.keepPlace` copia el último estado que ve el servidor (`s.pos`, ya mirado por el
    antitrampas) en la partida cada vez que la escribe (`commit`), con `CWhere` (hangar, nodriza) y en `onLeave`, antes de que
    `leaveInstance` lo borre. Echado (Trop de messages), cortado o con la pestaña cerrada, se vuelve donde se estaba, no al
    sitio de la última partida del juego (hasta 2 min antes). NetTest `--sitio` (`placeTest`).
  - 351 `fix/server-owned-record` (sin cambio de protocolo): la partida del juego (`clientRecord`) ya no da el tutorial, la
    fecha y versión de guardado (las pone `persist`), `hangar`/`mothership` (`s.clientPlace`), `uni.space`, `uni.planets`
    (como `landOnPlanet`, con la versión del generador, los eventos y el sitio de la nave de su fila: los planetas visitados
    conservan sus eventos), `uni.pos`/`uni.ship` al aterrizar en su galaxia ni `inMother` (`CWhere(WMother)` desde el mapa:
    `{-1, -1, -1}`, el teletransportador de su nave; cortado en la nodriza, se vuelve dentro).
  - 356 `feat/server-map`: `CMap(NetMap)` (`uni.pos`, la nave, el robot comerciante y `traveled`). `GalaxyApp.mpMap` lo manda
    cuando algo cambia: al entrar en un sistema o en el sector, al pararse la nave, antes de acoplarse, de `CLand` y de
    Rejoindre, y cada 5 s como mucho en vuelo. `ServerMap.moved` lo toma solo en el espacio o en la nodriza llegando del mapa,
    mirado (su galaxia, el sector, un sistema que existe, `traveled` que solo sube y como mucho lo que la nave puede recorrer:
    `Hangar.mapSpeed`), 4 por segundo como mucho. Escritura diferida (`ServerWorlds.lazyRecord`, compartida con la vida): va a
    la partida sin marcarla y sale con su siguiente escritura, como mucho 30 s después, al salir y al parar el servidor. Dev
    `mp servermap ID`, NetTest `--carte` (`mapTest`), guiones `mp_carte_host/guest`.
  - 357 `feat/server-life`: `CLife(v)`, la vida que queda entera hacia arriba, cuando cambia, dos por segundo como mucho y
    solo en un planeta (`GalaxyApp.mpLife`). `ServerLife` la toma en un planeta (no en el espacio, el hangar ni la nodriza, ni
    muerto por el antitrampas), entre 0 y el `lifeMax` de su cuerpo (`HeroStats`); vida llena con `CDeath`, `CDied`,
    `forceDeath` y al pasar a supervivencia, y el daño de las bombas (`SHit`) lo resta el servidor. No usa la cota del
    antitrampas (`CheatTrack.hurt`), que no baja con lo que cura la nave. Dev `mp serverlife ID`, NetTest `--vie`
    (`lifeTest`), guiones `mp_vie_host/guest`.
  - 353 `fix/kub-crafts-kept`: lo fabricado en el sintetizador se queda en la Base de datos ESCorp: la partida del juego ya no
    borra `crafts` ni las tiradas `r` de `stats`, que solo cuenta el servidor (desde el 352 lleva toda la base). NetTest
    `--crafts` (`craftsKeptTest`).
  - 352 `feat/server-kub`: `ServerKub` lleva la Base de datos ESCorp en la partida: lo recogido (`got`, con cada cambio de
    inventario), lo puesto y roto (`CBreak`, `CPlace`, `CShipSet`), planetas y cometas, anomalías y `near`
    (`ServerStats.inside`, cada 0,5 s) y lo fabricado. `CKub(op, key, n)` para lo que solo ve el juego: el primer láser en un
    kube (`seen`), una entrada mirada (`viewed`) y lo puesto y roto en el hangar (sumado, cada 10 s y antes de salir); mirado
    (operación, clave de `KubData`, `n`, lo del hangar solo con `clientPlace == WHangar`, 5 por segundo, ráfaga 64). Gancho
    `Kubindex.onOp`. NetTest `--base` (`kubBaseTest`).
  - 354 `feat/server-tuto-step`: `CTuto(step)` en `0..TutoSetup.STEP_MAX`. `GalaxyApp.mpTuto` lo manda cuando cambia el paso
    (en el planeta, en la copia del hangar y en la partida a la que se vuelve de él), 0,3 s entre dos como mucho;
    `ServerWorlds.tutoStep` lo toma con tutorial, 4 por segundo como mucho, sin acabarlo (sigue `CEcon`) ni mover sus `spots`.
    Dev `mp servertuto ID`, NetTest `--tuto` (`tutoStepTest`), guiones `mp_tuto_paso_host/guest`.
  - 358 `feat/drop-save-record` (protocolo 36): el juego ya no manda su partida (`CSaveRecord`, el mensaje de cliente 13; los
    siguientes bajan uno: `CMap` 47, `CLife` 48, `CKub` 49, `CTuto` 50). Lo que aún se tomaba de ella lo sabe el servidor: al
    morir (`CDeath`, `CDied`, `forceDeath`) la partida pasa ya a su nave (`ServerWorlds.backAboard`, `placeAboard`) y los
    estados del fundido no cuentan hasta el primero desde la nave (`Session.toShip`); el sitio exacto dentro de la nodriza
    llega con `CMap` (`NetMap.mother`, `GalaxyApp.mpMother`, mirado con `ServerWorlds.motherSpot`). En multijugador
    `writeSave` no manda nada (F5 sigue avisando; el autoguardado de 2 min no hace nada) y `GalaxyApp.mpSendLast` manda lo
    último antes de `CBye` y al ocultar la página web. Quitados `clientRecord`, `recordRate`, `pendingRecord`, `applyRecord`,
    `ServerAnticheat.recordPlace`, `RECORD_MAX`, `RECORD_ZIP_MAX`, `SaveData.forServer` y `serverEncode`; `CheatChecks.SAVE`
    ya no se detecta, pero sigue en `CheatChecks.ALL` para las entradas viejas del registro. `Msg.CLIENT_FRAME` pasa de 1 MiB
    + 64 KiB a 68 KiB (`SHIP_ZIP_MAX` + 4 KiB: el mayor mensaje de cliente es ahora `CSaveShip`, 67148 bytes). Dev
    `mp serverplace ID`, NetTest `--sans-sauvegarde` (`noSaveTest`), guiones `mp_sans_sauvegarde_host/guest`.
  - 355: `build/server.js` y `build/web` reconstruidos con los PR 349 y 350.

## Qué falló y cómo se resolvió
| Problema | Causa | Solución |
|---|---|---|
| Sin permisos de administrador | no se podía instalar Haxe | zips portables en `tools-portable/`; `haxelib` con Neko portable |
| Haxe prohíbe el paquete `flash` | restricción de plataforma | `--macro allowPackage('flash')` |
| El generador de Luna no terminaba en HashLink | el último `-cp` gana: usaba `mt.Rand` Int en vez de Float | copia de `mt.Rand` con la variante Float, colocada al final del classpath |
| Autumn/Mars distintos de Flash | `Array.sort` de Flash es inestable (quicksort) y HashLink es estable | `gen/FlashSort.hx` reproduce el algoritmo de Tamarin |
| `Reflect.field` en enums daba null | solo funciona en Flash | `Type.createEnum` con `#if flash` |
| Flash standalone "no hacía nada" | pasaba la ruta del SWF entre comillas; además `trace` de Haxe pinta en pantalla y `System.exit` está bloqueado | ruta sin comillas, `flash.Lib.trace`, sin `exit`, trabajo por tandas (límite de 15 s por script) |
| `JIT ERROR 128` de HashLink | función con 14 argumentos decimales | pasar un array |
| Todo se veía inverso (giro, A/D) | Heaps usa coordenadas zurdas | invertir signos |
| Las hojas no chocaban | usaba "opaco" en vez de `Block.collide` | usar el atributo `collide` del bloque |
| Fondo negro, planeta flotando | solo era un render | domo de cielo + shader de niebla con los 3 colores originales de cada bioma |
| Cámara del menú en zigzag | la altura seguía cada árbol | tabla de alturas precalculada, la mejor de 11 rutas, más lenta |
| "?" en "Generando…" | la fuente no tiene el carácter "…" | tres puntos normales |
| Nieve corría al girar, luego pegada al jugador | el modo de partículas GPU rota un offset grande; la versión 2D no reaccionaba al movimiento | copos con posición fija en el mundo, proyectados con la cámara y ocultos tras el terreno |
| Movimiento inventado (Shift, vuelo) | no existía en el original | copia fiel de `Hero.doMove`/`moveHero`; correr y vuelo eliminados |
| Filtro de seguridad bloquea comandos | falso positivo de "Remove-Item" | usar las herramientas Edit/Write y evitar `//` en comandos PowerShell |

## Ver el juego original en marcha (referencia visual)
`port/dev/orig_flash_shot.ps1` abre un SWF original (por defecto el explorador `fla/explore/swf/explore.swf`) con `flashplayer_32_sa_debug.exe`, pulsa "Continuar" en los
avisos de error del reproductor y guarda capturas SOLO de la ventana del reproductor (PrintWindow); admite clics (`-Clicks "880,225;..."`). Nunca capturar la pantalla completa.
El explorador original arranca en modo depuracion dentro de un sistema solar (`PInSystem(5)`); saliendo por el borde con clics se llega a la vista del sector.

## Explorador (portado desde `fla/explore`)
- `port/shim/flash/*`: `BitmapData` por software (ruido, Perlin, filtros, mezcla), `geom`, `filters`, `Sprite/Graphics` minimos. OJO: `getPixel32` devuelve `UInt`; restar con UInt da valores enormes: convertir a `Int`.
- `port/explore/`: `ExpRoom` (generacion de fondos: copia de `Room.hx`), `ExpData` (datos offline), `Explorer` (vista del sector con paralaje, sistemas, nave, viaje con clic).
- Hecho: vista del sector (fondo, sistemas, cursor, viaje), tu nave renderizada desde arriba en 32 fotogramas (`Ship.captureFrames`), vista del sistema solar (sol, orbitas, planetas con
  ventana, rocas, anillo de salida, calor del sol), transiciones con fundido a negro y aterrizaje (de momento cada planeta crea una partida nueva).
- Datos: `ExpData.ExpOffline` copia `exp.OfflineData` del original sin servidor: TODOS los sistemas abiertos (los candados de `Main.hx` eran solo datos de prueba) y planetas sin explorar ("Escanear" y luego aterrizar).
- Universo guardado: HECHO (`SaveInfo.uni`: semilla del sector, planeta actual, posicion de la nave en el mapa, planetas visitados con sus cambios). El mapa empieza junto al planeta inicial y,
  al volver de un planeta, la nave aparece junto a ese planeta en su sistema.
- En el espacio (desde la v0.4): al despegar el planeta se descarga (`GalaxyApp.buildExplorer`) y la partida queda en `spaceInfo` con
  `uni.space = true` y `uni.ship` (punto del sector). Guardar en el mapa escribe eso con miniatura del mapa; al cargarla se genera el
  planeta solo para `Ship.captureFrames` y se abre el mapa (`finishLoading` -> `toSpace`). Del mapa se sale aterrizando.
  `Space.hx` es la base de las reglas del viaje (combustible, candados, misiones...): recibe despegue, distancia recorrida
  (`uni.traveled`), cambios de sistema, aterrizaje, candado y acoplamiento; hoy solo cuenta la distancia.
- **PENDIENTE (lo siguiente, pedido por el usuario, el 15/10/2026): hacer las transiciones IGUALES al original.** Hoy solo hay un fundido a negro. Leer y portar de `Manager.hx`:
  1. **Entrar al sistema solar** (`gotoSolar` con `anim`, lineas ~1412-1595): `hyperjumpFx3D` (10 lineas de particulas que convergen en la nave + `novaFx` que se absorbe) y luego `zoomAnim` de 1300 ms:
     lineas de hiperespacio (`makeHyperspacePart`) entre el 10 % y el 60 %, destello de calor (`burn`/`overdriveBurn`), el sistema crece desde un punto (`zoomCache` = `solar.snapshot()`, escala 0.01 -> 1 con `TEase`),
     el sector se aleja (zoom 60 de las capas, alpha 1-t; las entidades zoom 12), las estrellas del sistema (`solarStars`, zoom 0 -> 10) y el fondo cambia de color; al acabar `popString(nombre)` y `hyperjumpArrivalFx(10)`.
  2. **Salir del sistema solar** (`gotoSector` con `anim`, ~1596-1715): `hyperjumpFxHorizontal` + `zoomAnim` de 800 ms (el sistema se encoge a un punto, el sector vuelve con zoom 60 -> 0) + `hyperjumpArrivalFx(6)`.
     **Ademas hoy la salida ocurre demasiado rapido**: el original deja pasar la ULTIMA linea de orbita y un rato despues te saca (la salida se dispara con `d >= exitDist - 30` y destino `td >= exitDist`;
     `exitDist = getOrbitDist(ultimo) + 100`). Mirar esa parte del original en marcha con `port/dev/orig_flash_shot.ps1` (salir por el borde con clics) y copiar el comportamiento y el momento exacto.
  3. **Entrar a un planeta** (`Escanear`/`Aterrizar`): el original oscurece la pantalla (`initMask`, 350 ms), muestra el nombre grande (`popString(p.name, false)`), la barra fina de carga (`showBar`) y el icono giratorio
     (`loading`), y al aterrizar un planeta activo bloquea los controles y llama a `onLand` a los 100 ms.
  Para portarlo hace falta: un gestor de animaciones como `Tweenie` (curvas Bezier: TEase 0,0,1,1; TEaseIn 0,0,.5,1; TEaseOut 0,.5,1,1; TBurnIn 0,1,1,1), un sistema de particulas como `Particle` (dx/dy, friccion, vida, alpha),
  el zoom de las capas (`ExpLayer.zoom` ya existe) y de las entidades, y `snapshot()` del sistema (render de las capas con una vista virtual de 2200x2200 a una textura).
- Hecho despues: particulas del salto y destello de reactores (`Explorer.hx`, `ExpFx.hx`), tienda y hangar. Falta: GPS (flechas) a planetas activos, la "common room" (remolino), el robot comerciante viajando por el mapa y revisar las particulas del motor en marcha.
- El paquete portatil necesita ademas `res/explore_tiles.png` (de `src/G55/fla/explore/gfx/tiles.png`) y volver a generarse con el sintetizador y el explorador.

## Banco de pruebas (`port/game/Dev.hx`, guiones en `port/dev/`)
Solo para desarrollo: `hl galaxy55.hl --script=guion.txt` arranca una partida nueva y ejecuta ordenes (tp, tpl, lookat, set, activate, synth, give, print, map, shot...;
la lista esta en la cabecera de `Dev.hx`). `port/dev/devrun.ps1 -Script port/dev/synth.txt` lo lanza y muestra la salida. Ejemplos: `zones.txt`, `map.txt`, `synth.txt`.
Desde los PR 17-30 de Cornor923 (cambio del port), `devrun.ps1` lanza `galaxy55.exe` (con `hl` de reserva), hay `print palette` y `print time`, y cada arreglo trae su guion (`creative_oxygen`, `hielo_bajo_agua`, `palette_hint`, `palette_focus`, `olas_bloque`, `muerte_nave`, `hangar_vida`, `mother_save`, `play_time`, `map_ship_color`, `map_ship_angle`, `map_ship_center`).
Los guiones esperan con `waitfor sector|window|mother|map|planet|ready [max]` cuando el tiempo depende del PC (viajes, cargas,
acoplarse al robot); `wait N` solo para tiempos fijos.
PR 31-51 de Cornor923 (2026-10-22, del original salvo lo marcado como cambio del port): temblor, turbo minero, vida en la
nave, bomba exotica, Mayus+K con fundido blanco, altura de los ojos (`GameView.viewZ`), FOV y cielo bajo el agua, bajada del nivel
del mar (`World.reduceWater`), trozos del laser, cielo estrellado, mipmaps, detalles (marco, bloques soltados, iconos, barra), F2,
F, sonido de rotura, cantina no modal, rayo de aterrizaje, hangar sin liquidos, con soportes y excavacion rapida. Detalle en TRASPASO.
PR 52-59 de Cornor923 (2026-10-22/23, cambio del port): menu de inicio con lista de partidas y formulario por modo (54),
tutorial de aventura en el espacio (58: `Tutorial.hx`, `TutoGuide.hx`, `TutoText.hx`, `SaveInfo.tuto`, anadido del port),
sin atajo a la nodriza en el ordenador (52), flecha '<' y Ciudad muerta en el mapa (53), sin temblor en caidas en creativo (55),
puertas abiertas en el hangar (57), arreglos perdidos de los PR 31-51 (56), `devrun.ps1` sin robar teclado ni mando (59).
PR 87-94 de Cornor923 (2026-11-05): `kub ...` y `print kub|kubdata` (Base de datos ESCorp), `comet force|time|speed|stats`,
`print comet` y `--all-comets` (cometas), `breakl` (romper en coordenadas locales de la nave), `--frametime=MS` (umbral de los
fotogramas lentos y tiempo de arranque) y `--lighttime` con la suma Adler-32 de la luz.
PR 96-112 de Cornor923 (2026-11-06/11): `print kuborder` (orden de la Base de datos), `print shelf` (estante del robot),
`fadelog on|off` (fundido de la bomba y destellos por segundo), `savecopy`, `unknownsave` y `print unknown` (bloques
desconocidos; `devsaves` borra también las copias de prueba), `contracts ...` y `print contracts`, `print roll N` (recetas al
azar), `print icons` (iconos que quedan y hechos), y para el editor de kubes `kube tile|zoom|view`, `tap` y `mouse X Y down|up`.
PR 116 y 118 (2026-11-12): `print ids` (bloques distintos y ids locales > 255), `keyrow ACCION CASILLA` (pantalla de teclas),
`print keys`, `print keyinfo`, `print tutotext TECLA...`; `tap`/`press` conocen también `delete`, `alt`, `f2` y `f5`.
PR 127-143 (2026-11-13/17): `print saves` da `version=` y `devsaves` crea desde la 4.ª partida una de la 0.7 y otra sin
versiones (127); `edkube import|make|fill|delete|clear|refresh`, `kube:ARCHIVO[/variante]` donde se espera un bloque,
`print edkubes` y `print edsave` (129); `genversion N`, `print gen` y `hl port\out\gen.hl --check port\headless\gen_ref.txt`
(143).
PR 145 y 146 (2026-11-22): `runall.ps1`, `devrun.ps1 -OutFile -Shots`, `find ship|anomaly N|NOMBRE|shore`, `tuto spot N`,
`bench`, `--loadtime`, `--nothread`, `--gencheck` y `--blockcount`; GenMain `--profile|--steps|--compare|--census|--locality|
--allstructures|--fuzz|--registry`; `savetool.hxml` (`SaveTool dump`) y `savetest.hxml` (`SaveTest`, necesita `GALAXY55_DATA`).
PR 150-175 (2026-11-22/29): `escorp hexalite N` y `storage invcharge hexalite N` (151, antes `bonus`), `print kub` con
`desplazado=` (153), `print charges` con `aviso=` y `avisos=` (155); multijugador (156): `mp host PUERTO [adventure]|join PUERTO
[contraseña]|joinat HOST PUERTO|say|pm|admin|mode|give|leave`, `waitfor mp|mpend|mpforeign|mpremotesN|mpplayersN|mpchatN|mpgrantN`,
`print mp`, `print remotes`, `--fixeddt`, `--mpprof`, `--mpseed`, `--rngseed`, `port/dev/multirun.ps1`,
`port/headless/net_test.hxml` (`NetTest`, `--soak=S`) y `crypto_test.hxml`; `helptext old` y `print helptext` (157);
`rowact N ACCION` y `waitfor mapready|mponN` (159); `date AAAA-MM-DD|MM-DD|off`, `--date=` y GenMain `--events` (161);
`print anomalies` (162); `upgrade ID [N]`, `upgrade buy|on|off ID`, `buoys N`, `print buoys` y `deathdrop oldship dx dy Bloque
n` (164); `kube px X Y [N]` (167); `print kubmakes Bloque` (168); GenMain `--liquidos` (170); `print mallas` (172).
PR 177-195 y lote Eternaltwin (2026-12): `kub desc Bloque idioma TEXTO` y `print kubdesc Bloque` (178), `expinfo` y
`explabels [DESDE N]` (188), `--packedicons` (189), `die <causa>` y `print chat`, `pseudo NOMBRE`, `waitfor mpsaidTEXTO`,
`waitfor mpatX`, `print players`, `mp invite|servervisit|accessopen|jointuto|fakestats`, `waitfor mpadminrowsN`,
`kubeinvite`, `print kubeshapes`, `toast TEXTO`, `print toast`, `uifit`, `buttonk`, `ask` y `giftnotice` (lote Eternaltwin);
`port/headless/NameTest.hx`, `KubDescTool`, `WsBots` (`ws_bots_node.hxml`), `RemoteTest` y `port/dev/ui_fit.ps1`.
PR 228-349 (2026-12-13/18): `shipmenu [botón]` (233), `snowtime S|off` (243), `boot print|shot` y `--syslang=xx` (246),
`webwheel`, `print wheels`, `waitfor wheelsN` y `rueda_sdl.ps1` (248), `print kub` con `cerca=` (249), `press mousemiddle`,
`mp creative SLOT Bloque N`, `mp serverinv ID` y `web_clic_central.js` (251), `autosave` (255), `print shipsig` y
`mp servership` (256), `print join` (258), `waitfor mplaser|partsN` y `print parts` (260), `mp sync ID` (263),
`port/mine_families.hxml` (265), GenMain `--bosquet` (266), `mp chat TEXTO`, `--genversion=` y `--events=` (268),
`waitfor toasttext` y `GALAXY55_IDLE_SECONDS` (269), `print chest` y `mp lag MS` (270), `perf start|stop`,
`print meshstats|meshhide`, `chunksort` y `--nochunksort` (276), `shipat` (310), `mp fakecontracts ID N` (347) y
`mp loose ID Bloque N` (349); NetTest `--anomalias`, `--cantinas`, `--rejoindre`, `--eco`, `--commandes`, `--inactividad`,
`--posiciones`, `--kubes`, `--cesiones`, `--ajeno`, `--hospedar`, `--limites`, `--fuera`, `--acciones`, `--partida`, `--mar`,
`--contrasena`, `--archivos`, `--sintetizador`, `--registros`, `--opciones`, `--parches` y `--sauvegarde`; `WsFloodTest`
(`ws_flood_test_node.hxml`).
PR 350-358 (2026-12-18/20): `mp servermap|serverlife|servertuto|serverplace ID` (lo que tiene el servidor del anfitrión del
jugador ID: mapa, vida, paso del tutorial, sitio y si falta escribirlo), NetTest `--sitio`, `--carte`, `--vie`, `--crafts`,
`--base`, `--tuto` y `--sans-sauvegarde`, guiones `mp_carte_*`, `mp_vie_*`, `mp_tuto_paso_*` y `mp_sans_sauvegarde_*` (con
`multirun.ps1`).
Los ganchos antiguos `--screen=... --craft --at=...` siguen funcionando, pero para pruebas nuevas se usa Dev.

## Paquete de prueba (HECHO: zips con `package.ps1` y pre-releases en GitHub desde la v0.4; plan original de octubre de 2026)
Crear un **zip portátil** (no instalador todavía) y publicarlo como **pre-release** en GitHub Releases (no dentro de `main`):
- Contenido: `hl.exe` y DLL de HashLink, `galaxy55.hl`, los gráficos del original que lee el juego (`texture.png`, `hud.png`, `hud_jetpack.png`, `digger.png`,
  `icons.png`, `lazer*.png`, `ship_halo.png`, `door.md`) en una carpeta `res/`, un `jugar.bat`, `LEEME`, `NOTICE` y licencia.
- El juego lee hoy esas imágenes con rutas relativas `src/G55/fla/client/gfx/...`: hay que moverlas a una ruta configurable o relativa al ejecutable y
  **probarlo en una carpeta vacía** (sin el repositorio) antes de publicar.
- En la descripción: lista de errores conocidos, aviso de que el formato de las partidas puede cambiar entre versiones, y que la versión Flash es hoy la más completa.
- Un instalador `.exe` vendrá después, cuando haya menos errores. No empezar sin que el usuario pruebe el zip.

## Pendiente antiguo (plan de octubre de 2026, en gran parte hecho: nave, tienda, hangar, explorador, agua, vida y oxígeno; la lista al día es [`PENDIENTES.md`](../PENDIENTES.md))
1. **Nave** (parte 1 hecha: aparecer, teletransporte, ordenador, puertas; parte 2a hecha: **sintetizador** con `CraftEngine` del original, vista previa del
   resultado, texto de la receta en pantalla y fabricar con el ordenador del sintetizador; probado por hook `--craft`/`--craftgo`, falta probarlo con ratón y
   teclado reales). Falta: **tienda ESCorp** (`Game.openShop`, créditos) — idea del usuario (a hacer DESPUÉS del explorador): naves de comerciantes (robot) que dan vueltas por las galaxias del mapa, entrando y saliendo de planetas; al pulsar una, nuestra nave la sigue; al llegar a su lado aparecemos en el espacio dentro de nuestra nave y la puerta se conecta a la nave del robot, donde está la tienda. A decidir luego: una nave fija o varias con vendedores distintos, y si el vendedor se va o espera mientras lo seguimos. Orden nuevo: explorador → nave del robot/tienda → hangar, y el menú "despegar" que llevará al explorador.
2. **Hangar** (`EditShip.hx`, `net/EditShip.hx`): editar los bloques de la nave y validarla (hermética, motores, ordenador, teletransportador...).
3. **Explorador / mapa de estrellas** (`fla/explore`, `Manager.hx` + `Room.hx`) — EN CURSO (ver la sección "Explorador" más arriba). Hecho: sector, sistema solar, planetas con ventana, nave 3D,
   universo guardado (`SaveInfo.uni`), aterrizar y volver junto al planeta. **Falta, por orden (lo pidió el usuario: "tiene que ser igual al original"):**
   a. **Entrar al sistema solar** (`Manager.gotoSolar` + `hyperjumpFx3D` + `zoomAnim`, 1300 ms): partículas de líneas que convergen en la nave y `novaFx`; el sector hace zoom
      (capas `zoom` 0→60 con alfa 1→0, entidades zoom 0→12) mientras `makeHyperspacePart` lanza líneas desde el centro entre t=0.10 y 0.60; el sistema crece desde un punto (`zoomCache` = `solar.snapshot()`,
      escala 0.01→1, TEase, empieza a los 10 %), las estrellas del sistema hacen zoom 0→10 con alfa 0→1, fondo `setBg` con fundido, `overdriveBurn` (destello de color, alfa 0→0.7→0) y al final
      `popString(nombre)`, `hyperjumpArrivalFx(10)` (líneas rectas + nova) y `centerView`.
   b. **Salir del sistema** (`gotoSector` + `hyperjumpFxHorizontal` + `zoomAnim`, 800 ms): hoy es demasiado rápido. En el original el borde del sistema NO te saca al instante: dejas pasar la
      última órbita y, pasado un rato, te saca (revisar `Manager.main`: `d>=exitDist-30 && td>=exitDist` con `exitDist = órbita más lejana + 100`; probablemente la nave tiene que frenar/seguir hacia el
      anillo de salida durante un tiempo; comprobar con el original en marcha, ver "Ver el juego original"). Luego el sistema se encoge a un punto (zoomCache 1→0.01, TBurnIn), el sector hace zoom 60→0.
   c. **Aterrizar** (`Manager.sendAction(ALandPlanet)` y el flujo de "Escanear"): fundido a negro, `popString(nombre)` grande sin desvanecerse, barra de carga fina (`showBar`), icono de carga que gira
      (`loading`), y al terminar entrar al planeta. Hoy solo hay una barra provisional.
   d. Utilidades que hacen falta para a, b y c: un `Tweenie` (curvas Bézier: TEase 0,0,1,1; TEaseIn 0,0,.5,1; TEaseOut 0,.5,1,1; TBurnIn 0,1,1,1), un `Particle` (dx, dy, fricción, vida, `onUpdate`),
      `novaFx` (círculo blanco con brillo interior y desenfoque) y la "common room" (`generateCommon`, remolino `makeMaelstrom`), más GPS a planetas activos y reactores de la nave.
   e. Opcional más adelante: sonidos, "energía" de la nave.
4. Después, ideas guardadas por el usuario (no empezar antes de 1-3):
   - **Agua que se mueve**: primero el flujo del original (`Process.hx`: inundación del mar con `updateFlood`, líquidos con `BFPropagate`
     como cascada y lava, cubrir/descubrir hierba, plantas que se rompen al quitar el suelo; hay que portar `Process.onSet` entero),
     luego niveles de altura al estilo Minecraft (cada paso lateral baja la altura de la superficie; la columna que cae va llena)
     y una textura de agua animada.
   - **Fallos a corregir (avisados por el usuario, en el bioma de invierno y al excavar):**
     1. Al romper un bloque el original hacía una animación de partículas (`render.parts.doBreak`, `Particles.hx`); falta.
     2. El bloque suelto en el suelo gira demasiado rápido (`Drops.hx`, `setRotation(d.time * 6)`); copiar la rotación de `Render` para `Dummy`.
     3. Las hojas del abeto (`BWinterLeaves`, "Touffe de sapin") sueltan material. En los datos originales no tienen `BFNoDrop` ni `BFDropChance`, así que según `DataGen.hx` sí se recogían; el usuario recuerda que no. Comprobarlo en el juego Flash (reproductor en `Downloads\ruffle...\flashplayer_32_sa_debug.exe`) antes de cambiar nada.
     4. No se pueden romper las cosas colgadas de los árboles (estalactitas/colgantes, `BFDetail`, p. ej. `BIceStalactite*`, enredaderas) ni la planta del suelo: `GameView.blocking()` descarta los `BFDetail`. El original sí los apuntaba (se rompen con la mano vacía).
     5. Hay bloques blancos en el bioma de invierno (cubos de color blanco liso, sin textura): mirar qué bloque es (¿casilla de color de `Atlas`, p. ej. `BCascadeSource`/`BIce`, o `BWinterWall`?).
     6. La curvatura del planeta se nota demasiado (`curve = 2/tamaño` en `World`/`Sky.FogShader`); reducirla un poco (valor o opción) y comparar con el original.
     7. Los cristales verdes que sueltan las plantas (cargas, `BTSprite`: `BYellowCharge`, `BBlueCharge`, `BBonusCharge`...) se ven demasiado anchos al caer: en el original son sprites que miran a la cámara (`Builder.addBufferBlock`, caso `BTSprite`), no la cruz de modelo que dibuja `Drops`/`IconMesh`.
     8. El agua se congela al tocar hielo: el usuario lo mencionó "por cierto"; confirmar si es lo esperado (en `Process.onSet` solo `BFreezer` congela) o un fallo, y portar la lógica al hacer el agua.
     9. La capa 0 (roca madre, mirada desde abajo) se ve como un plano liso lila con un círculo oscuro: revisar texturas y luz de `BBedrock` en `z=0`.
     10. Borrar una partida desde el menú no funciona (`GalaxyApp`, pantalla de cargar partida; revisar `SaveData.delete` y que se refresque la lista).
     11. Luz mal en los bloques que no son cuadrados (`BTReduced`, `BTExtended`, modelos...): el brillo de las caras o del vértice no coincide con el de los cubos vecinos; revisar `addQuadL`/`NOLIGHT` en `World.hx` para esos tipos.
     12. El bloque de fuente de cascada (`BCascadeSource`) puesto en la nave no se puede quitar (en la zona del sintetizador). Mirar `GameView.mine`/`pick` y las reglas de `inCraft` para bloques activables o con `toggle`.
     13. Al fabricar en el sintetizador no desaparecen los bloques con los que se fabrica: hoy, si el inventario aún tiene esos bloques, se gastan los del inventario y los puestos en la zona se quedan (así lo hace `ShipLogic.activateBlock` del original: `hasInv`). Decidir si se copia tal cual o se cambia a gastar siempre los puestos en la zona (parece lo esperado por quien juega).
   - (HECHO en la v0.2, `Hand.hx`) **Ver en la mano el bloque elegido** (el original dibuja el bloque en `Render.hx`, `drawBlock(block, curLight)` con `curLight` suavizado; hoy solo se ve en la barra).
   - **Opción de calidad** (distancia de dibujado, caras de las hojas) para PC lentas; el valor por defecto sigue siendo la mejor calidad.
   - (HECHO) Vida, daño, curación, oxígeno y lava; bloques activables, cofres, `BFTransform`; sonido; partículas al romper. El Shed (bioma `BIShed`) no es un planeta: es el cobertizo del hangar (`Hangar.hx`); la Ciudad muerta se quitó (PR 182).
5. Decidir SDL (actual) o DirectX; empaquetar como instalable; multijugador y Steam.
   - (HECHO en la v1.1, PR 189: https://galaxy55.eternaltwin.org) **Versión web** (Heaps JS/WebGL; pedida por la comunidad de Eternaltwin). Trabajo: sustituir `sys.io.File`/`sys.FileSystem` por recursos incrustados o descargados; guardados en localStorage/IndexedDB; versión JS del shim `flash.Memory`; ratón bloqueado, mando y pantalla completa con APIs del navegador; comprobar los filtros por software del explorador y `Ship.captureFrames`. Riesgos: velocidad y memoria de la generación de mundos en JS, y los ~5 s de generación del explorador.
6. (HECHO el 2026-10-14) Fusionar `port-hashlink` en `main` ("hacerlo oficial"); la rama `port-hashlink` se borró el 2026-11-12.


## PRs 130-139 (2026-11-16, cambio del port)
Acoplados en `main`. El ordenador de a bordo queda: Despegar, Modificar, Almacen (132), Contactar con la ESCorp (139: Comerciar,
contratos y mejoras), Base de datos, Licencias, Cerrar. Detalle del conflicto en `port/TRASPASO.md`.

## Cómo retomar
    . ..\tools-portable\env.ps1         (Haxe 4.3.7, HashLink 1.16, Neko)
    haxe port\game.hxml                 compila el juego
    port\jugar.bat                      lo abre
Verificación de generadores: `haxe port\headless.hxml` y `haxe port\headless_flash.hxml` (comparar hashes).
