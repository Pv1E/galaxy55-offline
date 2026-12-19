# Traspaso para seguir en otra PC (2026-10-16, al día el 2026-11-12)

Léelo entero antes de tocar nada. El usuario es **Pvie** (Pv1E en GitHub): habla español,
quiere respuestas cortas y sin emojis, y que se **copie el original de Motion Twin, sin inventar**. Lo que añadimos nosotros se marca como
"cambio del port" o "añadido del port".

## Dónde está todo
- Repo: https://github.com/Pv1E/galaxy55-offline. Se trabaja solo en la rama `main` y se sube con `git push origin main`
  (la rama `port-hashlink`, copia de `main`, se borró el 2026-11-12). Licencia CC BY-NC-SA 4.0.
- Resumen técnico largo del port: `port/RESUMEN.md`.
- La versión Flash (con `client*.hxml`, `build.*`, `release/`, `libs/heaps`, `libs/format_old`) vive solo en la rama `flash`:
  se quitaron de `main` el 2026-10-26 porque el port no los usa. `src/`, `libs/libs-haxe*`, `stubs/`, `tools/` y `data/` se quedan.
- Lista de lo que falta: `PENDIENTES.md` / `TODO.md`.
- Errores conocidos: `ERRORES.md` / `BUGS.md`.
- Novedades: `CHANGELOG.md`.
- El zip trae también `claude-memoria/`, las notas de la PC anterior: preferencias del usuario y datos del entorno.
  Cópiala a la carpeta de memoria del proyecto en la nueva PC si quieres que se cargue sola.
- `nave-hades-atlas-2-0.zip`: el mapa de Minecraft con la nave nodriza. La hizo un amigo de Pvie, que dio permiso y no pide créditos.

## Entorno
- Haxe 4.3.7 + Heaps (rama main) + HashLink 1.16. Compilar: `haxe port\game.hxml` → `port\out\galaxy55.hl`. Jugar: `port\jugar.bat`.
- En la PC anterior las herramientas eran portables (`tools-portable\env.ps1`). En otra PC, instala Haxe/HashLink y las librerías
  siguiendo `port/README.md`.
- Banco de pruebas: `powershell -File port/dev/devrun.ps1 -Script port/dev/<script>.txt -Data <carpeta vacía> [-Extra "--creative"]`.
  Las órdenes de los scripts están en `port/game/Dev.hx`: `ship`, `tp`, `look`, `set`, `shot`, `print`, `shop`, `buy`/`sell`,
  `hangar`, `hangarexit`, `mothership`, `chestclick`, `settop`...
  Las capturas quedan en `port/out/`. `port/dev/sheet.ps1` las junta en una hoja.
- Normas del usuario:
  - nunca capturas de toda la pantalla;
  - no bajar la calidad visual por la PC lenta de desarrollo (no tiene GPU ni audio);
  - el usuario hace los inicios de sesión;
  - confirmar antes de publicar nada (releases, Discord).

## Hecho en esta sesión (después de la v0.2)
1. **Tienda del robot** (`Market.hx`, `Shop.hx`):
   - créditos en la partida (empiezas con 500); precios propios del port por rareza (en los datos del original casi todo valía 100);
   - el robot **nunca se queda sin nada**;
   - comprar mucho sube el precio, con tope x2 y compartido en el sector (pensado para el multijugador);
   - vender mucho de lo mismo baja lo que te pagan hasta 0, y esa bajada es **personal**; con precio 0 avisa
     "el robot ya tiene demasiado de esto";
   - todo se recupera a la mitad cada 10 min de juego;
   - la ventana muestra todas las casillas del inventario;
   - de momento se abre desde el ordenador → "Comerciar".
2. **Luz:** las caras de bloques reducidos (hierro) que tocaban otro bloque opaco salían negras. Arreglado en `World.addQuadL`.
3. **Bloques que no devolvían nada al romperlos** (BFNoDrop): turbo minero, tornillos, lámpara de minero, nitrógeno, hielo,
   roca helada, tinte muerto. Ahora se recuperan (`PortRules.hx`).
4. **Cantina de ESCorp = cofre de 4 casillas**, copiado de `ent/Chest.hx` (`Chest.hx`):
   - clic coge/deja, Mayús la mitad, Ctrl una;
   - se guarda en la partida (`chests`); al romperla suelta lo que tenía;
   - no es modal, como el original: el juego sigue (sin saltar ni láser, `GameView.actionKeys`) y se cierra al alejarse más
     de 0,5 de donde se abrió (`Chest.far`); con el cursor libre, arrastrar fuera de la ventana mueve la vista.
5. **Hangar** (`Hangar.hx`, copia de `EditShip` y `net/EditShip.initLevel`):
   - cobertizo, zona de 17x17x14 y validación completa con los mensajes del original;
   - se entra desde ordenador → "Modificar la nave" y se sale pisando las casillas de teletransporte;
   - la nave editada se guarda (`shipData` en base64) y la usan el planeta y el mapa;
   - en el hangar se usan los bloques del inventario.
6. **Opciones:** "Ayuda en pantalla" activable; la primera vez que se abre el juego se elige el idioma.
7. **Nave nodriza:**
   - Pvie no quiso mis diseños generados. Ahora es la **nave Hades**, importada de Minecraft a escala 1:1
     (113x347x63, mundo de 384x384).
   - Conversor: `port/tools/mc2g55.py` (+ `mcread.py`), que lee mundos Anvil 1.16+.
     Uso: `python -I port/tools/mc2g55.py "<carpeta del mundo>" src/G55/fla/client/gfx/mothership.bin`.
     La tabla de bloques está en el script.
   - Bloques nuevos del port, añadidos AL FINAL de `BlockKind` (en `Common.hx` y `DataGen.hx`): `BMotherHull`, `BMotherPanel`,
     `BMotherDark`. Sus texturas grises se generan en `Atlas.motherTiles`.
   - Cielo de espacio con nebulosas, galaxias que giran, estrellas de colores y estrellas fugaces (`Sky.makeSpace`).
   - Se visita acoplándose al robot en el mapa; el atajo del ordenador "Visitar la nave nodriza (prueba)" solo sale con `editar_nodriza.bat`. Mayús+K vuelve. Nada se guarda dentro.
   - `Mothership.hx` conserva el diseño generado antiguo como reserva, si no hay `mothership.bin`.

## PRs 130-139 acoplados (2026-11-16, cambio del port)
- Acoplados en orden 130..139 sobre `main` (que ya tenia 126-129). Solo choco 139 en `GalaxyApp.hx` (buildComputer, openComputer):
  se deja el boton Almacen de 132 y Comerciar/Contratos quedan solo en el submenu "Contactar con la ESCorp" de 139
  (n = 6 botones + Pilotar + Nodriza, mismo alto bh). Se quitan `computerTrade` y `computerContracts`.
- `Dev.hx`: 136 y 138 anadian cada uno la orden `charge`; se deja la de 136 (la de 138 quedaba inalcanzable, aviso WUnusedPattern).
- Verificado: compilan SDL y DX; pasan los scripts `port/dev/` de los PRs (cantine_glisser, charge_pile_jetee, molette_boucle,
  mort_conteneur, palette_bonus, palette_charges, partida_opciones, stockage_vaisseau, ventana_clics). 139 no trae script.

## PR de Cornor923 integrados (2026-10-21, cambio del port)
Los PR 17-30 se fusionaron en local en `port-hashlink`, en orden (publicados en GitHub el 2026-10-22). Un solo conflicto: `Dev.hx` entre el PR 20
(`palette`) y el 26 (`time`); se conservaron ambos comandos. Cada PR trae su guion en `port/dev/`. Compila sin errores
(`haxe port\game.hxml`); los guiones de los PR no se han vuelto a ejecutar tras la fusión. El PR 26 incluye el 25.
Cambios: oxígeno en creativo (17), hielo/agua con desplazamiento de profundidad (18, 22), paleta creativa (19, 20),
`devrun.ps1` con `galaxy55.exe` (21), muerte en la nave (23), sin daño en el hangar (24), guardado y tiempo en la nodriza
(25, 26), nave del mapa: color, rumbo y centrado (27, 28, 29), TODO sin "Shed" (30).
Guiones ejecutados tras la fusión (datos en carpeta temporal): todos dan lo esperado. En `map_ship_center` la nave rehecha en el
hangar es más lenta (0.14 en vez de 0.2) y con esperas fijas no salía del sistema antes de buscar al robot, así que `hangarexit`
llegaba con el mapa abierto y fallaba (partida nula; la orden ya lo comprueba). Arreglado con la orden `waitfor` (sector, window,
mother, map, planet, ready), que espera a que pase algo en vez de un número fijo de fotogramas; los guiones del mapa, del robot y
de recargar la usan. `map_ship_center` ya llega a la nave nodriza y vuelve al mapa.

