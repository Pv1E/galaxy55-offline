# Port nativo (Haxe 4 + Heaps + HashLink)

[English: `README.md`](README.md) · [Français : `LISEZMOI.md`](LISEZMOI.md)

Esta carpeta contiene el port del juego a una aplicación de escritorio nativa, sin Flash. Es trabajo en curso (con errores
conocidos, ver `ERRORES.md` en la raíz); el juego original en Flash, con sus archivos de compilación y sus SWF, sigue intacto en la rama `flash` (aquí solo queda el código original que compila el port).

## Jugar

**En el navegador**, sin instalar nada: [galaxy55.eternaltwin.org](https://galaxy55.eternaltwin.org), con una cuenta de
Eternaltwin. El menú abre el mundo multijugador de Eternaltwin (un mundo de aventura compartido por todos, que guarda el
servidor) y hasta 3 mundos en solitario guardados en la cuenta; el servidor y su despliegue se explican en
[`eternaltwin/README.md`](eternaltwin/README.md). En un móvil o una tableta el juego muestra controles táctiles (palanca a la
izquierda, deslizar para mirar, botones de acción, salto, inventario, chat y pausa; una casilla se elige tocándola en la barra);
el botón Pantalla completa ocupa toda la pantalla, o toda la página si el navegador no tiene pantalla completa (iPhone).
El editor de kubes del navegador propone tus kubes a la galería del sitio (`/kubes`), que muestra los que acepta el equipo.

Compila (ver abajo) y haz doble clic en `jugar.bat`. Abre el menú de inicio: Continuar (la lista de partidas: jugar, modificar o borrar; cada una dice con qué versión del juego se creó y se guardó), Nueva partida, Multijugador (añadido del port, ver más abajo), Editor de kubes (añadido del port: dibujar bloques nuevos y guardarlos como `.kube` en la carpeta `kubes` de los datos), Opciones y Salir.
En Nueva partida eliges nombre y modo: **Aventura** (como el original, con el inventario vacío) o **Creativo** (añadido nuestro, con bioma y tamaño).
Personalizar fija la semilla y si al morir se deja el equipo en el suelo (añadido del port, activado si no se cambia); Modificar, en la lista de partidas, lo cambia después.
Las partidas (un archivo `.g55` por partida, en `saves`) y los ajustes se guardan en `%APPDATA%\Galaxy55\` (se puede cambiar con la variable `GALAXY55_DATA`), y las capturas (F2) en su carpeta `screenshots`.
Ahí van también tu identidad del multijugador (`identite.g55`) y tu lista de servidores (`multijoueur.json`); el servidor de una partida hospedada guarda sus datos en `saves/<partida>.serveur`.
El juego deja ahí también `gpu.txt`, con la tarjeta gráfica y el controlador: adjúntalo si avisas de un fallo de dibujo.
El formato de las partidas puede cambiar entre versiones: no cuentes con que las de hoy sirvan siempre.

## Controles

Se pueden cambiar en Opciones > Controles > Personalizar teclas (añadido del port). Por defecto son los del juego original (el movimiento y la física son una copia de `ent/Hero.hx` y `Game.moveHero`).

| Acción | Teclas |
|---|---|
| Moverse | W/Z/↑ avanzar, S/↓ retroceder, A/D y ←/→ de lado (en Opciones pueden girar, como en el original) |
| Mirar | ratón (o mando) |
| Saltar y jetpack | Espacio o Ctrl; en el aire, jetpack (gasta combustible, se recarga en el suelo) |
| Caminar despacio | X |
| Casco | H quita o pone el casco |
| Coordenadas y FPS | F las muestra u oculta (ocultas al empezar, como en el original) |
| Excavar o colocar | clic izquierdo, E o Mayús (mantener). Con la mano vacía excava; con un bloque, lo coloca si algo lo sujeta |
| Elegir casilla | 1–0 o la rueda del ratón (pasa de un extremo de la barra al otro; se quita en Opciones > Controles); Tab = excavador (mano vacía) |
| Tirar la pila elegida | R o Supr |
| Activar (ordenador de a bordo, puertas, bomba exótica) | apuntar y pulsar y soltar. Si se mantiene hasta que el bloque se rompe, se excava: así se recoge la bomba exótica sin que explote (hace falta una carga de eterium, como para la roca exótica). El ordenador del sintetizador también funciona con un bloque en la mano y con el clic derecho (cambio del port) |
| Cantina de ESCorp (cofre) | apuntar y pulsar y soltar. El juego no se para: arrastrar y soltar entre la cantina y el inventario (clic derecho la mitad o una, Mayús/Ctrl + clic la mitad/una, doble clic junta; o flechas e Intro, o cruceta, A y X), arrastrar fuera de la ventana mira y alejarse la cierra (Esc y B también) |
| Volver a la nave | Mayús+K (deja lo que llevas en un contenedor, ver más abajo), o entrar en el haz de luz del aterrizaje |
| Pilotar la nave (añadido del port) | ordenador de a bordo > Nave > Pilotar la nave: WASD o palanca izquierda la mueven sobre el planeta, el ratón o la palanca derecha giran la cámara, E, Esc, B o Start la dejan donde está (frena, se endereza y aterriza sola) |
| Inventario y paleta | I: en aventura, la pantalla de inventario (arrastrar, partir montones, tirar fuera); en creativo, la paleta de bloques (clic = poner el bloque en la casilla elegida, rueda = página) |
| Pausa | Esc |
| Guardado rápido | F5 |
| Captura de pantalla | F2: un PNG sin el casco ni el HUD, al tamaño de la ventana, en `%APPDATA%\Galaxy55\screenshots\` |
| Pantalla completa | F11, o Alt+Intro en PC (añadido del port). En el navegador, Esc cierra primero lo que está abierto sin salir de ella |
| Multijugador (añadido del port) | T o Intro abre el chat, en un planeta o en el espacio (pilotando, Intro deja la nave; Tab al escribir: mundo o planeta, en el espacio los que están en él; `/m pseudo texto`: privado, `/r texto`: responder, `/clear`: vaciar el chat, `/help`: comandos del chat; flecha arriba: lo ya mandado; rueda o RePág/AvPág: historial); Tab mantenido muestra los jugadores (pulsado, sigue siendo el excavador). Lo que dicen los que están cerca sale también en un bocadillo encima de su nombre. Opciones > Chat esconde las muertes, las conexiones y las llegadas al planeta. Al entrar vuelven los últimos mensajes del mundo y tus privados; al llegar a un planeta, los últimos de su chat |

No hay botón de correr, como en el original. Mando: palanca izquierda mueve, derecha mira, A salta y jetpack, B camina despacio,
RT excava, LT coloca, RB/LB o cruceta derecha/izquierda cambian de casilla, Y tira el bloque, Back casco, Start pausa. Menús: flechas/Intro/Esc, ratón o mando.

## Multijugador (añadido del port)

Menú principal > Multijugador: los servidores guardados y las partidas de la red local, con su estado, sus jugadores, el ping y
si tienen tu versión. Unirse pide la contraseña si hace falta y, la primera vez, si quieres hacer el tutorial: cada jugador
empieza en su propia galaxia. No hay cuenta: tu identidad es el archivo `identite.g55` de la carpeta de datos; cópialo para
jugar con ella en otro PC y no se lo des a nadie. Todos, servidor incluido, necesitan la misma versión del juego; los jugadores
de Windows, Linux y macOS juegan juntos.
- **Crear una partida** hospeda desde el juego una partida guardada (o una nueva): nombre del servidor, puerto (55055 si no se
  cambia), contraseña, "Visible en la red local", "Abrir en Internet (UPnP)" y equipo al suelo. La partida sigue siendo la misma
  (la lista la marca "Multijugador") y se puede jugar sola, sin red. Para jugar por Internet hay que abrir el puerto (TCP y UDP)
  en el router si UPnP no lo consigue: el juego dice cuál. Una partida de aventura compartida no da a nadie el modo creativo ni
  las licencias sin límite, tampoco al anfitrión.
- **Servidor dedicado** sin ventana: `Galaxy55_Serveur.exe` (Windows), `sh galaxy55-serveur.sh` (Linux y zip `-mac`) o
  `galaxy55-serveur.command` (junto a la app de macOS), en cada descarga de la release,
  con sus datos en la carpeta `serveur`; o `hl port\out\server.hl --data CARPETA --port PUERTO`. El primer jugador que entra es
  el propietario. Órdenes de la consola: `help`, `stop`, `list`, `kick`, `ban`, `unban`, `op` y `deop` (gestores), `creative`,
  `nocreative`, `licenses` y `nolicenses` (derechos), `say`, `save` y `port`. Sus kubes del editor son los `.kube` de
  `serveur/kubes` (en una partida hospedada, los del anfitrión).
- Carpeta del servidor: `serveur.json` (opciones), `gestionnaires.txt` (propietario y gestores), `bannis.txt`, `droits.txt`
  (modo creativo y licencias sin límite de cada jugador), `monde.sqlite` (los mundos y las partidas de los jugadores),
  `kubes.json`, `serveur.log` y `chat.log` (al llegar a 10 MB pasan a `.1` y `.2`). `gestionnaires.txt` y `droits.txt` se
  pueden editar a mano: se vuelven a leer solos.
- En la partida: chat y lista de jugadores (ver Controles) y Pausa > Opciones multijugador, donde los gestores nombran
  gestores, expulsan, prohíben y dan derechos (solo los que tienen); en un servidor de PC, el nombre, la contraseña, la red
  local, el equipo al suelo (el anfitrión, también el puerto) y el tiempo de inactividad solo los cambia el propietario (los
  moderadores los ven en gris): un jugador que no hace nada durante ese tiempo
  (15 min por defecto, `idleMinutes` en `serveur.json`, 0 = nunca) se desconecta, con un aviso un minuto antes; el anfitrión,
  nunca. En Derechos dan también a otro jugador las licencias extra que quieran,
  y se las pueden quitar (sin bajar de cero; conserva sus planetas). Los derechos y las licencias extra de un jugador solo
  los ven él y los gestores. Ordenador de a bordo > Acceso al planeta lista tus invitados y los jugadores conectados: un clic
  da o quita el acceso a tu planeta, y cederlo está en la fila; los invitados construyen, rompen y fabrican como el
  propietario. Un invitado puede renunciar a un planeta desde su ventana en el mapa o desde el ordenador de a bordo. Los
  administradores pueden regalar bloques a un jugador (Administración > Gestión de derechos > Regalo): sale un aviso arriba a
  la derecha y el regalo se recoge en el Almacén del ordenador de a bordo. Los moderadores y administradores también pueden
  Ir al planeta de un jugador (Jugadores conectados o Gestión de derechos): llegan a pie a su lado, de cara a él (junto al
  haz de su nave si está a bordo o en el hangar), y su nave aterriza allí (un moderador sin acceso solo mira, un
  administrador lo hace todo) y al despegar vuelve directamente a su sector. En el chat, un administrador
  también puede escribir `/join pseudo` para ir junto a ese jugador (sin volver a cargar el planeta si ya está en él), y `/seed`
  para ver el seed, el tamaño y la versión del generador del planeta donde está, con las opciones de una partida de prueba que
  lo genera igual (copiadas al portapapeles). En creativo, un administrador
  puede Hacerse invisible desde la paleta (I): los demás dejan de verlo del todo (ni cono, ni nombre, ni láser, ni jetpack) y
  la lista de jugadores lo pone en el espacio; él sigue viendo a todos, el chat del planeta y lo que construye. Al dejar el
  creativo vuelve a ser visible. En Administración > Chat, moderadores y administradores releen los mensajes públicos que
  guarda el servidor (los administradores también los privados) y los administradores ajustan el chat del servidor: avisos de
  muerte y plazo entre dos, conexiones, llegadas a los planetas. Un jugador nuevo recibe la bienvenida en el chat al acabar o
  saltar el tutorial, y el primero que entra en una de las seis anomalías más raras sale en dorado en el chat de todos. Un
  jugador solo recibe un planeta cedido al día.
- El servidor guarda la partida de cada jugador mientras juega: el sitio, la vida, la nave y el robot en el mapa, el paso del
  tutorial y la Base de datos ESCorp. Tras una expulsión o un corte se vuelve donde se estaba; el juego ya no manda su partida.

## Compilar

Hace falta (Windows):
1. **Haxe 4.3.x** (https://haxe.org/download/) y **HashLink 1.16** para Windows (https://github.com/HaxeFoundation/hashlink/releases).
   Pon las carpetas en el `PATH`; `haxe` y `hl` deben funcionar en una terminal.
2. Librerías de Haxe:

       haxelib install format
       haxelib git heaps https://github.com/HeapsIO/heaps
       haxelib git hashlink https://github.com/HaxeFoundation/hashlink
       haxelib dev hlsdl <carpeta-donde-clonaste-hashlink>/libs/sdl

   (`hlsdl` necesita el código de HashLink: clona ese repositorio y apunta `haxelib dev` a su carpeta `libs/sdl`.)
   Así se montó en el equipo de desarrollo (Heaps de la rama principal, HashLink 1.16, sin permisos de administrador). **No está probado desde cero en otro equipo**: si algo falla, abre un *issue*.
3. Desde la raíz del repositorio:

       haxe port\game.hxml          juego completo con menús   (-> port\out\galaxy55.hl)
       haxe port\render.hxml        prueba técnica de render   (-> port\out\render.hl)
       haxe port\headless.hxml      generador de planetas sin pantalla, HashLink
       haxe port\headless_flash.hxml  el mismo programa para Flash (referencia)
       haxe port\server.hxml        servidor multijugador dedicado (-> port\out\server.hl)
       haxe port\server_node.hxml   el mismo servidor para Node.js y PostgreSQL, para Eternaltwin (-> build\server.js;
                                    hace falta haxelib install hxnodejs; ver port\eternaltwin\README.md)

`jugar.bat` busca `hl` en el `PATH`; si lo tienes en otra carpeta, define la variable `HL` con su ruta antes de ejecutarlo.

### Versión DirectX (opcional)

Para equipos sin OpenGL 3.2 (por ejemplo, máquinas virtuales con la GPU compartida) hay una versión DirectX 11:

       haxelib dev hldx <carpeta-donde-clonaste-hashlink>/libs/directx
       haxe port\game_dx.hxml       (-> port\out\galaxy55_dx.hl, se abre con jugar_dx.bat)

Problema conocido: si la fuente de `hldx` es más nueva que tu `directx.hdll` (binario de HashLink 1.16 + hashlink de git),
cambiar el modo de pantalla falla con "Primitive or library is missing". Se arregla en `libs/directx/dx/Window.hx`,
`set_displayMode`: envolver el cuerpo en `try { ... } catch( e : Dynamic ) { winSetFullscreen(win, mode != Windowed); }`.
Con un `hldx` de la misma versión que tu HashLink no pasa.
El juego busca los gráficos del original en `res\` (paquete portátil) o, si no existe, en `src\G55\fla\client\gfx\`; la variable `GALAXY55_RES` fuerza otra carpeta.

### Linux y macOS

La release trae un zip para Linux (`galaxy55-offline-v1.1-linux.zip`: `sh jugar.sh` en una terminal; con su carpeta `hashlink`,
HashLink 1.16 y SDL3, no hay que instalar nada en Linux de 64 bits con glibc 2.35 o más nuevo) y otro para macOS
(`galaxy55-offline-v1.1-mac.zip`: `sh compilar.sh` compila una vez el juego en el Mac con el HashLink de Homebrew y hace
"Galaxy 55.app"). La app de macOS lista para usar (`Galaxy55-1.1-macOS.zip`, procesador Apple, sin firma de Apple: la primera vez
hay que permitirla en Ajustes del Sistema > Privacidad y seguridad) la hace el workflow `.github/workflows/mac.yml` en cada
etiqueta `v*`. Los zips salen de `port/tools/package.ps1`; el HashLink de Linux (`port/tools/build-hl-linux.sh`) y el código C de
macOS (`port/tools/build-hlc-sources.sh`) se hacen en Linux.

## Qué hay

- `core/` lo que comparten el juego y el servidor, sin Heaps: datos del planeta y agua que fluye (`WorldData`, `WorldProcess`),
  partidas (`SaveData`, `SaveArchive`, `SaveNames`), idiomas y ajustes (`Lang`, `Settings`), nombres de los bloques
  (`BlockNames`), modelos de bloque (`Models`), inventario (`Inv`), datos de la nave (`ShipData`), los cometas (`Comets`,
  `CometGenerator`), licencias, mercado y contratos (`Licenses`, `Market`, `Contracts`), la Base de datos ESCorp (`Kubindex`,
  `KubData`), el almacén (`StorageData`), el equipo al morir (`DeathDrops`), las mejoras ESCorp (`EscorpUpgrades`), los cuadros
  (`Painting`), los eventos del calendario (`CalendarEvents`), la versión del juego (`GameVersion`) y las reglas del port
  (`PortRules`), los anuncios de anomalías raras (`RareFind`), las letras con acento (`Accents`) y la escritura de archivos
  sin dejarlos a medias (`AtomicFile`).
- `game/` el juego: menús (`GalaxyApp`, `Ui`), planeta, luz y mallado (`World`), cielo y niebla (`Sky`), nieve (`Snow`), jugador,
  excavar y colocar (`GameView`), barra, pantalla de inventario y paleta (`InvBar`, `InvScreen`, `Palette`), efectos y sueltos
  (`Fx`, `Drops`), la nave (`Ship`), la Base de datos ESCorp (`DatabasePanel` y las vistas `Kub*`), cantina y almacén (`Chest`,
  `ShipStorage`, `SlotGrid`), el editor de kubes (`KubeEditor`) y sus kubes en el mundo (`EditorKubes`), y el multijugador en el
  juego (`MultiServers`, `MultiSession`, `NetGame`, `RemotePlayers`, `ChatBox`, `ForeignMap`), las barras de desplazamiento
  (`ScrollBar`), la rueda (`WheelSteps`) y la galería de kubes del editor (`KubeGallery`).
- `net/` red del multijugador: mensajes (`Msg`, `NetReader`, `NetWriter`), cifrado (`Nacl`, `Channel`, `Handshake`), identidad
  (`Identity`), cliente (`NetClient`), reloj del servidor (`MonoClock`) y filtro de lo que manda el servidor (`NetSanitize`).
- `server/` el servidor del multijugador (`GameServer`, `ServerWorlds`, `ServerItems`, `ServerEcon`, `ServerShip`, `ServerKubes`,
  `ServerDb`, `Upnp`), con la partida que lleva el servidor (`ServerMap`, `ServerLife`, `ServerKub`), la inactividad
  (`ServerIdle`), el sitio de Ir junto a un jugador (`StaffSpot`) y la contraseña (`PasswordHash`); `ServerMain` es el
  servidor dedicado.
- `node/` el mismo servidor en Node.js para Eternaltwin (`NodeServer`): PostgreSQL en lugar de SQLite y de la carpeta del
  servidor (`PgStore`), TCP (`NodeTransport`, `NodeListener`), HTTP y WebSocket para el navegador (`NodeHttp`,
  `NodeWsListener`, `WebStore`) y `NodeCompat`, que da a JavaScript los enteros de HashLink (campos que empiezan en 0,
  `Math.ceil`/`floor`/`round` sin -0): los planetas salen iguales. Se despliega `build/` con el `package.json` de la raíz
  (ver `eternaltwin/README.md`). La galería de kubes (`KubeGalleryHttp`, `KubeGalleryStore`, `KubeOriginality`) y los límites
  de las páginas web (`RateLimit`, `PgGate`) también están ahí.
- `web/` la versión del navegador (`web.hxml`, `WebMain`, `WebPage`): archivos en memoria guardados en IndexedDB y en la
  cuenta de Eternaltwin (`WebFs`, `WebIdbStore`, `WebAccountStore`), el WebSocket al servidor (`WsTransport`), los controles táctiles (`TouchPad`) y el sitio
  (`index.html`, `site/`), con una sola pestaña por cuenta (`WebTabLock`), el envío al cerrar (`SaveWorker`) y la vista 3D
  de la galería (`KubeView`).
- `explore/` el mapa de estrellas (`Explorer`, con el robot comerciante y las flechas GPS).
- `shim/` capa de compatibilidad `flash.*` para que los generadores originales compilen en HashLink.
- `headless/` programas de verificación: el generador (hash Adler-32, agua y bloques), la nave, las partidas (`SaveTest`,
  `SaveTool`), la red del multijugador (`NetTest`), el cifrado (`CryptoTest`) y los nombres del mapa de estrellas
  (`NameTest`), las ráfagas de WebSocket (`WsFloodTest`) y las familias de bloques (`MineFamiliesTool`). Con la versión 0
  del generador los mundos eran
  idénticos a los de Flash; desde la versión 1 (v0.9), `gen_ref.txt` guarda los planetas de referencia de cada versión (hoy de
  la 1 a la 5; cada planeta recuerda la versión con la que se visitó por primera vez).

## Diferencias con el original

- La nieve del bioma de invierno es un añadido de este port: el original no la tiene.
- El modo creativo y su paleta son un añadido de este port. Una partida creativa puede pasar a supervivencia y volver, y la
  paleta trae también los bloques sin precio que dan cargas (cristales de hexalita, plantas de citronox y de etherium...). En
  creativo, la tecla F dice también en qué anomalía estás.
- El menú del ordenador de a bordo tiene un aspecto propio, como en la versión Flash (el original era una página web).
  Comerciar, Contratos ESCorp y Mejoras ESCorp están en su submenú "Contactar con la ESCorp", y Pilotar la nave y Modificar
  la nave en su submenú "Nave" (añadidos del port). Durante el tutorial solo salen los botones que ya permite.
- Las mejoras de la ESCorp son un añadido de este port, a cambio de hexalita: ampliación
  del almacén (+2 casillas de bloques por nivel, 200 x nivel, hasta 20 casillas en dos filas), depósitos del almacén (+24
  cargas de citronox, +12 de eterium y +2 rosas en el almacén por nivel, 300 cada uno, sin tope), licencia de exploración adicional
  (una más por nivel, 500 x nivel, hasta 10 además del planeta principal), salvaguarda del equipo en los cometas (250) y en el
  planeta principal (500; ligada al principal de ahora, se pierde al cambiarlo, y protege también a los demás jugadores que
  mueren en él), detector de anomalías (600: avisa la primera vez que pasas cerca de una anomalía de un tipo ya
  identificado), los tres se activan y desactivan gratis, y salvavidas (30 cada uno, se compran varios a la vez: una muerte o
  un Mayús+K que dejaría el equipo gasta uno y lo conservas todo). Las salvaguardas y los
  salvavidas no salen si la partida (o el servidor multijugador) no deja el equipo en el suelo; la licencia, con licencias sin
  límite. En multijugador el servidor repite cada compra. Los cristales verdes no tenían nombre en el original: el de
  hexalita es del port.
- La ventana de la cantina de ESCorp muestra también tu inventario, se maneja arrastrando y soltando como la pantalla de
  inventario (I en aventura, también añadido del port), se cierra además con Esc, B o Cerrar y se maneja con el teclado y el mando (mientras está abierta, las flechas mueven su marca y no al jugador). Lo que guarda va en la partida
  (en el original, en el servidor) y sale suelto si se rompe.
- La tienda del robot comerciante (en el original era un panel web), su nave por el mapa de estrellas y la flecha GPS naranja
  que lo señala son un añadido de este port. En la nave nodriza, su puesto está en el centro del hangar y se habla con el
  robot (clic en él) para comerciar o charlar. Sus precios son del port: lo fabricado no se revende por más de lo que cuestan
  sus ingredientes y algunas cosas solo las compra. La roca exótica, los fósiles, la bomba exótica, el corazón negro y la luz
  negra ni los compra ni los vende.
- Los contratos de la ESCorp (ordenador de a bordo > Contactar con la ESCorp > Contratos ESCorp) son un añadido de este port (en el original los daba el
  servidor; solo queda la lista de bloques triviales de los contratos de base). Se editan en `contracts.json`. Con parte de
  los bloques se dan los que lleves y el contrato queda en curso: ya no caduca, ocupa una línea del tablero y solo se quita
  terminándolo o abandonándolo (con confirmación; los bloques dados se pierden). Los créditos de salida son 200 y llegan al
  acabar el tutorial (antes 500 desde el principio).
- La lava hace explotar la bomba antigua (cambio del port): el original la rompía y la soltaba, como sigue haciendo el agua.
- Las licencias de exploración de la ESCorp son un añadido de este port (en el original las llevaba el servidor): en aventura
  se escanean 4 planetas (1 principal y 3 de exploración, hasta 10 con la mejora de la ESCorp) y la nave solo se pilota sobre
  el principal. Una licencia se libera también desde el ordenador de a bordo (Licencias de exploración > Liberar una licencia).
- La cascada y el agua que pone el jugador bajan de altura en cada paso, con la superficie inclinada: añadido de este port.
  El mar llena los huecos hasta su nivel y, cuando el agua que entra suma el volumen de una capa del mar, el nivel baja un
  bloque en todo el planeta, como el original.
- Las plantas y demás modelos se apuntan por lo que se ve (los píxeles de sus hojas), no por toda la celda (el original las trataba como un bloque entero).
- La bomba exótica hace explotar también las bombas que alcanza, una por fotograma: el original tenía el código, pero una
  comprobación hacía que nunca se disparara. La explosión deja la roca madre (capa 0) en su sitio (el original también la
  quitaba), la bomba no explota en el hangar y suelta 8 trozos por bloque en vez de 75 para que el juego no se congele.
- El fundido de pantalla de la bomba exótica ya no parpadea (cambio del port, por las personas con epilepsia): en una cadena
  o con varias bombas seguidas se alarga en vez de volver a empezar y sube otra vez como mucho una vez por segundo (el
  original destellaba en rojo y blanco con cada bomba).
- Las texturas lejanas usan mipmaps como el original, pero las plantas no se borran con la distancia y cada bloque lejano
  conserva su color (en el original las plantas finas desaparecían de lejos y, más lejos aún, se mezclaban texturas vecinas).
- El haz de luz del aterrizaje sigue cualquier cambio en la columna bajo la nave y empieza encima de los bloques bajos como las
  placas (el original solo lo movía al romper un bloque ahí); se vuelve a la nave solo de pie en su base, no desde más arriba.
- Pilotar la nave sobre el planeta es un añadido de este port (el original la dejaba siempre en el mismo sitio de cada planeta):
  desde el ordenador de a bordo, solo en los planetas jugables (no en la nave nodriza, el hangar, los cometas ni durante el tutorial; en aventura, solo sobre el planeta principal). Va
  siempre a la misma altura, sin gasto, con una cámara por detrás y por encima y la niebla más suave mientras dura; el haz de
  luz marca dónde quedará (a toda velocidad se desvanece y vuelve al ir despacio, al pararse y al aterrizar). Acelera y frena con suavidad, gira hacia donde va y se inclina en las curvas; al dejarla vuelve a su
  orientación de siempre antes de aterrizar (sus bloques, cofres y sintetizadores no giran). El sitio se guarda por planeta; sin pilotarla, la nave aterriza donde siempre.
- Opciones añadidas: sombra del bloque que vas a poner, nombre del bloque apuntado, quitar el marco de selección, quitar las olas del agua y
  rueda del ratón en bucle (en el original se paraba en los extremos de la barra). La ayuda de teclas en pantalla viene quitada
  (Opciones > Interfaz > Ayuda en pantalla).
- El turbo minero hace excavar tres veces más rápido hasta 15 bloques a su alrededor (5 en el original) y se recupera al
  romperlo (en el original se perdía).
- La captura de F2 se guarda directamente en la carpeta `screenshots` y un mensaje dice dónde (el original abría el diálogo de Flash para guardarla).
- En el hangar no se pueden poner líquidos (agua, cascadas, arena movediza, lava...) ni la bomba exótica: un aviso dice que
  no están permitidos a bordo. El original solo impedía poner lo que se extiende (fuente de cascada y lava), sin aviso.
- En el hangar se excava cuatro veces más rápido y sin cargas, como en las zonas de sintetizador de la nave: cambio de este port,
  para editar la nave con comodidad. En el original se excavaba como en el planeta, con las cargas.
- Caer en la arena movediza (cambio de este port): al tocarla se recibe el golpe de la caída hasta ella, como en el suelo, y
  la arena para la caída; al salir por debajo, la caída se cuenta desde la salida. En el original solo ralentizaba el tiempo:
  la velocidad seguía creciendo dentro y el daño llegaba al final, el de toda la caída. Como en el original, con los ojos
  dentro la arena quita vida y mirando abajo desde ella no se apunta nada.
- La Base de datos ESCorp (ordenador de a bordo) es un añadido de este port: el Kubindex con todos los kubes, los tipos de
  planeta y de cometa, las anomalías y las recetas, que se van llenando al jugar. La marca de lo nuevo es un icono de Mush
  (`recent.png`, Motion Twin, CC BY-NC-SA 4.0). La fuente y la cascada de lava son anomalías aparte de las de agua.
- Los cometas son un añadido de este port: mundos de 96x96 que visitan los sistemas un tiempo (los da una tirada fija por
  sistema y franja de 2 horas, no el servidor). No gastan licencia y el tiempo de amarre depende de la velocidad de la nave.
- En la zona del sintetizador y en el hangar, lo que se rompe se suelta siempre (cambio de este port: en el original, lo que
  solo se suelta con suerte se perdía a menudo al recogerlo de ahí). Un suelto enterrado bajo bloques puestos sale por un lado;
  en el original subía atravesándolos y, en la nave, acababa en el techo. La caléndula enjaulada se recupera siempre y la
  caléndula salvaje se suelta 1 vez de cada 10 (en el original, 9 de cada 10 y 1 de cada 20).
- Los 77 kubes de Kube (Motion Twin, 2010) son un añadido de este port: bloques enteros con las texturas de Kube (CC BY-NC-SA
  4.0, en `NOTICE`), en la paleta creativa y la Base de datos ESCorp (el robot comerciante ni los vende ni los compra), con un
  `.kube` por bloque en `port/kubes`. También son añadidos la anomalía invisible (Cofres de Kube rodeados de kubes
  invisibles), las gemas que da el Cofre de Kube en el sintetizador y los vidrios blindados de color.
- Las recetas del sintetizador dan más que en el original (la madera, 4 tablas; muchas recetas, 2 en vez de 1) y hay recetas
  nuevas: pilar de piedra, zócalos de volcanita, de roca ácida y de escarcha, y la cantina de ESCorp con 8 de hierro. El
  tronco de lunimosa se hace con lunimosas muertas (en el original, con roca lunar).
- Una partida con bloques que esta versión no conoce (guardada por una más nueva) pregunta antes de cargarse; si se acepta,
  se copia en `saves/backups` y se borran esos bloques.
- El almacén de la nave (ordenador de a bordo > Almacén) es un añadido de este port: 4 casillas de bloques, como una cantina, y
  las cargas sin casillas (citronox hasta 24, eterium 12, rosas 2), la hexalita sin límite (y 10 cargas rosas como mucho en el
  inventario), más con las mejoras de la ESCorp. El del original estaba en el servidor y se perdió.
- Al morir o con Mayús+K, lo que llevas (bloques y cargas, no los créditos) queda en una cantina de ESCorp pequeña donde
  estabas, que no caduca y se guarda en la partida (en el original lo dejaba el servidor, en un botín que caducaba, y el modo
  local no quitaba nada). Es una opción de la partida, activada si no se cambia; nada en creativo, en el tutorial, en el hangar,
  en la nave nodriza ni a bordo de la nave (morir a bordo no cuesta nada, encima de cualquier planeta o cometa). Las
  salvaguardas del equipo de la ESCorp (en un cometa, en el planeta principal) y los salvavidas lo evitan, en ese orden.
- Andando se suben las planchas (medio bloque) sin saltar: cambio de este port, en el original paraban como un muro.
- Los 16 cuadros de CroqueMotel (Motion Twin, CC BY-NC-SA 4.0, en `NOTICE`) son un añadido de este port: placas que se
  cuelgan en una pared, solo en la paleta creativa. En una partida creativa también se ponen los kubes del editor (los `.kube`
  de la carpeta `kubes`).
- El generador de planetas (versión 1, cambio de este port) sigue los pasos del original, pero cada paso, estructura y cristal
  de hexalita tiene su propio azar y las estructuras se ponen por regiones en un orden fijo: los planetas ya no son idénticos a
  los de la versión Flash, y añadir una estructura solo cambia el planeta dentro de su caja. Las partidas guardan los bloques
  por su nombre, así que los bloques nuevos de otra versión no las rompen. En la versión 2 la lava y las cascadas generadas
  rompen las hierbas y plantas que encuentran, en la 3 las cascadas corren desde su fuente, en la 4 la Tierra fértil de la
  Arboleda solo sustituye el suelo (en el original quedaba en el aire donde los agujeros lo habían vaciado) y ya no sale la
  aguja de roca recta, y en la 5 un cráter que llega al agua de un lago la cierra con una pared de tierra, sin árboles
  flotando; cada planeta conserva la versión con la que se visitó por primera vez.
- El multijugador es un añadido de este port: partidas hospedadas desde el juego o en un servidor dedicado, una galaxia por
  jugador, planetas abiertos a invitados, chat, gestores y derechos, y un servidor que decide todo lo que crea o destruye
  objetos. Ver "Multijugador" más arriba. Los iconos de candado y de cámara del mapa son de Kube (Motion Twin, CC BY-NC-SA 4.0,
  en `NOTICE`).
- Los eventos del calendario son un añadido de este port. El primero, del 1 al 31 de diciembre: el árbol de Navidad, una
  anomalía en alrededor de 1 de cada 5 planetas descubiertos esos días, con las hojas de Navidad (bloque nuevo) y nieve encima
  mientras dura el evento. Cada planeta guarda los eventos de su primera visita.
- Las plantas en caja son un añadido de este port: la dryadia urticante enjaulada, que hace daño, y 7 plantas en urna de vidrio,
  que ni curan ni hacen daño. Las dos plantas enjauladas curan o hacen daño también al tocar uno de sus lados (en el original,
  la caléndula enjaulada solo de pie encima).
- La brasa solidificada es un añadido de este port: como el nitrógeno sólido, pero en vez de helar el agua de su esfera la
  quita y no la deja entrar mientras está.
- La carga de eterium rompe la roca exótica, los fósiles y la bomba exótica, y la rosa solo el corazón negro (cambio de este port: en
  el original los rompía todos la carga rosa). Picar sin la carga que hace falta da un aviso (el original no decía nada).
- Al picar el bloque de debajo, la base de un cristal de hexalita y la planta escondida en la tierra glacial ya no se quedan
  flotando (cambio de este port: fallo del original).
- Las escaleras son un añadido de este port: siete escaleras (tablones, muros de roca y blindaje), que se ponen de cara al
  jugador y se suben andando, como las placas. Ninguna cuenta como casco en el hangar, y las cascadas y la lava no las
  rompen.
- Los nombres de los sectores, los sistemas y los planetas salen de la semilla del sector (cambio de este port: el original
  tenía los mismos 12 nombres de sistema en todos los universos). No se guardan: un universo de antes de la v1.1 recibe los
  nombres nuevos.
- Las losas de ensamblaje de la nave tienen que tocarse todas, formar un cuadrado de 2x2, tener 2 bloques vacíos encima cada
  una y alcanzarse a pie (regla de este port: antes de la v1.1 bastaba con una losa accesible). Las naves guardadas antes
  siguen volando hasta que se guardan otra vez en el hangar.
- La versión del navegador y su servidor de Eternaltwin son un añadido de este port (el original se jugaba en Flash en
  galaxy55.com, con su servidor). En el mundo de Eternaltwin el servidor guarda la partida (la pausa no tiene Guardar), solo
  hay bloques oficiales, el equipo cae siempre al suelo al morir y se comercia con el robot comerciante. El sitio lleva la
  barra de Eternaltwin y la galería de kubes (`/kubes`), donde el editor de kubes del navegador propone kubes originales que
  el equipo revisa: añadidos de este port.
- Cada muerte tiene su causa y su frase, el chat dice la hora, pone los nombres en color y burbujas encima de los jugadores
  cercanos, se abre también en el espacio, y los jugadores de un planeta ven quién llega y quién se va: añadidos de este
  port. También lo son la bienvenida a los jugadores nuevos y el anuncio del primero que entra en una anomalía muy rara.
- Un bloque excavado con una casilla vacía elegida no se vuelve a poner mientras se mantiene el botón (cambio de este port:
  en el original volvía a ponerse delante del jugador en el fotograma siguiente).
- Los kubes del editor pueden tener un nombre en cada idioma y una receta del sintetizador (página Bloque), y el editor tiene
  la forma Escalera: añadidos de este port.
- La Ciudad muerta desaparece: nunca se terminó (probabilidad 0 en el original, solo salía en Nueva partida, en creativo).
  Una partida cuyo bioma no conoce el juego se abre en Otoño.
- En creativo, la roca madre puesta por un jugador se puede romper (en solitario, el jugador; en multijugador, un
  administrador o un moderador); la del terreno, nunca (cambio de este port).
- Lo que falta está en `PENDIENTES.md`, los fallos en `ERRORES.md` y las ideas para más adelante en `IDEAS.md` (raíz del repositorio).