Los PR 31-51 (2026-10-22) se fusionaron en local, en orden; cada uno compila. Conflictos resueltos: `Dev.hx` (cada PR añade
órdenes: se conservan todas y se quitan las versiones viejas repetidas de `print drops`, `msg`, `ship` y `tele`); temblor (31)
con el fundido ya movido tras el teletransportador; turbo (32) + bomba (34) en `process.update`; mar que baja (37) + turbo en la
cabecera de `WorldProcess.hx`; altura de los ojos (39) con el temblor: `VIEW_Z` pasa a `viewZ` en el láser, el apuntado,
`inWater` y el turbo, y el fundido de la bomba conserva el `dz` del anterior (`Process.hx:249`); F (45) y cantina no modal (47):
con la cantina abierta F no cambia nada y no sale la ayuda; soportes en el hangar (51): `process.update` corre también allí.
Los 20 guiones nuevos de los PR pasan (datos en carpeta temporal).
Tambien pasan los de siempre (espacio, robot2, robot3, mapa_opciones, vida, hangar, map_ship_center, play_time, mother_save,
muerte_nave). No lanzar dos `devrun.ps1` a la vez: los dos escriben `port/out/dev_out.txt`, las salidas se mezclan y uno
puede quedarse colgado.

PR 52, 53 y 55 se fusionaron en GitHub (2026-10-22). Los PR 54, 56, 57, 59 y 58 (2026-10-23) se fusionaron en local en ese
orden (el 58 lleva dentro el 54). Conflictos solo en la cabecera y en `waitfor` de `Dev.hx`: se conservan todas las órdenes
(`menu`, `ground`, `blockl`, `newgame`, `tuto`...). La orden `newgame` (PR 53) pasa ahora el formulario a Creativo antes de
tocar el bioma, porque desde el PR 54 el bioma solo se elige en creativo (cambio del port, aviso de Cornor en el PR 54).
Compilan SDL y DX.
Comprobado que no se pierde nada: por cada PR, cada línea que añade está en el resultado (salvo las que otro PR cambia a
propósito: el 58 reescribe `startNewGame` del 54, y las líneas de ayuda de `print` se juntan en una). Pasan los 20 guiones de
los PR y los de siempre (turbo, espacio, hangar, vida). El botón "Saltar el tutorial" (58) cabe en el ordenador de a bordo ya
reducido por el 52. Por qué `Dev.hx` choca siempre: todos los PR salen de la misma base y añaden su orden en las mismas líneas
de la cabecera (lista de ayuda tras `pause`) y del `switch` de `waitfor`; git no sabe qué orden poner y para. Se resuelve
dejando todas. En los PR 31-51 se perdieron arreglos al resolver así (los recuperó el 56); por eso ahora se comprueba línea
por línea con un script.
Mientras tanto Cornor fusionó él mismo en GitHub los PR 59, 56 y 57 (2026-10-23). Su fusión `01fbe7c` dejó rota una línea
de `Dev.hx` (`var mining`, se perdió `power`) y volvió a repetir la ayuda de `print`: `main` no compilaba. Arreglado al juntar
`origin/main` con lo local; compilan SDL y DX y pasan `hangar_porte`, `nave_porte`, `fov_agua`, `tuto_espacio`.

## Pilotar la nave (2026-10-26, añadido del port, rama `pilotar-nave`)
Idea de Pvie hablada con Cornor (Cornor se queda con los cometas). En el ordenador de a bordo, "Pilotar la nave" la mueve sobre
el planeta en X e Y (Z fija: bajar chocaría con el planeta, que llega a 128; subir obligaría a cambiar `SHIP_Z` en unos 60
sitios). Sin gasto. Solo en planetas jugables: no en la nave nodriza (su ordenador sigue devolviendo al espacio), el hangar, el
tutorial ni durante un fundido. Detalle técnico en RESUMEN. Probado con los guiones `pilotar*.txt` (datos en carpeta
temporal): menú, Esc y E sin pausar, borde del planeta, guardar a mitad de vuelo y recargar, hangar, despegar y aterrizar,
nave nodriza, tutorial, francés, sintetizador tras mover. Compilan SDL y DX; hashes de los 4 mundos iguales.
Sin probar: con mando de verdad, en la ventana DirectX, y viajar a otro planeta y volver al primero (el código es el mismo
que aterrizar en el mismo). Aún no está en `main`: Pvie lo prueba y Cornor lo revisa antes.
Primera prueba de Pvie: la nave no giraba hacia donde iba y el movimiento era tosco. Ahora tiene inercia, gira hacia donde va,
se inclina en las curvas y aterriza sola con suavidad (detalle en RESUMEN). El giro es solo visual: girar la nave de verdad
(sus bloques, cofres, sintetizadores y el guardado) en pasos de 90 grados se podría hacer más adelante, pero toca mucho.
Segunda prueba de Pvie: el haz molestaba en vuelo. Ahora se desvanece a toda velocidad y vuelve al ir despacio, al pararse y
al aterrizar (opción elegida por Pvie entre varias).

## PR 60-63 de Cornor923 integrados (2026-11-02)
Fusionados en local en `port-hashlink`, en orden 60, 61, 62, 63, sin conflictos. Compilan SDL y DX. Pasan sus guiones (datos
en carpeta temporal): `contrats`, `contrats_tuto`, `contrats_json`, `bomb_liquids`, `place_front`, `ventana_neon` y
`fullwindow`. Contenido: contratos de la ESCorp (60, añadido del port; créditos de salida 500 -> 200 al acabar el tutorial),
la lava hace explotar la bomba antigua (61, cambio del port), poner delante de modelos y bloques parciales (62, como el
original) y cara trasera oculta en el marco del cristal (63, como el original). Detalle en RESUMEN. Sin subir aún a GitHub.
Después, 3 fallos de Sekhmet arreglados (altura máxima al poner, apuntar con la cabeza en una fuente de cascada, arena
movediza hueca junto a la cascada) con sus guiones `altura_max`, `fuente_excavar` y `cascada_arena`; pasan también `place_front`,
`hielo_cascada` y `ventana_neon`. La nave que cambia de sitio (ERRORES #15) era el fallo de la v0.4 arreglado en la v0.5 (sitio calculado con los cambios del
jugador); comprobado con `nave_sitio`. Conviene confirmar con Sekhmet qué versión usaba.

## v0.6 (2026-11-02)
Subido a `main` y `port-hashlink` (011ff2e) antes de preparar la versión. Versión del menú, enlaces de los README, changelogs,
ERRORES/BUGS y `port/RELEASE.md` pasan a v0.6. Zips con `package.ps1 -Version 0.6`; probados desde una carpeta vacía (SDL y
DirectX: carga el planeta y los contratos leen `res/contracts.json`). Etiqueta `v0.6`. La release la crea Pvie en GitHub
(pre-release, notas de `port/RELEASE.md`, los dos zips de `port/out/release`).

## PR 64-78 de Cornor923 integrados (2026-11-04)
Fusionados en local en orden; un conflicto en `Dev.hx` entre el 72 (`waitfor jump`) y el 77 (`waitfor system`): se conservan los
dos. El PR 77 avisaba de que, con el 71, la pantalla de licencias también debe dejar correr el juego: añadido en
`GalaxyApp.update` (`currentName == "licenses"`) y comprobado con `port/dev/licencias_vida.txt` (la vida sube 1,6/s). Compilan
SDL y DX. Pasan los 16 guiones de los PR y los de siempre (altura_max, fuente_excavar, cascada_arena, nave_sitio, place_front,
contrats, pilotar, espacio, hangar, vida). El 77 (licencias, añadido del port) lo aprobó Pvie: limita pilotar al planeta principal.
Reportes de Sekhmet aún abiertos: la cascada que se ve opaca, blanca y deformada en su planeta de otoño (vídeo del 2026-11-03;
no se reproduce en las pruebas, Cornor lo mira) y la nave que se movió (lo más probable, partida de la v0.4; si se repite,
pedir su partida: en Linux, `~/Galaxy55/saves/`). Comprobado además que la nave no se mueve con distintas velocidades de carga
ni al continuar desde el menú mientras se genera el planeta de fondo.

## PR 79-86 de Cornor923 integrados (2026-11-05)
Fusionados en local en orden 80, 81, 83, 84, 85, 82, 86, 79. Un conflicto en `Dev.hx` entre el 86 (`mouse` fija la posición de
la ventana, `print mouse`) y el 79 (`mousePos` para `wheel`, orden `kube`, `print kube`): se conservan las dos partes. El 86
no compilaba en DirectX (`sdl.Sdl.getGlobalMouseState` en `print mouse`): se envuelve en `#if hlsdl`. Compilan SDL, DX y
headless. Cambios del port respecto al original: el 85 (en Flash un segundo clic antes de 0,47 s tampoco ponía el bloque), el
82 (ordenador del sintetizador con bloque en la mano y clic derecho) y el 81 (corte de alfa 0.03 en los trozos). El 79 añade
el botón Editor de kubes al menú de inicio (los demás botones bajan una fila).
Pasan los guiones de los PR (herbe_particules, tuto_flecha, tuto_sintetizador, sintetizador_rapido, sintetizador_mano,
ordenador_raton, pausa_raton, kubes) y los de siempre synth y computer_menu; el build DX abre el menú de inicio. Después
(2026-11-05): la línea de ayuda del editor de kubes no cabía en español ni en francés (la última orden bajaba a una segunda
línea; en inglés sí cabe). Se acortan en `Lang.hx` ("Izq./Der.: cara"; "Flèches : face") y caben en una línea en los tres
idiomas (capturas kubes_ayuda_es/en/fr). Arriba y abajo no hacen nada en el editor, así que "Flèches" no engaña. En francés
Ctrl+S sigue siendo "enregistrer" ("sauver" no se dice de guardar en una interfaz) y la línea sigue cabiendo.
Revisión a fondo posterior (2026-11-05), sin regresiones de los PR 79-86: unos 45 guiones (colocar, sintetizador, trozos,
tutorial, ordenador y pausa, mapa, menús, partida) más 14 guiones en BIMoon, BIMars, BIWinterPeaks y BIAcidForest, y pruebas
propias (menú de inicio con teclado, editor de kubes, pausa y ordenador seguidos, clic derecho, recetas en el tutorial).
Arreglado en esta revisión:
- Suelo negro bajo cuatro lingotes juntos en la nave (reportado por Pvie): `World.cornerLight`, cambio del port, solo caras de
  arriba. Comparado píxel a píxel con el build anterior en 9 escenas de luz: solo cambia ese suelo.
- Pruebas: la ventana de prueba salía visible en el centro del escritorio y movía el cursor real (captura del ratón de Heaps).
  Con `GalaxyApp.TEST_RUN` (--script/--shot) se crea en -10000,-10000 y no captura el ratón; por eso fallaba a ratos
  `menu_partidas` (el cursor real daba el foco a otro botón).
- Editor de kubes: nombres reservados de Windows (con, aux...) se guardan con "-kube"; `print menu` con el editor abierto.
Después, aclarado y arreglado: la hierba de Marte sí se apunta; es baja y las plantas se eligen por los píxeles de su
textura (`GameView.modelHit`), así que solo se apunta de 0,1 a 0,4 de altura (barrido de puntos). No es un bug. `herb` ahora
usa una plataforma propia a z=99 y apunta a 0,2 (pasa en otoño, Marte y Luna). `tuto_planeta` usa la nueva orden de Dev
`tuto goin` (dentro de la celda del objetivo) para pisar el rayo: llega al paso 7. `tuto_bandeau` comprobado con un
settings.json `{ "lang" : "es", "showHelp" : false }` en los datos de prueba: sin la ayuda de teclas el recuadro del tutorial
sube bajo el inventario. Ojo: "lang" tiene que ser texto; con un número la lectura se corta y se ignora el resto del archivo.
## PR 87-94 de Cornor923 integrados (2026-11-05)
Fusionados en orden 87 a 91, 93, 94 y por último 92. El 92 (Base de datos ESCorp) iba sobre el 90 (cometas): la base de datos
lista los tipos de cometa. Tres conflictos, todos resueltos conservando las dos partes:
- `port/RESUMEN.md` entre el 88 y el 91: cada uno añade su entrada al final de "Estado actual"; van una tras otra.
- `port/game/GalaxyApp.hx` entre el 88 (`pilotOffered`, `computerPilot`, `showComputer`) y el 92 (`computerDatabase`,
  `computerTrade`): los dos bloques seguidos.
- `port/game/World.hx` entre el 93 (`lighting`, `lightSteps`, `lightTime`) y el 92 (`anomalies()`): la luz primero.
Los dos del 92 se resolvieron en su rama, fusionando `main` en ella. El 94 entra sin conflicto. Compila en SDL con todo. DirectX no
se ha compilado aquí: en el PC de Cornor el hldx portátil es más antiguo que heaps (`dx.Window` sin `NO_ACTIVATE` en
`hxd/Window.hl.hx`), y pasa igual con `main` sin los PR.
Cada PR se comprobó por separado sobre `main` con sus guiones (ver su descripción): `licencias`, `licencias_creativo` (88);
`tuto_despegue` (89); `cometa`, `cometa_terreno`, `hangar`, `vuelta_nave` (90); `arena_movediza`, `creativo_caida` (91);
los cinco `kubindex*` (92); `mother`, `hangar`, `vuelta_nave` y `port/headless` (93); `recuperar_zona`,
`suelto_enterrado`, `drop_rest` (94).
Añadidos del port: 90 (cometas) y 92 (Base de datos ESCorp). Cambios del port respecto al original: 88 (Pilotar la nave ya no
sale fuera del planeta principal), 91 (caer en la arena movediza es como aterrizar; el daño dentro y que desde dentro no se apunte
mirando abajo se quedan como el original, a propósito) y 94 (en la zona del sintetizador y en el hangar todo se suelta; el suelto
enterrado sale por un lado).
A tener en cuenta:
- `res/kubindex.json` tiene que ir junto a los demás recursos: `package.ps1` ya lo copia; un script de compilación propio que
  copie `res/` a mano tiene que añadirlo (sin él la base de datos sale vacía).
- El icono de "nuevo" del 92 es `img/icons/ui/recent.png` de Mush (WebGamesArchives de Motion Twin, CC BY-NC-SA 4.0), sin
  modificar, acreditado en `NOTICE` e incluido en el .hl con `-resource`.
- Partidas antiguas: sin `kub` empiezan con la base de datos vacía (los kubes de la nave ya conocidos) y tienen cometas igual
  (no se guarda nada por cometa).
- `kubindex_tuto`: el último `waitfor planet` (al entrar en el hangar) caduca, pero el paso queda en HANGAR como debe; pasa
  igual sin el 92 en el fork.
- `port/headless` (93): comparado con `main` en 7 de los 14 casos (todos los biomas con pasos repartidos y Marte), mismos
  Adler-32; en el fork de Cornor, los 14.

## Comprobación de los PR 87-95 en el PC de Pvie (2026-11-06)
Cornor los fusionó él mismo en `main` (49be008). Aquí: compilan SDL, **DX** y headless; los 8 mundos de `port/headless` dan las
mismas sumas que antes de los PR (generador repartido en trabajos, mismo orden); las partidas guardadas con baf96ac cargan
(`load` con `--load`); `kubindex.json` en `package.ps1`; `BICometCinder` al final de `BiomeKind`, sin bloques nuevos. Pasan sus
13 guiones nuevos y 25 de los de siempre (sintetizador, colocar, tutorial, menús, mapa, hangar, pilotar, kubes, luz). Notas:
`kubindex_guardar` difiere antes/después de recargar solo porque `kub forget` borra los kubes de la nave y al recargar
`Kubindex.shipKnown` los vuelve a poner (como en una partida normal); en una prueba sin idioma elegido (sin settings.json) los
nombres son los del original y la carga rosa sale "-": en el juego la primera vez se elige idioma y no pasa.
Arreglado aquí: con la base de datos abierta, la ayuda de las teclas (hud) se veía detrás de sus pestañas (el panel es
translúcido); `openDatabase` la oculta y `closeDatabase` la vuelve a mostrar.
## v0.7 preparada (2026-11-06)
Changelogs ES/EN/FR y ERRORES/BUGS pasan de "Sin publicar" a v0.7; enlaces de los README a `releases/tag/v0.7`; menú
"v0.7 · port nativo"; notas en `port/RELEASE.md` (3 idiomas). Zips con `package.ps1 -Version 0.7 -HashLink
..\tools-portable\hashlink\hashlink-1.16.0-win` en `port/out/release` (Windows 8,4 MB, Linux/macOS 3,0 MB, los dos con
`res/kubindex.json`). Probado el de Windows descomprimido en una carpeta vacía: OpenGL y DirectX crean partida, cargan el
planeta y leen la base de datos (164 fichas). Falta: etiqueta `v0.7`, subir y que Pvie cree la release (pre-release) con los
dos zips.
## README con la v0.7 (2026-11-06)
Sección "New in v0.7" / "Novedades de la v0.7" / "Nouveautés de la v0.7" en `README.md`, con `docs/img/base-datos.jpg`
(Kubindex), `docs/img/cometa.jpg` (ventana del cometa en el mapa), `docs/img/editor-kubes.gif` (editor con el motor espacial
girando) y `docs/img/pilotar.gif` (vuelo sobre el planeta). Capturas en inglés, sin la ayuda de teclas (settings.json con
"showHelp": false), hechas con devrun y pasadas a GIF con ffmpeg (12 fps, 640 px, paleta de 128 colores). La vista del cometa
desde el suelo o dando la vuelta salía oscura y poco clara: por eso la foto es la del mapa.
`docs/img/biomas.jpg` rehecha (2026-11-06): nevado, Marte, Luna y bosque ácido (bajo los árboles-seta), desde el suelo, sin
ayuda de teclas, FPS ni nombre del bloque (settings.json con "showHelp": false y "targetName": false), 2x2 a 1280x720.
Notas de la release v0.7 rehechas con el texto largo de Cornor (en inglés, comprobado contra el código: licencias, 1000
créditos y 24 h, abandonar, categorías del Kubindex, cometas), formato limpio, cómo jugar, créditos y traducción ES/FR, en
`port/RELEASE.md`; Pvie guarda el cambio en la página de la release.
## PR 96-112 de Cornor923 integrados (2026-11-06 a 2026-11-11)
Cornor fusionó en GitHub los PR 96-98 (2026-11-06), 99-106 (2026-11-09), 111 y 112 (2026-11-11); Pvie fusionó a mano los
107-110 (ramas `pr-107` a `pr-110`, 2026-11-10). El 97 lleva dentro el 96 (`fix/kube-blocks` fusionó
`fix/smooth-block-icons`). El 101 movió sus funciones de orden junto a `placeOf` para no chocar con el 100 (`51141f8`) y el
103 fusionó `main` en su rama antes de entrar (`cb88840`). Cada PR trae su guion en `port/dev/` (ver su entrada en RESUMEN).
Añadidos del port: 97 (kubes de Kube), 100 (recetas y bloques nuevos), 105 (preguntar antes de cargar bloques desconocidos),
106 (contratos por partes), 107 (anomalía invisible), 108 (gemas del Cofre de Kube) y 109 (vidrios blindados de color).
Cambios del port respecto al original: 100 (rendimientos del sintetizador; tronco de lunimosa con lunimosas muertas, antes con
roca lunar), 103 (precios y estante del robot) y 104 (fundido de la bomba, WCAG 2.3.1).
A tener en cuenta:
- Los bloques nuevos van al final de `BlockKind`: las partidas guardadas no cambian. Pero una partida que los use puede
  cerrar la v0.7 al cargarla (bloque nulo en `InvBar.refresh`); desde el 105, el juego pregunta y quita lo que no conoce.
- Con los kubes de Kube hay más de 255 tipos de bloque y la celda guarda su id local en un byte: `World.hasRoom` no deja
  poner un bloque que ya no cabe en ese mundo (la nave tiene el suyo).
- `texture.png`: filas 40 y 41 para los kubes de Kube y el Kube misterioso ([62,41] y [63,41]), fila 42 para los pilares y
  zócalos nuevos. Los vidrios de color se pintan al cargar en [54,61] a [57,61]: no están en el archivo.
- Las texturas de los kubes de Kube son de Motion Twin (CC BY-NC-SA 4.0), en `NOTICE`, como `recent.png`.
- El Teletransporte de Kube (8 Sombras) todavía no hace nada.
- 99: un recurso nuevo con `-resource` va en `game.hxml` y en `game_dx.hxml`.
- 110: el parpadeo al llegar a un planeta no se ha comprobado en un PC donde pasaba; para los fallos de dibujo, pedir el
  `gpu.txt` de la carpeta de datos.
## v0.8 preparada (2026-11-11)
Changelogs ES/EN/FR y ERRORES/BUGS pasan de "Sin publicar" a v0.8; enlaces de los README a `releases/tag/v0.8`; menú
"v0.8 · port nativo"; notas en `port/RELEASE.md` (3 idiomas). En el README, las novedades de la v0.8 con 4 fotos nuevas en
`docs/img` (kubes de Kube, anomalía invisible, tienda de la nave nodriza, contrato en curso), sacadas en inglés y sin la
ayuda de teclas (`helptext 0`) con los guiones `kube_blocks`, `anomalia_invisible`, `tienda_centro` y `contrats_parciales`;
la v0.7 queda en una línea con su enlace. Entra también el PR 113 (ESCorp en las frases del robot en francés), sin línea en
el changelog porque esas frases son nuevas de esta versión.
Zips con `package.ps1 -Version 0.8 -HashLink ..\tools-portable\hashlink\hashlink-1.16.0-win` en `port/out/release`
(Windows 8,6 MB, Linux/macOS 3,2 MB). Compilados con la toolchain portable de Cornor923: su hldx 1.16 no tiene
`dx.Window.NO_ACTIVATE`, así que `game_dx.hxml` se compiló con una copia de `dx/Window.hx` que lo define a 0 (fuera del
repositorio). Probado el de Windows descomprimido en una carpeta vacía: OpenGL y DirectX crean partida, cargan el planeta y
abren la base de datos (249 fichas). Falta: etiqueta `v0.8` y crear la release (pre-release) con los dos zips.
## PR 116-119 de Cornor923 integrados (2026-11-12)
Fusionados en local en `main`, en orden 116, 117, 119, 118. Un conflicto en `Settings.save` (117 añade `selectBox`, 118 añade
`keys`): se dejaron los dos campos. Compilan SDL, DX y headless. #116 (celdas de dos bytes) no toca el generador, así que los
hashes de referencia no cambian; una partida guardada con `main` anterior (bb31545+) carga con los mismos bloques y `lightcheck`
0; `mas_de_255.txt` da 288 distintos, 33 con id > 255, misma suma antes y después de cargar, `lightcheck` 0. #117, #118 y #119
no se probaron aquí más allá de compilar (Cornor describe sus guiones en cada PR). Changelogs ES/EN/FR y LEEME/README/LISEZMOI
actualizados (la sección "Controles" de LEEME/README dice que se pueden cambiar). Después, revisión de los `.md`: en
`RESUMEN.md` entran los PR 116-119 y sus órdenes de Dev, y las secciones antiguas "Siguiente paso acordado" y "Pendiente"
quedan marcadas como plan de octubre ya hecho en gran parte; en este archivo, "Lo siguiente" marca lo hecho.

## v0.8.1 preparada (2026-11-13)
Traídos los PR 120-125 de Cornor923 (visor del casco al redimensionar, creativo/supervivencia, buscador de la paleta, contrato
especial ESCorp, Agua ácida doble en la paleta, pantalla de inventario), que no traían changelog: se añadieron a los changelogs
ES/EN/FR y a ERRORES/BUGS. Todo pasa de "Sin publicar" a v0.8.1; enlaces de los README a `releases/tag/v0.8.1` con un párrafo
de novedades; menú "v0.8.1 · port nativo"; notas en `port/RELEASE.md` (3 idiomas) con todo lo nuevo desde la v0.8 (PR 116-125). Compilan SDL y DX. Zips con
`package.ps1 -Version 0.8.1 -HashLink ..\tools-portable\hashlink\hashlink-1.16.0-win` en `port/out/release`.

## PR 126-129 y 140-148 de Cornor923 integrados (2026-11-13 a 2026-11-22)
Cornor fusionó en GitHub los PR 126, 127 y 128 (2026-11-13), 129 (2026-11-14), 140, 141, 143 y 142 (2026-11-17), 144
(2026-11-19), 147 (2026-11-21), y 148, 146 y 145 (2026-11-22). El 142 fusionó `main` en su rama antes de entrar (`b32c5f2`:
las variantes de puerta sin precio junto a la forma de cuadro del 141) y el 146 también (#144: solo chocó el guardado al
cerrar la ventana, se dejaron los dos cambios). Los 130-139 entraron en medio (sección de arriba). Cada PR trae su guion en
`port/dev/` (ver su entrada en RESUMEN).
Añadidos del port: 127 (versión en las partidas), 129 (kubes del editor en las partidas creativas), 141 (cuadros y los 16 de
CroqueMotel) y 143 (versión del generador por planeta). Cambios del port respecto al original: 140 (subir planchas andando) y
146 (generador versión 1 y partidas `.g55`). Arreglos: 126 y 128 (Intel HD 4600 con Mesa), 142 (precio de las variantes del
editor), 144 (mapa sin congelar), 147 (texto en francés) y 148 (rayas del agua ácida de refilón). 145 solo toca las pruebas.
Al preparar la v0.9 se añadieron también a LEEME/README/LISEZMOI los PR 120-125 y 130-139 que faltaban (almacén, equipo al
morir, "Contactar con la ESCorp", cantina con arrastrar y soltar, rueda en bucle, pantalla de inventario), y a ERRORES/BUGS los
arreglos 134 y 138.
A tener en cuenta:
- 126 + 128: el jugador con la Intel HD 4600 (Ubuntu, Mesa 25.2, crocus) confirmó que con el 128 se ve bien. La causa era el
  cube map de las estrellas, no las pasadas de profundidad del 126, que se quedan (no cambian la imagen en otros PC).
- 146: las partidas de la v0.8.1 y anteriores cambian. Sus planetas eran de la versión 0 del generador, que ya no existe: se
  generan con la 1, así que lo construido sigue en su sitio pero el terreno de alrededor cambia. La lista las marca como
  "Partida antigua" y avisan al abrirlas. Al jugarlas se migran a `.g55` y el `.json` pasa a `saves/backups`; una versión
  anterior no lee los `.g55`.
- 146: los bloques y las cargas se guardan por nombre, así que los bloques nuevos al final de `BlockKind` (los cuadros del 141,
  por ejemplo) ya no rompen las partidas; un bloque desconocido se ve como kube misterioso y se guarda con su nombre. Los kubes
  del editor van como `editor:<archivo>#<variante>`; el campo `editorKubes` del 129 solo sirve para migrar los `.json`.
- 146: `Generator.VERSION = 1`. Lo que cambie lo que genera el generador sube `VERSION` y solo se aplica desde esa versión
  (`Structures`: `since` / `until`); las líneas de `port/headless/gen_ref.txt` de una versión publicada no cambian nunca
  (hoy 21 casos de la versión 1, también el Shed de tamaño 3, que antes no acababa).
- 146: `mothership.bin` pasa al formato `G55P` (nombres de bloque), así que el editor de la nave nodriza ya no corta los
  bloques por encima de 255.
- 145: las referencias de `runall.ps1` hechas antes del 145 tienen la línea del recuento de bloques en cada guion: hay que
  hacerlas otra vez.
- 144: la pantalla de carga del mapa dura lo que tardan los fondos (8-12 s en el PC de Cornor), pero el juego responde.

## v0.9 preparada (2026-11-22)
Changelogs ES/EN/FR y ERRORES/BUGS pasan de "Sin publicar" a v0.9; enlaces de los README a `releases/tag/v0.9`;
`GalaxyApp.VERSION = "0.9"` (menú "v0.9 · port nativo" y versión de las partidas); notas en `port/RELEASE.md` (3 idiomas)
con todo lo nuevo desde la v0.8.1 (PR 126-148). En el README, las novedades de la v0.9 con 4 fotos nuevas en `docs/img`
(`cuadros`, `kubes-editor-mundo`, `almacen-nave`, `equipo-muerte`), sacadas en inglés, a 1280x720 y sin la ayuda de teclas
(`setlang en`, `helptext 0`) con guiones cortos hechos a partir de `tableaux`, `kubes_editeur_monde`, `stockage_vaisseau` y
`mort_conteneur`, con el 146 ya dentro; la v0.8.1, la v0.8 y la v0.7 quedan en una línea con su enlace. Compila SDL.
Falta: los zips (`package.ps1 -Version 0.9`), probarlos, la etiqueta `v0.9` y crear la release (pre-release) con los dos zips.

## PR 150-175 de Cornor923 integrados (2026-11-22 a 2026-11-29)
Cornor fusionó en GitHub los PR 150, 151, 152, 153, 154, 155, 157, 156, 158, 159 y 160 (2026-11-22), 161, 163 y 162
(2026-11-23), 164, 165, 166, 167, 168, 170, 172, 171 y 169 (2026-11-28), y 173, 174 y 175 (2026-11-29). Fusionaron `main` en su
rama antes de entrar el 151 (`e9288cc`: la línea `cavelava` del 150 en `gen_ref.txt`), el 156 tres veces (`f8091a3`: generador
v1, partidas `.g55` y carga en un hilo sobre el núcleo compartido; `df80386`: PR 152-155, `KubNews` en `port/core`; `26ba655`:
PR 157, `helpText` en el `Settings` de `port/core`), el 171 (`13b54c6`: tras el 170 pasa a ser la versión 3 del generador;
conflicto en `Generator.hx` y `gen_ref.txt`) y el 169 (`bcb29c3`, tras la Brasa del 168: conflictos en `BlockNames`, `Market`,
`Common.hx`, `DataGen.hx` y `texture.png`). Cada PR trae su guion en `port/dev/` (ver su entrada en RESUMEN).
Añadidos del port: 155 (avisos de cargas), 156 (multijugador), 159 (liberar una licencia), 161 (eventos del calendario y árbol de
Navidad), 162 (anomalía bajo la línea F en creativo), 164 (mejoras ESCorp), 167 (línea y selección del editor de kubes), 168
(Brasa solidificada), 169 (plantas en caja) y 174 (derechos del multijugador). Cambios del port respecto al original: 151
(hexalita), 152 (caléndulas), 154 (sintetizador del tutorial), 157 (ayuda quitada por defecto), 164 (morir a bordo, cargas
rosas), 169 (contacto por los lados), 170 y 171 (generador versiones 2 y 3) y 173 (roca exótica con la carga de eterium). Arreglos: 150
(manantiales y cascadas de lava), 153 (rueda a 0 del trackpad), 158 (capas del agua), 160 y 165 (multijugador), 163 (trozos
fuera de la vista), 166 (base de la hexalita, fallo del original), 172 (sintetizador) y 175 (revisión de todo lo anterior antes
de la release).
Al preparar la v1.0 se añadieron a LEEME/README/LISEZMOI el multijugador (menú, carpeta del servidor, consola), `core/`, `net/` y
`server/` en "Qué hay", los zips de Linux y macOS y la carga de eterium de la bomba exótica (el 173 lo dejó apuntado); las entradas
del multijugador que el 156 había puesto en los changelogs (`d5b558f`) se perdieron al fusionar la v0.9 y se rehicieron.
A tener en cuenta:
- Protocolo 13 (`Msg.PROTOCOL`: 9 al entrar el 156, 10 con el 159, 11 con el 164, 12 con el 174 y 13 con el 175). Un cliente
  solo entra en un servidor con la misma versión, el mismo protocolo y el mismo contenido (`GameVersion.contentHash()`: versión,
  generador, bloques, biomas y recetas): los servidores de las versiones de prueba no aceptan la v1.0.
- Base de datos del servidor (`monde.sqlite`) en formato 2 (175): guarda en `meta` las tablas de nombres de los bloques y de las
  cargas y renumera lo guardado si cambian (antes un bloque nuevo en `BlockKind` desplazaba los kubes del editor); columna
  `planets.events`. Las dos se migran solas. Una base de formato 1 (versiones de prueba) se da por escrita con la tabla de esta
  versión: los bloques del juego coinciden (los nuevos van al final de `BlockKind`), pero sus kubes del editor pueden salir
  cambiados (por confirmar).
- Generador: `Generator.VERSION = 3` (2: el 170, la lava y las cascadas pasan por lo que rompen en el juego; 3: el 171, cada
  cadena corre desde su fuente) y `MIN_VERSION = 1`: las partidas de la v0.9 (versión 1) no salen como "Partida antigua" y sus
  planetas ya visitados no cambian; los nuevos se generan con la 3. `gen_ref.txt`: 72 casos (`GENREF OK (72)`), con las líneas
  `events=` del 175; las de las versiones publicadas no cambian nunca.
- Eventos del calendario (161 y 175): un planeta guarda los de su primera generación (`SaveInfo.events`, `UniPlanet.events`,
  `planets.events` del servidor) y se rehace siempre con ellos; los planetas visitados antes no tienen ninguno, así que el árbol
  solo sale en planetas descubiertos en diciembre, y se queda después. El día es el local del reloj de las reglas (`Clock`: el
  PC en solo, el servidor en multijugador). Sin eventos, los planetas son idénticos byte a byte. Para probar: `--date=AAAA-MM-DD`
  y la orden `date`.
- Partidas: campos nuevos opcionales (`upgradeLevels`, `upgradesOff` y `keepMainPlanet` del 164; `events` y `shipAt` del 175,
  el sitio de la nave en el primer aterrizaje); las de la v0.9 y la v0.8.1 se leen como antes. Una partida de un generador más
  nuevo avisa (`newgen.ask`). Una partida de la v1.0 abierta con la v0.9 generaría con la versión 1 los planetas descubiertos en
  la v1.0, sin avisar.
- `settings.json`: la ayuda en pantalla se guarda como `helpText` y se ignora `showHelp` (157), así que se quita una vez para
  todos.
- Paquetes: `package.ps1 -Version X` hace `galaxy55-offline-vX.zip` (Windows: `Galaxy55.exe`, `Galaxy55_DX.exe` y
  `Galaxy55_Serveur.exe`, copias de `hl.exe` de `galaxy55_exe.ps1` que cargan con un doble clic `hlboot.dat`, `dxboot.dat` y
  `svboot.dat`, los tres `.hl` con otro nombre; sin `.bat`, que se quedan en `port/` para probar lo compilado),
  `galaxy55-offline-vX-linux.zip` (con `-LinuxHashLink`, el HashLink 1.16 y SDL3 de `build-hl-linux.sh`, hecho en ubuntu:22.04;
  sin él usa el `hl` del sistema) y `galaxy55-offline-vX-mac.zip` (con `-Hlc`, el código C que `build-hlc-sources.sh` hace en
  Linux, y `compilar.sh`; sin él no hay zip de macOS). La app de macOS, `Galaxy55-X-macOS.zip`, la hace `.github/workflows/mac.yml`
  en cada etiqueta `v*` y solo la sube a la release de esa etiqueta si ya existe; si no, queda en los artefactos de la ejecución
  (se puede relanzar a mano sobre la etiqueta). El workflow ya no rehace la pre-release de prueba `multijoueur-mac`.
- El 172 no se ha probado en una Intel: falta que el jugador de la Intel HD 4600 (Linux) diga si el sintetizador ya no lo frena.

## v1.0 preparada (2026-11-29)
La v1.0 sale como release normal, ya no como pre-release (decisión de Cornor923): changelogs ES/EN/FR con la sección "v1.0"
(PR 150-175) y ERRORES/BUGS con su línea v1.0; enlaces de los README a
`releases/tag/v1.0` y nombres de los zips (`galaxy55-offline-v1.0.zip`, `-linux.zip` y `-mac.zip`, y la app
`Galaxy55-1.0-macOS.zip`); `GameVersion.VERSION = "1.0"` (menú "v1.0 · port nativo", versión de las partidas y la que comparan
el servidor y los clientes); notas en `port/RELEASE.md` (3 idiomas) con todo lo nuevo desde la v0.9. En el README, las novedades
de la v1.0 con 4 fotos nuevas en `docs/img` (`multijugador`, `mejoras-escorp`, `arbol-navidad`, `plantas-en-caja`); la v0.9 queda
en una línea con su enlace, como las anteriores. Las fotos se sacaron en inglés, a 1280x720, sin la ayuda de teclas y con la mano
vacía (`winsize 1280 720`, `setlang en`, `helptext 0`, `slot 0`), con guiones cortos hechos a partir de `mp_chat_host` y
`mp_chat_guest` (con `multirun.ps1`: dos jugadores, "Nova" y "Orion"), `ameliorations_escorp`, `sapin_noel` (con
`--date=2026-12-15 --seed=1234 --size=1`, para que el planeta se genere con el evento) y `boites_plantes_rendu`, y se pasaron a
JPG de calidad 85.
Falta (pasos de Pvie): compilar el juego, la versión DirectX y el servidor (el `hldx` 1.16 de `tools-portable` no tiene
`dx.Window.NO_ACTIVATE`: para `game_dx.hxml`, copiar `dx/Window.hx` a una carpeta `dx/` fuera del repositorio, añadirle
`public static inline var NO_ACTIVATE = 0;` y compilar con `-cp` a esa carpeta), los zips (`package.ps1 -Version 1.0 -HashLink
..\tools-portable\hashlink\hashlink-1.16.0-win`, con `-LinuxHashLink` y `-Hlc`), probarlos (OpenGL y DirectX: crear una
partida, cargar un planeta, abrir la base de datos; y una partida multijugador contra el servidor dedicado), la etiqueta `v1.0`
y una sola release (normal, sin marcar "pre-release") con todo y el texto de `RELEASE.md`: Windows, Linux y macOS juntos, cada
descarga con su servidor dedicado (`Galaxy55_Serveur.exe`, `.sh`, y `.command` junto a la app de macOS), nunca una release por
plataforma (como la antigua `multijoueur-mac`). Para macOS van los dos: el zip
`galaxy55-offline-v1.0-mac.zip` de `package.ps1` (con `-Hlc`) y la app `Galaxy55-1.0-macOS.zip` del workflow de macOS, que la
añade a la release si ya existe cuando se empuja la etiqueta; si no, relanzarlo a mano sobre `v1.0` o subir el zip de sus
artefactos. La pre-release `multijoueur-mac` del fork de Cornor923 (la publicaba el workflow antiguo con la rama de prueba
`feat/multijoueur`, nunca se difundió) se ha borrado.

## PR 177-195 de Cornor923 integrados (2026-12-04 a 2026-12-11)
Cornor fusionó en GitHub el 177 (2026-12-04, la rama del servidor de Eternaltwin, `eternaltwin/feat/eternaltwin-serveur`),
del 178 al 186, el 188 y el 182 (2026-12-08), y del 189 al 195 (2026-12-11; el 195 reconstruye `build/` con todo lo
anterior). Cada PR trae su guion en `port/dev/` (ver su entrada en RESUMEN). Añadidos del port: 177 (servidor de Node y
PostgreSQL), 179 (página Bloque del editor de kubes), 184 (escaleras), 189 (versión del navegador), 193 (operadores) y 194
(licencias de bonificación). Cambios del port: 183 (roca madre en creativo), 185 (nombres de estrellas) y 186 (losas de la
nave). Quitado: 182 (Ciudad muerta). Arreglos: 180, 181, 188, 190, 191 y 192.
A tener en cuenta:
- Protocolo 15 en `upstream/main` (14 con el 179, 15 con el 194) y 22 con el lote Eternaltwin.
- Generador: sigue en la versión 3; quitar la Ciudad muerta no cambia ningún otro planeta (GENREF y `--steps` idénticos).
- `BlockKind`: 28 bloques de escalera al final; los cinco de la Ciudad muerta, fuera (las partidas guardan por nombre y
  `SaveNames.UPSTREAM` los conserva para las `.json` antiguas).
- Nombres de estrellas: no se guardan; tocar las tablas de `StarNames` renombra planetas de los universos que ya existen
  (comprobar con `haxe port/headless/name_test.hxml` y `hl port/out/name_test.hl --list`).
- `build/server.js` y `build/web` solo se regeneran en `chore/eternaltwin-build`, desde fuentes con LF (un checkout con CRLF
  mete `\r\n` en las cadenas del juego).

## Lote Eternaltwin para la v1.1 (PR 196-227, 2026-12-12 y 13)
PR 196-227 de Pv1E, fusionadas en este orden el 2026-12-13 con commits de fusión; cada rama lleva fusionada la anterior, así
GitHub solo ve una base común con `main`: `fix/web-perlin-noise` (196), `fix/map-click-freeze` (197),
`fix/remote-players-display` (198), `fix/eternaltwin-playtest` (199), `feat/eternaltwin-admin` (200), `feat/site-nav-discord`
(201), `feat/clean-urls` (202), `feat/web-news` (203), `feat/chat-kube` (204), `feat/death-messages` (205),
`feat/planet-access-simple` (206), `feat/player-places` (207), `feat/staff-join` (208), `feat/admin-invisible` (209),
`fix/kube-editor-no-boxed-plants` (210), `fix/kube-editor-stairs` (211), `fix/options-save` (227, cortada de `upstream/main`:
`settings.json` solo se escribe si algo ha cambiado; las siguientes ponen sus campos en `Settings.json()`),
`feat/kube-editor-discord` (212), `feat/chat-options` (213), `feat/admin-chat-log` (214), `feat/gifts` (215),
`fix/toast-over-buttons` (216), `fix/chat-behind-screens` (217), `fix/hangar-stair-turns` (218: escaleras, puertas y cuadros
girados en el hangar), `fix/ui-fit-pr` (219) y `chore/eternaltwin-build` (220, `build/` reconstruido una sola vez). Después
el lote C: `feat/anticheat` (221), `fix/chat-safety-pr` (222: los 3 commits de `fix/chat-safety` sobre `feat/anticheat`),
`fix/solo-followups-pr` (223: los 15 commits de `fix/solo-followups` sobre la pila, con las barras del HUD) y
`perf/loading-pr` (224: los 11 commits de `perf/loading`). Al final, `docs/release-v1.1` (225) y
`chore/eternaltwin-build-v1.1` (226, `build/` en 1.1). Las ramas de origen (`fix/ui-fit`, `fix/chat-safety`,
`fix/solo-followups`, `perf/loading`) se quedan como están.
A tener en cuenta:
- Protocolo 22; 23 con `feat/anticheat` (servidor 44 `SCorrect`, 45 `SAdminCheats`, consulta `QCheats` 4) y 24 con
  `fix/chat-safety-pr` (`CHAT_MAX` 255). Cliente 37-45: `CAdminUid`, `CAdminQuery`, `CDied`, `CLeaveAccess`, `CWhere`,
  `CStaffJoin`, `CHide`, `CGiftSend`, `CGiftClaim`; servidor 36-43: `SAdminPlayers`, `SAdminStats`, `SAdminHistory`,
  `SHidden`, `SAdminChat`, `SChatRules`, `SChatReplay`, `SGifts`.
- Lo nuevo que guarda el servidor (estadísticas, historial de anomalías, historial y reglas del chat, regalos) va en la tabla
  `meta`: ni SQLite ni PostgreSQL necesitan tablas nuevas.
- `settings.json`: `chatMyDeath`, `chatDeaths`, `chatJoins`, `chatPlanet`, `chatCleared` y `kubeInvited` (en la web, en la
  cuenta). `Settings.save` solo lo escribe si algo ha cambiado (`Settings.json()` comparado con lo último leído o escrito,
  `fix/options-save`): antes cada salida de Opciones lo reescribía y en el navegador lo subía a la cuenta con el aviso
  "Sauvegarde…".
- Anti-trampas (`feat/anticheat`): `GALAXY55_ANTICHEAT` lo enciende (1) o lo apaga (0); por defecto solo en el servidor de
  Node. No expulsa ni bloquea: corrige (vuelta al sitio bueno, bloque sin romper, `SCorrect`) o mata (caída mortal, sin aire,
  más daño que la vida; si el juego no aplica la muerte, el servidor la aplica 5 s después con `ServerItems.forceDeath` y no
  deja tocar nada hasta la vuelta a la nave), y el jugador ve "Acción prohibida". Comprobaciones `nohurt` (daño) y `sight`
  (bloque que el láser no alcanza); el turbo minero solo cuenta cerca de un turbo. Ante la duda no cuenta: el tiempo bajo el
  agua sale de las actualizaciones del juego (una pestaña en segundo plano no se ahoga) y un bloque no visto solo cuenta si
  sigue otro antes de 10 s. Los límites salen de `HeroStats` (el cuerpo del jugador, que usan también `GameView` y `Ship`);
  `DeathCause.ofBlock` y `damageOf` son comunes al juego y al servidor. Diario en Administración > Antitrampas
  (`ServerCheatLog`, tabla `meta` "cheatlog"); detalles en `port/eternaltwin/README.md`. No se anuncia a los jugadores.
- Los papeles se llaman Administrador (propietario y operadores) y Moderador (gestores); los moderadores solo expulsan,
  prohíben y levantan la prohibición.
- Fuera de la v1.1 (en curso el 2026-12-12, de otra sesión): `fix/mp-followups`. Sube el protocolo: tras la v1.1 tiene que
  pasar al número siguiente.

## v1.1 preparada (2026-12-12)
Changelogs ES/EN/FR con la sección "v1.1" (PR 177-195 y el lote Eternaltwin) y ERRORES/BUGS con su línea v1.1; enlaces de los
README a `releases/tag/v1.1` y nombres de los zips (`galaxy55-offline-v1.1.zip`, `-linux.zip` y `-mac.zip`, y la app
`Galaxy55-1.1-macOS.zip`); `GameVersion.VERSION = "1.1"` (menú, versión de las partidas y la que comparan el servidor y los
clientes: el servidor de Eternaltwin necesita `build/` reconstruido con ella); notas en `port/RELEASE.md` (3 idiomas) y
"Novedades de la v1.1" en el README, sin fotos nuevas por ahora; la v1.0 queda en una línea con su enlace.
LEEME/README/LISEZMOI: cómo jugar en el navegador, `web/` en "Qué hay" y las diferencias nuevas. `package.json` y
`package-lock.json` pasan a 1.1.0; TODO, PENDIENTES e IDEAS dan la versión web por hecha.
Falta: fotos para el README (escaleras, chat en el navegador), compilar el juego, la versión DirectX y el servidor, los zips
(`package.ps1 -Version 1.1 -HashLink ..\tools-portable\hashlink\hashlink-1.16.0-win`, con `-LinuxHashLink` y `-Hlc`),
probarlos, la etiqueta `v1.1` y una sola release con el texto de `RELEASE.md`. La sección multijugador de
LEEME/README/LISEZMOI se actualiza cuando el lote Eternaltwin esté en `main` (lo toca también el lote).

## PR 228-358 de Cornor923 integrados (2026-12-13 a 2026-12-20)
Cornor fusionó en GitHub el 228 y del 230 al 272 el 2026-12-13 (el 228 entró en la etiqueta `v1.1`), el 273 y el 274 el 14,
del 275 al 277 el 15, del 278 al 286 el 16, del 287 al 303 el 17, del 304 al 357 el 18 y el 358 el 20; el 244 y el 297
entraron con el 243 y el 298 (GitHub los da por fusionados) y el 229 y el 338 no se fusionaron. Casi todos en su orden; fuera
de él: el 243 antes que el 242, el 241 después del 248, el 250 después del 252, el 256 después del 259, el 270 antes que el
269, el 306 y el 315 después del 324, el 309 después del 325, del 331 al 326 hacia atrás, y al final 350, 351, 355, 356, 357,
353, 352, 354 y 358. Trece `chore/eternaltwin-build-*` reconstruyen `build/` (238, 254, 271, 274, 280, 282, 284, 296, 301,
324, 325, 348 y 355). Cada PR trae su guion en `port/dev/` o su modo de NetTest (ver su entrada en RESUMEN). Añadidos del
port: 233 (submenú Nave), 241 y 249 (anomalías raras y detector de anomalías), 242 (controles táctiles), 257 (chat en el
espacio), 279, 281, 283, 294, 313 y 314 (galería de kubes) y 288 (barra de Eternaltwin). Cambio del port: 240 (casilla
vacía). Del 289 al 347, sobre todo los arreglos de la auditoría de seguridad y de errores del 2026-12-17; del 350 al 358, el
servidor lleva la partida multijugador y el juego ya no la manda.
A tener en cuenta:
- Protocolo 24 -> 36: 25 con el 252 (`SPatch "chests"`, cantinas de la nodriza), 26 con el 258 (servidor 46 `SJoinSpot`), 27
  con el 268 (cliente 46 `CJoinByName`, servidor 47 `SJoinGo`), 28 con el 269 (cliente 47 `CActive`), 29 con el 345
  (`SSharedKeep`), 32 con el 356 (`CMap`), 33 con el 357 (`CLife`), 34 con el 352 (`CKub`), 35 con el 354 (`CTuto`) y 36 con
  el 358, que quita `CSaveRecord` (cliente 13): los siguientes bajan uno (`CMap` 47, `CLife` 48, `CKub` 49, `CTuto` 50) y
  `Msg.CLIENT_FRAME` pasa a 68 KiB.
- En multijugador el juego ya no manda su partida (358): el servidor lleva el sitio (350), lo que antes tomaba de ella (351),
  el mapa (356), la vida (357), la Base de datos ESCorp (352 y 353) y el paso del tutorial (354). El mapa y la vida se
  escriben como mucho 30 s después, al salir y al parar el servidor (`ServerWorlds.lazyRecord`). F5 sigue avisando y el
  autoguardado de 2 min no hace nada.
- `build/` está en los PR 349 y 350 (355): falta reconstruirlo con los 351-358 (protocolo 36) para el servidor de
  Eternaltwin.
- Generador: versión 5 (4 con el 266, 5 con el 275); los planetas ya visitados conservan la suya y `gen_ref.txt` tiene las
  líneas v4 y v5. El tiempo de excavación ya no depende de los FPS (264) y las familias de bloques (265) no cambian ninguna
  duración (405 bloques iguales).
- `.kube` formato 2 (253): uno de formato 1 se lee con sus caras laterales vueltas; los del repositorio ya están en 2.
- Galería de kubes: tablas `kube_gallery`, `kube_gallery_likes`, `kube_gallery_sends` (sin uso desde el 283) y
  `kube_gallery_backs`; el servidor de Eternaltwin necesita `--db-sync` (Katal: `katal:db:sync`) una vez. Moderación para
  `GALAXY55_OPERATORS`; nada se borra solo (decisión del 2026-12-17: lo borra un moderador, 313).
- `serveur.json`: `idleMinutes` (269); `passwordHash` pasa a `pbkdf2-sha256$20000$<hex>` en el siguiente inicio de sesión
  bueno, y una versión anterior del juego ya no lo lee (316). Nuevo en `meta`: `welcome:<uid>` (232) y `transfer:<uid>`
  (295), sin tablas nuevas en SQLite.
- `/api/session` da también `portal` (`ETERNALTWIN_URL`, 288). Los administradores de Eternaltwin comprueban que
  `GALAXY55_PORT` y `GALAXY55_REQUIRE_ETWIN=0` no están en el entorno (el registro dice `WARNING`); `GALAXY55_HTTP_HOST=::1`
  cierra el puerto en el propio servidor cuando se confirme la dirección de nginx (306, `port/eternaltwin/README.md`).
- Antitrampas: 261, 287, 307, 309 y 339 lo afinan o lo completan; desde el 358 ya no se mira el sitio de guardado
  (`CheatChecks.SAVE` sigue en `CheatChecks.ALL` para las entradas viejas del registro). No se anuncia a los jugadores (ni
  changelog ni README del juego).
- El 228 está en la etiqueta `v1.1`, pero no en sus notas: arregla el build de la app de macOS.

## Lo siguiente (orden acordado en octubre; la lista al día es `PENDIENTES.md`)
1. (HECHO: bahías del hangar y tienda en el centro, v0.8) **Pvie está construyendo en Minecraft el hangar y la zona de comercio dentro de la Hades:**
   - 3 bahías de al menos 19x19 y 18 de alto (caben las naves del hangar, como máximo 17x17x14), y puestos de comercio;
   - marcas: **bloque de esmeralda** en el centro de cada bahía y **bloque de diamante** en el mostrador del robot.
   Cuando mande el zip nuevo: convertir, leer esas marcas en el conversor (guardarlas en el .bin), aparcar la nave del jugador
   en una bahía, poner el robot y abrir la tienda en el mostrador. Las otras bahías quedan para el multijugador.
2. (HECHO el 2026-10-19) **El robot en el mapa:**
   - uno por sector, que viaja **despacio** entre sistemas (es comerciante);
   - icono con la forma de la Hades, renderizado como `Ship.captureFrames`; seguirlo con clic; al alcanzarlo, salto a la nave nodriza;
   - la velocidad de nuestra nave sale de la nave real (`Explorer.shipBytes` ya existe, pero la fórmula del mapa es aproximada:
     usar la del hangar, `Hangar.check().speed`);
   - ojo: `Ship.captureFrames` todavía centra la cámara con `DEFAULT_SHIP`; debería usar la nave actual.
3. Después (sin empezar; ahora en `IDEAS.md`): equipo del personaje (mejoras de jetpack, botas, etc.; lista de ejemplos en `PENDIENTES.md` 3b).

## Ideas de multijugador de Pvie (apuntadas en PENDIENTES 3c)
- Naves de jugador de como máximo 17x17x14, que aparcan en bahías.
- Naves de gremio grandes, con hangar compartido y permisos, que **se acoplan por fuera con tubos**.
- Tiendas de jugadores en los puestos de la nodriza.
- Servidores = **"Galaxias"** (20–50 jugadores cada una); empezar por Galaxias privadas para amigos.
- Cuidar el rendimiento en el navegador.

## VM Hyper-V con GPU compartida: OpenGL, streaming y tirones (2026-10-17)
Investigado en la VM de Pvie (GPU-PV con RTX 2060 Super, streaming con Apollo y Parsec). Puede explicar errores que reporten
otros jugadores en VMs o por streaming.
- **OpenGL nativo no existe en la VM:** Windows solo da `GDI Generic 1.1` ("OpenGL 3.2+ is required"). El controlador NVIDIA
  (`nvoglv64.dll`) se carga, pero no crea contexto en esa pantalla. Ni el Compatibility Pack de Microsoft, ni registrar el ICD a mano,
  ni Mesa instalado para todo el sistema (`mesadrv.dll` + clave `MSOGL`) lo arreglan.
- **Solución para la versión OpenGL: Mesa 26.2.4 por juego** (pal1000/mesa-dist-win, build mingw). Se copian `opengl32.dll`,
  `libgallium_wgl.dll`, `dxil.dll` y `libspirv_to_dxil.dll` junto a `hl.exe` y se pone `GALLIUM_DRIVER=d3d12`: da OpenGL 4.2 sobre
  DirectX 12 en la RTX. Lo más sencillo sigue siendo la versión DirectX (`game_dx.hxml`).
- **Congelones de la pantalla al abrir o cerrar el juego: eran de Apollo, no del juego.** La captura DDX de Apollo 0.4.6 entra en
  un bucle de reinicios (10–15 en pocos segundos, se ve como "Detecting monitors" en `sunshine.log`) cuando la ventana del juego
  se crea o se destruye. Pasa con DirectX, OpenGL/Mesa e incluso Mesa por CPU, y también si se mata el proceso.
  - Descartado con pruebas: GPU/OpenGL, CPU, sonido, mando, cursor, salvapantallas, memoria, HAGS, 120 Hz, codificador NVENC o software.
  - **Arreglo:** Apollo con `capture = wgc`. WGC solo funciona si Apollo corre como programa en la sesión del usuario, no como
    servicio. En esa VM el servicio está en Manual y una tarea programada lo abre al iniciar sesión con
    `conhost.exe --headless Sunshine.exe`. Con WGC, 0 reinicios en 8 aperturas y cierres. Parsec nunca tuvo el problema.
- **Tirones en el menú: son del juego** (ERRORES #13). El generador del planeta de fondo hace pasos de 200–600 ms en el hilo
  principal. Se ve con `--frametime`.
- El límite de FPS del panel NVIDIA del anfitrión **no** se aplica dentro de la VM (medidos 901 FPS con el límite a 60).
- En Opciones hay **VSync** y **límite de FPS** (30/60/120/144/240 o sin límite), guardados en `settings.json`.
  `--novsync` quita el VSync siempre (para diagnosticar); no resolvió los tirones.

## Avisos
- Commits, PR, notas de publicación y `.md` van sin créditos de IA (ni `Co-Authored-By` ni "Generated with"); los commits
  antiguos que ya los llevan se quedan como están (decisión del usuario, 2026-10-21). El Flash original ya no se usa de referencia.
- El mensaje de validez del hangar puede ir un cambio por detrás (se comprueba cada 15 tmod).
- Las piezas de nave están a la venta en la tienda (ya sirven para el hangar).
- No probado con ratón real: la tienda, el cofre, el hangar y la ventana del idioma inicial (solo con el banco de pruebas).
