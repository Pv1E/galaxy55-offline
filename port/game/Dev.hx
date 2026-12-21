import Common;
import Msg;
import EscorpUpgrades;

/**
 * Banco de pruebas (solo para desarrollo): ejecuta un guion de ordenes sobre una partida nueva, sin ventana a la vista ni teclado.
 *   hl galaxy55.hl --script=guion.txt [--bgbiome=BIAutumn] [--creative] [--blockcount] [--date=AAAA-MM-DD]
 *   (--date: otro dia para los eventos del calendario, CalendarEvents; port/dev/sapin_noel.txt)
 * Una orden por linea, "#" = comentario. Las coordenadas son del planeta salvo las de `tpl`, `setl` y `lookl` (locales a la nave).
 *   wait N                  esperar N actualizaciones
 *   until fade|tele X       esperar (600 actualizaciones como mucho) a que la opacidad del fundido o la carga del
 *                           teletransportador llegue a X
 *   tp x y z [yaw pitch]    colocar al jugador (z = "top" pone sobre el suelo)
 *   tpl x y z [yaw pitch]   igual, con coordenadas locales de la nave
 *   look yaw pitch          orientar la camara
 *   nudge dx dy [dz]        mover al jugador desde donde esta
 *   lookat x y z            mirar a ese punto (planeta)    lookl x y z   (nave)
 *   lookremote              multijugador: mirar a la cabeza del primer jugador que se ve en el planeta
 *   ship | planet           ir a la nave / bajar al planeta
 *   pilot | pilotgo dx dy | pilotkeys a l | pilotland | pilotstop   pilotar la nave (anadido del port): empezar, moverla de golpe,
 *                           mantener las teclas, dejarla con suavidad (como E) o ya mismo (print pilot|pilotcam)
 *   tele                    pisar de nuevo el teletransporte (o el rayo): si se cumplen las condiciones, transporta al rato
 *   tpdock dx dy [dz]       colocar al jugador respecto al centro y la base del rayo de la nave
 *   dockp dz Bloque|none    poner o romper (como al jugar) en la columna del rayo; dz = 0 es su bloque de arriba
 *   slot N                  elegir casilla (0 = excavador)
 *   give Bloque [n]         meter n bloques (50) en el inventario
 *   charge CPink N          dejar N cargas de ese tipo (CYellow, CBlue, CPink, CBonus; 0 = ninguna)
 *   deathdrop on|off        opcion de la partida en curso: dejar el equipo en el suelo al morir y con Mayus+K (SaveInfo.dropOnDeath)
 *   deathdrop oldship dx dy Bloque n   un contenedor de a bordo ("s") con n de Bloque a dx, dy del jugador, como en las
 *                           partidas de antes (morir a bordo ya no deja nada)
 *   print deathdrops        equipo dejado al morir o con Mayus+K (DeathDrops): inventario y cargas, creditos, contenedores
 *                           guardados en la partida y los que hay en el mundo
 *   die [CAUSA]             morir de verdad de esa causa (DeathCause: other, fall, lava, acid, drown, sand, embers, dryad, bomb;
 *                           sin CAUSA, other), como el dano que mata: en solo su aviso (print toast); en multijugador la linea de
 *                           todos en el chat (print chat), sin aviso. En creativo no se muere
 *   drop x y z Bloque [vida] soltar un bloque quieto (vida en segundos, 180)
 *   hand Bloque             poner ese bloque en la casilla elegida (como la paleta creativa)
 *   charge Tipo N           contador de cargas de ese tipo (CYellow, CBlue, CPink, CBonus) a N; 0 lo quita (print charges)
 *   tploose Bloque          poner al jugador a un bloque (x - 1) del primer suelto de ese bloque
 *   creative                pasar a creativo solo el modo de juego (la partida no cambia ni se guarda asi)
 *   creativegame            la partida de prueba pasa a ser creativa, como creada en creativo (se guarda asi)
 *   mode survival|creative  bascula de una partida creativa, como el boton de la paleta (GalaxyApp.switchMode); print mode
 *   modebutton              pulsar el boton de la bascula de la paleta o de la pantalla de inventario abiertas
 *   hidebutton              pulsar Devenir invisible / Redevenir visible de la paleta abierta (administrador en multijugador)
 *   set x y z Bloque|none   poner o quitar un bloque (como si el jugador lo hubiera hecho); setl = locales de la nave
 *   breakp x y z            romper un bloque como al jugar (suelta lo suyo); breakl = locales de la nave
 *   activate x y z          activar el bloque de esa celda (puertas, ordenadores); activatel = local; si abre un menu, el guion sigue en el
 *   synth N                 usar el ordenador del sintetizador N
 *   jet 1|0                 mantener Espacio (salto y jetpack)
 *   press|release TECLA...  pulsar o soltar teclas de verdad (shift, mouseright o una letra), p. ej. press shift k = Mayus+K;
 *                           mousemiddle = el boton del medio (copiar el bloque apuntado), como lo manda la ventana
 *   explore                 abrir el mapa de estrellas (explorador); expsys N / expgo x y / expinfo lo manejan; expbutton [N]
 *                           pulsa el boton N (0) de la ventana del planeta (1 = Abandonar)
 *   explabels [DESDE N]     nombres de los sistemas del sector (SectorLabels): en cuantos de N sectores (1000) desde la semilla
 *                           DESDE (1) se pisaban todos debajo del icono y cuantos se pisan ahora; expinfo dice donde va cada uno
 *   button N                activar el control N de la ventana de confirmacion o del menu abierto (print menu)
 *   comet force N|time S|speed|stats   cometas (anadido del port): el sistema N con cometa en cualquier franja; quedan S
 *                           segundos en la cometa; velocidad de la nave y tiempo de amarre; cometas de cada sistema (print comet)
 *   toast TEXTO             el aviso de abajo con TEXTO, como showToast (print toast: donde ha ido y si tapa algo)
 *   rowact N ACCION         en una pantalla de filas (Multijugador, accesos, Liberar una licencia), la accion ACCION de la fila N
 *                           (release, access, remove...), como al pulsarla (print menu)
 *   rowfocus N [ACCION]     la fila N con el foco (se ven sus acciones) y ACCION marcada, sin pulsarla (para las capturas)
 *   licenses clock H|open|credits N|forget|release   licencias de la ESCorp: adelantar H horas su reloj; abrir su pantalla;
 *                           dejar N creditos; quitar sus datos como en una partida antigua; abrir Liberar una licencia
 *                           (print licenses)
 *   walk avance [lado]      andar (1 = adelante, -1 = atras; 0 0 para parar)
 *   waitfor COSA [max]      esperar (como mucho max fotogramas, 2000 por defecto) a: map (mapa abierto), sector (la nave fuera
 *                           de los sistemas), window (ventana del mapa
 *                           abierta), system (dentro de un sistema), planet (jugando en un planeta), mother (jugando en la nave nodriza), ready (cargado: jugando
 *                           o en el mapa), mapready (mapa hecho y conectado), mponN (multijugador: otro jugador en tu planeta
 *                           N), mpatX (multijugador: otro jugador en X de la lista de jugadores: S espacio, H hangar, M nave
 *                           nodriza, P un planeta), mproleN (mi papel: 0 jugador, 1 moderador, 2 administrador), mphiddenN
 *                           (invisible para los demas: 1 si, 0 no); si no llega, lo dice
 *   waitfor ground          esperar a estar de pie en el suelo (el fotograma del aterrizaje tras una caida)
 *   waitfor jump            esperar a que la nave salte en el mapa (entrada o salida de un sistema); exprsys pulsa el sistema
 *                           abierto mas cercano al robot comerciante; exprinfo dice donde esta el robot y como se dibuja
 *   print land              aterrizaje: suelo, gravedad, aturdimiento (stun), cabeceo del casco (bobY), temblor y fundido
 *   perf start | perf stop ETIQUETA   mediciones por imagen desde start: media, mediana, p95 y maximo del intervalo entre imagenes (ms),
 *                           update y render, llamadas de dibujo y triangulos (GalaxyApp.perfStop); con --novsync dan el coste real
 *   print meshstats         triangulos de las mallas del planeta por tipo de material (opaco, hojas, alpha...): todos y los que
 *                           se dibujan en esta imagen (los de los trozos a la vista)
 *   print meshhide TIPO|none  oculta las mallas de ese tipo (opaco, hojas-7, hojas-1, alpha) para ver cuanto cuestan; none las muestra
 *   chunksort on|off        la pasada opaca de cerca a lejos (GameRenderer) o en el orden de la escena, como --nochunksort
 *   print mallas            casillas de World.meshes del planeta y de la nave: las que tienen malla y las libres, que se
 *                           reutilizan al rehacer un trozo (no crecen al fabricar una y otra vez con el sintetizador)
 *   key NOMBRE / unkey      pulsar y soltar una accion: dig, place, jump
 *   mine x y z              excavar ese bloque con el excavador y decir cuanto tarda (y con que potencia)
 *   print inv|pos|zones|drops|loose|chest|msg|shake|fade|block x y z|blockl x y z|around x y z r|ids x y z r|select|ship|map [z]|palette|invscreen|time|power|life|fov|sky|menu
 *   invscreen ORDEN         pantalla de inventario del modo aventura (anadido del port): open, close, drag A B, click N [r],
 *                           dbl N, rdrag A B..., down|up|move N [r], nav left|right|a|x|y; casillas 0-9, out (fuera), panel
 *   slots ORDEN             casillas con arrastrar y soltar (SlotGrid: la cantina), como invscreen: click C [r], drag A B, dbl C,
 *                           rdrag A B..., down|up|move C [r], nav left|right|up|down|a|x; casilla = zona:N, out; print slots
 *   storage ORDEN           stockage de la nave (ShipStorage): open, close, put Bloque n (al stockage), charge K n (cargas del
 *                           stockage), invcharge K n (cargas del inventario), forget (sin stockage, como una partida de antes);
 *                           K = yellow|blue|pink|hexalite; zonas de slots: 0 bloques, 1 cargas, 2 inventario, 3 sus cargas; print storage
 *   fadelog on|off          fundido de color de pantalla imagen por imagen, tal como lo pinta el HUD (opacidad y color); off
 *                           dice cuantas veces subio (destellos) y cuantas como mucho en un segundo (WCAG 2.3.1: 3)
 *   shop / shopclose        abrir y cerrar la tienda del robot;  buy|sell Bloque n   comprar o vender (print credits)
 *   contracts [close]       abrir y cerrar los contratos de la ESCorp; contracts slot N impone el periodo (-1 = la hora real);
 *                           contracts fill i [n] da n bloques (todos) del contrato i del tablero, contracts fill a J [n] los que
 *                           faltan (o n) al contrato en curso J; deliver i da lo que llevas a la linea i (todo: entregado; parte:
 *                           queda en curso), deliver a J al contrato en curso J; contracts abandon J lo abandona (con el panel
 *                           abierto, como su boton: pide confirmacion, button 1 = Si); contracts old los deja como en una
 *                           partida antigua (sin abandonados ni en curso); contracts empty vacia el inventario; print contracts;
 *                           contracts load RUTA lee otro contracts.json. Contrato especial: contracts fill s [n] da la tierra roja
 *                           que falta (o n), deliver s se la da; contracts full llena las casillas vacias (inventario lleno)
 *   kub [close|tab N|pick Bloque|page D|nav dx dy]   Base de datos ESCorp (anadido del port): abrirla, cerrarla, pestana, ficha,
 *                           categoria, flechas; kub forget|visit|see Bloque|got Bloque|break Bloque|load RUTA olvidan todo,
 *                           exploran el planeta, identifican, recuperan o rompen un bloque como al jugar, o leen otro kubindex.json;
 *                           kub anomaly ID cruza una anomalia, kub goanomaly N lleva junto a la N del planeta, kub all lo da todo
 *                           por recuperado; kub desc Bloque fr|en|es TEXTO pone (sin TEXTO quita) una descripcion de prueba en
 *                           memoria; print kub|kubdata|kuborder (orden de las fichas y las recetas)|kubdesc Bloque
 *   escorp [upgrades]       ordenador de a bordo > Contactar con la ESCorp (anadido del port) y, con upgrades, su pantalla de
 *                           Mejoras ESCorp (close lo cierra todo; print menu); escorp button pulsa Contactar con la ESCorp en el
 *                           ordenador abierto; escorp hexalite N deja N de hexalita; print upgrades
 *   upgrade ID [N]          mejora de la ESCorp sin pagar (EscorpUpgrades): por niveles o contador, a N (1); interruptor o de
 *                           una vez, comprada (N = 0: sin comprar; KEEP_MAIN, para el planeta principal de ahora)
 *   upgrade buy|on|off ID   comprar (pagando), encender o apagar, como los botones de su pantalla (sin confirmacion)
 *   buoys N                 deja N bouees de sauvetage (upgrade buoy N); print buoys: las de la partida y las de la barra
 *   savegame                guardar la partida (como F5, sin aviso)
 *   autosave                la guardada automatica de cada 2 minutos, en la vuelta siguiente (print toast: su aviso)
 *   ctxlost                 solo en el navegador: pierde de verdad el contexto WebGL (extension WEBGL_lose_context, loseContext) y
 *                           lo devuelve 2 s despues (restoreContext): la pagina guarda la partida y ensena su aviso de recargar
 *   genversion N            el planeta actual pasa a ser de la version N del generador (SaveInfo.genVersion; se nota al volver a
 *                           el); print gen: la del mundo cargado, la actual, la de la partida y las de los planetas visitados,
 *                           los eventos del calendario de hoy, del mundo cargado y de la partida (CalendarEvents) y la zona en la
 *                           que nieva sobre una anomalia (GalaxyApp.snowArea)
 *   events E1,E2|off        el planeta actual pasa a tener esos eventos del calendario de su primera generacion (SaveInfo.events;
 *                           off = ninguno; se nota al volver a el, como genversion)
 *   shipat DX DY            el punto de aterrizaje de la partida (SaveInfo.shipAt) DX DY mas alla de la nave, como si el
 *                           propietario del planeta la hubiera movido pilotando sin el jugador; se nota al volver (savegame, reload)
 *   date AAAA-MM-DD|MM-DD|off otro dia para los eventos del calendario desde ahora (como --date; off = el del reloj): el mundo
 *                           cargado no cambia, ni los planetas ya visitados (SaveInfo.events); lo que mira la fecha cada vez
 *                           si (la nieve sobre el Sapin de Noel) y los planetas que se pisan por primera vez
 *   snowtime S|off          la nieve que cae (Snow) parada en el instante S (segundos): los copos no caen ni se mecen, asi dos
 *                           capturas solo cambian por la camara (port/dev/nieve_vuelta.txt); off = sigue con el reloj
 *   seaflood [N]            dejar el contador de inundacion a N bloques (1) de la bajada del mar; seadrop la hace ya
 *   print sea|lightcheck    estado del mar; luz actual comparada con recalcular todo el planeta
 *   print prune             poda de los cambios (World.prune): pone una lampara en el suelo delante del jugador y lo vuelve a
 *                           dejar (la celda sale de los cambios) y quita y vuelve a poner una celda de agua del mar (se queda)
 *   print paldup            paleta creativa abierta: bloques y paginas, los que salen mas de una vez y donde estan las aguas
 *   print shipsig           la nave de a bordo como esta construida (bloques) y el plano de la partida (celdas); en el hangar,
 *                           solo el plano (port/dev/mp_hangar_refus_host.txt)
 *   shot nombre             captura en port/out/nombre.png ("%b" en el nombre = bioma del planeta); con GALAXY55_SHOTS (runall.ps1)
 *                           las capturas (shot, loadshot, expship, cover) van a esa carpeta
 *   loadshot nombre [N]     captura en la imagen N (5) de la siguiente carga de planeta (mientras carga el guion no corre)
 *   boot print | boot shot nombre   solo en las primeras lineas: se hacen en la pantalla de arranque (Generando el planeta...,
 *                           antes del menu): su texto y el idioma, o una captura. --syslang=fr: el sistema en frances (las
 *                           pruebas no miran el del PC)
 *   find Bloque [radio]     el bloque mas cercano a los pies del jugador (a menos de radio, 64; Bloque = none: el aire); en las
 *                           ordenes siguientes fx, fy y fz (o fx+1, fz-2...) son su celda. Solo dice algo si no hay ninguno;
 *                           print found: la celda encontrada. Sitios en vez de un bloque: find ship (donde aterrizo la nave),
 *                           find anomaly N|NOMBRE (la invisible: fz = lo alto del cubo), find shore [x y] (la orilla de shore
 *                           mas cercana a x y); shore tambien deja la suya en fx fy fz
 *   bench x y r z [Bloque|none] terreno conocido: en el cilindro de radio r alrededor de la columna x y, aire desde z hasta arriba
 *                           y debajo Bloque (BRock) en 3 celdas y en el aire que siga hasta llegar a algo; none: solo el aire.
 *                           Como set (cambios del jugador), sin decir nada: donde el terreno ya era asi no cambia la salida
 *   f2                      pulsa F2 (captura sin HUD en screenshots de la carpeta de datos); print shots las lista
 *   pause                   menu de pausa como Esc (el guion sigue; close lo cierra)
 *   newgame SEMILLA [acc..] Menu principal > Nueva partida como el jugador: pasa a Creativo, escribe la semilla, maneja la fila del bioma con
 *                           las acciones (izq / der = flechas, ok = Intro, clic< / clic> = clic en esas flechas, clicfila =
 *                           clic en el titulo de la fila) y pulsa Crear; seguir con waitfor planet y print biome
 *   tuto new|notuto [semilla] partida de aventura nueva en el espacio, con o sin tutorial; tuto step N; tuto skip (sin preguntar)
 *                           tuto goto|goin|mine|activate: junto al primer objetivo / dentro de su celda / excavarlo / activarlo
 *                           tuto spot N: el bloque N del tutorial (orden de print tuto) en fx fy fz, aun despues de pasarlo
 *   print tuto              paso del tutorial, objetivos marcados, sus bloques en el planeta y el texto (tambien en el mapa)
 *   menu                    Menu principal (guarda la partida, como desde la pausa); el guion sigue en los menus de inicio
 *   devsaves N              borra las partidas de la carpeta de datos de prueba y crea N de ejemplo (solo con GALAXY55_DATA)
 *   savecopy RUTA           copia la partida RUTA (.g55, o un .json de antes y su .png, que se migra al jugarla) a la carpeta de
 *                           datos de prueba, la primera de la lista (solo con GALAXY55_DATA)
 *   breaksave               corta por la mitad el .g55 de la primera partida de la lista y borra sus copias (.tmp, .bak): ya no se
 *                           puede leer ni modificar (solo con GALAXY55_DATA; la lista abierta no se entera hasta volver a abrirla)
 *   unknownsave NOMBRE      guarda aparte una copia de la partida en curso con bloques que esta version no conoce (UnknownBlocks:
 *                           BDesconocido1..3) en cada sitio que guarda bloques: inventario, cantina, terreno, nave, nave del hangar,
 *                           planeta visitado y precios del robot (como una partida de una version con mas bloques); la primera de la lista
 *   print unknown           bloques desconocidos de cada partida (UnknownBlocks), md5 de su .g55 y copias de saves/backups
 *   migrate ID [upstream|fork] vuelve a migrar la partida .json de antes ID (copia en saves/backups) con la tabla de esa linea
 *                           (SaveNames; sin linea, la otra que la de este juego)
 *   tap TECLA               pulsar y soltar una tecla: up down left right enter esc tab space pgup pgdown numpad+ numpad- o una letra
 *   type TEXTO              escribir el resto de la linea en el campo de texto en el que se esta escribiendo
 *   print palnames          bloques que deja la busqueda de la paleta creativa (Tab o clic en ella para escribir, y type)
 *   wheel N                 rueda del raton (N > 0 = hacia abajo), donde lo dejo la ultima orden mouse
 *   webwheel MODO D1 D2...  un gesto de eventos wheel del navegador (deltaY D1, D2... cada 16 ms, tras una pausa), pasados a pasos
 *                           por WheelSteps como en la pagina; dice los pasos y los de antes (uno por evento). MODO: mac (Chrome o
 *                           Safari en un Mac, trackpad o rueda: pixeles y wheelDeltaY = -3 x deltaY; una muesca es 4.000244140625),
 *                           win (Chrome en Windows: 100 px y wheelDeltaY 120 por muesca), lines (Firefox con rueda: deltaMode 1), px
 *                           (pixeles sin wheelDeltaY: Firefox con trackpad); shift-MODO: con Mayus, en horizontal (deltaX) como macOS
 *   print wheels            ruedas que ha recibido la ventana (de SDL o de las ordenes) desde el ultimo print wheels
 *   waitfor wheelsN         esperar a que la ventana reciba N ruedas (port/dev/rueda_sdl.ps1 las manda a la ventana de verdad)
 *   waitfor toasttextTEXTO  esperar a que el aviso de abajo se vea con TEXTO (sin espacios: toasttextToujours, el de la inactividad)
 *   chatopt OPCION 0|1      Opciones > Chat (se guarda): mydeath, deaths, joins, planet; print chat solo dice las lineas que
 *                           dejan ver (y cuantas esconden), print chatopt las cuatro
 *   wheelwrap 0|1|old       opcion Rueda del raton en bucle (se guarda); old quita el campo de settings.json, como el de una version
 *                           anterior (vale al abrir el juego la proxima vez); print wheelwrap: la opcion y lo que dice settings.json
 *   mouse X Y [click|down|up] llevar el raton a ese punto de la zona 1280x720 (y hacer clic, o solo apretar o soltar: arrastrar)
 *   print menu|saves        pantalla de menu abierta y su foco / partidas guardadas (waitfor menu: el menu y su fondo listos)
 *   mp fakeplayers N        multijugador: N jugadores inventados en la lista del cliente (Tab) para probar listas largas
 *   mp fakecontracts ID N   multijugador, solo el anfitrion: su servidor le pone al jugador ID N contratos en curso y se los manda
 *   mp loose ID Bloque N    multijugador, solo el anfitrion: su servidor suelta N sueltos de uno a los pies del jugador ID
 *                           (SPatch "contracts"), como un servidor roto u hostil; el juego toma como mucho los de un tablero
 *   print players           multijugador: la lista de jugadores (Tab), donde esta cada uno y el codigo del servidor
 *   print join              multijugador, Rejoindre: derechos en el planeta, donde sale la nave al despegar y planeta de la partida
 *   print mouse             donde cree el juego que esta el puntero (pixeles de la ventana, zona 1280x720) y el cursor del sistema
 *   print helmet            casco (filtro de la visera): OK si tiene la escala de la ventana actual y tapa sus cuatro bordes,
 *                           DESAJUSTADO si se quedo con el tamano de una ventana anterior (port/dev/ordinateur_resize.txt)
 *   kube ORDEN              editor de kubes abierto (screen kubes): load BLOQUE (copiar un bloque del juego), shape ID, face NOMBRE,
 *                           paint x0 y0 x1 y1 AARRGGBB (rectangulo de la cara, 0 = borrar), name TEXTO, tab 0|1, file N (cargar el
 *                           .kube N de Mis kubes), save, tile N (mosaico N x N x N de la vista previa), zoom Z (el paso de zoom
 *                           mas cercano), view (vista fija de los iconos, sin girar), px X Y [N] (escribe N pixeles de la cara desde
 *                           X, Y hacia la derecha, sin el bloque flotante); print kube (tambien herramienta, seleccion, bloque
 *                           flotante, portapapeles y linea). Seleccion, linea y portapapeles se prueban con mouse, press y tap
 *   edkube ORDEN            kubes del editor puestos en una partida creativa (EditorKubes; solo con GALAXY55_DATA): import RUTA
 *                           [ARCHIVO] copia un .kube a la carpeta kubes, make ARCHIVO FORMA opaque|cutout|blend AARRGGBB NOMBRE
 *                           crea uno de ese color con el borde oscuro, fill N crea N cubos lot-1..N, delete ARCHIVO, clear vacia
 *                           la carpeta, refresh la vuelve a leer como al empezar a jugar. En hand, give, set...: kube:ARCHIVO[/variante]
 *   print edkubes|edsave    kubes del editor cargados / los de la partida guardada en disco (celdas, casillas, de remplazo)
 *   print anomalies         anomalias del planeta (World.anomalies): numero, tipo, estructura, origen y caja en coordenadas
 *                           del mundo, y en las que esta el jugador (GameView.anomaliesHere: la tecla F en creativo)
 *   print overlay           multijugador: si hay una pantalla encima (GalaxyApp.menuOpen) y si se ven el chat y los nombres
 *                           de los demas (con una pantalla encima, no)
 *   uifit [NOMBRE]          lo que se sale de su sitio en lo que se ve, con la ventana y el idioma de ahora (UiFit): un texto fuera
 *                           de su boton, de su panel o de la ventana, textos o botones encima de otros. port/dev/ui_fit.ps1
 *                           recorre las pantallas en los tres idiomas y en varios tamanos de ventana
 *   toast CLAVE [S]         el aviso de abajo con Lang.t(CLAVE) (o el texto) durante S segundos (0,7)
 *   buttonk CLAVE           activa el control de la ventana o del menu abierto cuyo texto es Lang.t(CLAVE)
 *   ask password|create|server|kubes|newgen   abre esa ventana de Multijugador (o el editor de kubes, con su invitacion tras
 *                           kubeinvite; newgen: la pregunta de una partida de un generador mas reciente, la mas larga)
 *   giftnotice N DE         el aviso violeta de N regalos recibidos (1: de DE), como al recibirlos
 *   quit
 */
class Dev {

	static var shoreX = 0;
	static var shoreY = 0;
	/** orden mode / print mode: modo en curso, lo que es de la partida y lo que esta abierto */
	static function modeInfo( app : GalaxyApp, g : GameView ) : String {
		var palBtn = false;
		if( app.palette != null ) for( c in app.palette ) if( Std.isOfType(c, Ui.Button) ) palBtn = true;
		return (g.creative ? "creativo" : "supervivencia") + (g.hangar != null ? " (hangar)" : g.info.mothership == true ? " (nodriza)" : "") + " | partida " + (g.info.creative == true ? "creativa" : "de aventura")
			+ " survival=" + g.info.survival + " bascula=" + (g.canSwitchMode() ? "si" : "no")
			+ " licencias=" + (Licenses.unlimited(g.info) ? "sin limite" : "limitadas") + " pilotar=" + (g.pilotLicensed() ? "si" : "no")
			+ " kubindex=" + (Kubindex.full(g.info) ? "completo" : "parcial") + " | paleta=" + (app.palette != null ? "abierta" + (palBtn ? " con boton" : "") : "cerrada")
			+ " inventario=" + (app.invScreen != null ? "abierto" + (app.invScreen.corner != null ? " con boton" : "") : "cerrado");
	}

	/** vida y tiempo de juego del ultimo `print life` (para el ritmo de curacion) */
	static var lifeV = 0.;
	static var lifeT = -1.;

	/** mensajes de seguimiento del juego (orden `trace`) */
	public static var trace = false;
	/** el guion abrio la pausa (orden `pause`): sigue ejecutandose en pausa */
	public var inPause = false;
	/** el guion volvio al menu principal (orden `menu`): sigue ejecutandose en los menus de inicio */
	public var inMenu = false;
	/** la invitacion del Discord al entrar en el editor de kubes (GalaxyApp.askKubeInvite): los guiones entran sin ella, salvo
	    despues de la orden `kubeinvite`, que la deja como la primera vez: sale al entrar y ya no (`kubeinvite 0` la quita) */
	public var kubeInvite = false;
	/** donde dejo el raton la ultima orden `mouse` (pixeles de la ventana), para `wheel` */
	var mousePos : Array<Float>;
	/** ruedas recibidas por la ventana desde el ultimo print wheels (hxd.Event.wheelDelta) */
	var wheelLog : Array<Float> = [];
	/** reloj de la orden webwheel (ms, el timeStamp de los eventos del navegador) */
	var webClock = 0.;
	/** tecla de la orden `tap`, que se suelta en la siguiente actualizacion */
	var tapKey = -1;
	var lines : Array<String>;
	var pc = 0;
	var waiting = 0;
	var waitCond : String = null;
	var waitMax = 0;
	/** orden `mine` en curso: celda, bloque y cuando se empezo */
	var mining : { x : Int, y : Int, z : Int, b : Block, t0 : Float, power : Float };
	/** orden `until`: "fade" o "tele", el valor que se espera y las actualizaciones que quedan como mucho */
	var untilWhat : String;
	var untilValue = 0.;
	var untilLeft = 0;
	var loadShot : String;
	var loadShotWait = 0;
	/** orden fadelog: imagenes vistas, ultima opacidad y color pintados, opacidad mas baja y color desde la ultima subida,
	    cuando subio (playSeconds) y el maximo de opacidad */
	var fadeLog : { frames : Int, t0 : Float, a : Float, col : Int, low : Float, riseCol : Int, rises : Array<Float>, steps : Array<Float>, max : Float };

	public function new( path : String ) {
		UiFit.track();
		// las ruedas que recibe la ventana, de SDL o de las ordenes wheel y webwheel (print wheels, waitfor wheelsN)
		hxd.Window.getInstance().addEventTarget(function( e : hxd.Event ) if( e.kind == EWheel ) wheelLog.push(e.wheelDelta));
		lines = sys.io.File.getContent(path).split("\n").map(StringTools.trim).filter(function(l) return l != "" && l.charAt(0) != "#");
		// un guion guardado con el BOM de UTF-8 (por un editor): su primera linea no era ni comentario ni orden conocida. Sin el BOM
		// se vuelve a mirar
		if( lines.length > 0 && StringTools.startsWith(lines[0], "\u{FEFF}") ) {
			var l = StringTools.trim(lines[0].substr(1));
			if( l == "" || l.charAt(0) == "#" ) lines.shift() else lines[0] = l;
		}
	}

	static function bk( name : String ) : Block {
		// kube:ARCHIVO[/variante]: un kube del editor cargado (EditorKubes)
		if( StringTools.startsWith(name, "kube:") ) {
			var p = name.substr(5).split("/");
			var b = EditorKubes.block(p[0], p.length > 1 ? Std.parseInt(p[1]) : 0);
			if( b == null ) throw "kube del editor no cargado: " + name;
			return b;
		}
		var k = Type.createEnum(BlockKind, name);
		return Block.get(k);
	}

	static function f( s : String ) return Std.parseFloat(s);

	/**
	 * \u{HEX} (un caracter cualquiera: emoji, U+202E, NUL), \n, \t y \\ en type, mp say y pseudo: los guiones prueban lo que no se
	 * escribe en un .txt (port/dev/mp_seguridad_host.txt)
	 */
	static function unescape( s : String ) : String {
		if( s.indexOf("\\") < 0 ) return s;
		var out = new StringBuf(), i = 0;
		while( i < s.length ) {
			var c = s.charAt(i++);
			if( c != "\\" || i >= s.length ) {
				out.add(c);
				continue;
			}
			var k = s.charAt(i++);
			switch( k ) {
			case "n": out.add("\n");
			case "t": out.add("\t");
			case "u" if( s.charAt(i) == "{" && s.indexOf("}", i) > i ):
				var end = s.indexOf("}", i);
				var v = Std.parseInt("0x" + s.substring(i + 1, end));
				if( v != null ) out.add(String.fromCharCode(v));
				i = end + 1;
			default: out.add(k);
			}
		}
		return out.toString();
	}

	/** carpeta de las capturas de los guiones: GALAXY55_SHOTS (runall.ps1) o port/out */
	public static var SHOTS = {
		var d = Sys.getEnv("GALAXY55_SHOTS");
		d == null || d == "" ? "port/out" : d;
	};

	/** ruta de la captura NOMBRE (sin .png) */
	public static function shotPath( name : String ) return SHOTS + "/" + name + ".png";

	/** celda de la ultima orden find (fx, fy, fz) */
	var found : { x : Int, y : Int, z : Int };
	/** bloques del tutorial de la ultima orden tuto spot (TutoInfo.spots: siguen despues de pasar el tutorial) */
	var tutoSpots : Array<Int>;

	/** fx, fy y fz (con +N o -N, N puede llevar decimales) en una orden: la celda de la ultima orden find */
	function foundCoord( s : String ) : String {
		var r = ~/^f([xyz])([+-][0-9.]+)?$/;
		if( !r.match(s) ) return s;
		if( found == null ) throw s + " sin una orden find antes";
		var v = switch( r.matched(1) ) { case "x": found.x; case "y": found.y; default: found.z; };
		return "" + (v + (r.matched(2) == null ? 0 : Std.parseFloat(r.matched(2))));
	}

	/**
	 * orden find: el bloque kb (null = aire) mas cercano a la celda de los pies, en una esfera de radio r. Solo dice algo si no lo
	 * encuentra (print found): un guion que lo usa en vez de coordenadas fijas dice lo mismo que antes
	 */
	function findBlock( w : World, g : GameView, name : String, r : Int ) {
		var kb = name == "none" ? null : bk(name);
		var cx = Math.floor(g.px), cy = Math.floor(g.py), cz = Math.floor(g.pz);
		var best = r * r + 1, bx = 0, by = 0, bz = 0;
		for( dz in -r...r + 1 ) {
			var z = cz + dz;
			if( z < 0 || z >= World.HEIGHT ) continue;
			for( dy in -r...r + 1 )
				for( dx in -r...r + 1 ) {
					var d = dx * dx + dy * dy + dz * dz;
					if( d >= best || w.block(cx + dx, cy + dy, z) != kb ) continue;
					best = d;
					bx = cx + dx;
					by = cy + dy;
					bz = z;
				}
		}
		if( best > r * r ) {
			found = null;
			Sys.println("find " + name + ": ninguno a menos de " + r);
			return;
		}
		var s = w.size;
		found = { x : ((bx % s) + s) % s, y : ((by % s) + s) % s, z : bz };
	}

	/**
	 * orden find con un sitio en vez de un bloque (sin mover al jugador ni decir nada si lo encuentra):
	 *   find ship               donde aterrizo la nave (print ship): fz = el suelo
	 *   find anomaly N|NOMBRE   la anomalia N del planeta o la primera con ese nombre (World.anomalies); fz = su z (la invisible:
	 *                           lo alto del cubo, z + h)
	 *   find shore [x y]        la orilla (como shore: agua al nivel del mar con suelo seco al lado en x + 1) mas cercana a x y, o
	 *                           la primera; fz = el agua de arriba del mar
	 * false si no es un sitio (find de un bloque)
	 */
	function findPlace( w : World, g : GameView, a : Array<String> ) : Bool {
		switch( a[1] ) {
		case "ship":
			found = g.ship == null ? null : { x : Std.int(g.ship.x), y : Std.int(g.ship.y), z : Std.int(g.ship.z) };
			if( found == null ) Sys.println("find ship: sin nave");
		case "anomaly":
			var an = null;
			for( p in w.anomalies() ) if( an == null && p.n == a[2] ) an = p;
			if( an == null && ~/^[0-9]+$/.match(a[2]) ) an = w.anomalies()[Std.parseInt(a[2])];
			// la Invisible: arriba de su cubo (su caja: del suelo a lo mas alto); las demas: su origen
			found = an == null ? null : { x : an.x, y : an.y, z : an.id == "invisible" ? an.box[5] : an.z };
			if( found == null ) Sys.println("find anomaly " + a[2] + ": no hay (" + [for( p in w.anomalies() ) p.n].join(" ") + ")");
		case "shore":
			var hx = a.length > 3 ? Std.parseInt(a[2]) : -1, hy = a.length > 3 ? Std.parseInt(a[3]) : -1, best = -1;
			found = null;
			for( y in 0...w.size )
				for( x in 0...w.size ) {
					if( (found != null && hx < 0) || !isShore(w, x, y) ) continue;
					var dx = Std.int(Math.abs(x - hx)), dy = Std.int(Math.abs(y - hy));
					if( dx > w.size >> 1 ) dx = w.size - dx;
					if( dy > w.size >> 1 ) dy = w.size - dy;
					var d = hx < 0 ? 0 : dx * dx + dy * dy;
					if( found != null && d >= best ) continue;
					best = d;
					found = { x : x, y : y, z : w.waterLevel() - 1 };
				}
			if( found == null ) Sys.println("find shore: no hay orilla");
		case "lake":
			// find lake [R]: agua del mar de al menos 4 de hondo con agua en la superficie (y aire encima) en un radio R (8) alrededor;
			// la celda de arriba del primero (fz = la capa de arriba del agua, la del nivel del mar). No depende del sitio del lago en
			// la version del generador
			var r = a.length > 2 ? Std.parseInt(a[2]) : 8;
			found = null;
			for( y in 0...w.size )
				for( x in 0...w.size )
					if( found == null && isLake(w, x, y, r) ) found = { x : x, y : y, z : w.waterLevel() };
			if( found == null ) Sys.println("find lake: no hay lago de radio " + r);
		default:
			return false;
		}
		return true;
	}

	/** lago de find lake: 4 capas de agua desde la de arriba (la del nivel del mar) en x y, y esa capa con agua y aire encima en un
	    radio r */
	static function isLake( w : World, x : Int, y : Int, r : Int ) : Bool {
		var wl = w.waterLevel();
		inline function water( x : Int, y : Int, z : Int ) {
			var b = w.block(x, y, z);
			return b != null && b.type == BTWater;
		}
		for( d in 0...4 ) if( !water(x, y, wl - d) ) return false;
		for( dy in -r...r + 1 )
			for( dx in -r...r + 1 )
				if( dx * dx + dy * dy <= r * r && (!water(x + dx, y + dy, wl) || w.block(x + dx, y + dy, wl + 1) != null) ) return false;
		return true;
	}

	/** orilla de shore: agua al nivel del mar en x y, suelo en x + 1 a esa altura y aire dos mas arriba */
	static function isShore( w : World, x : Int, y : Int ) : Bool {
		var wl = w.waterLevel();
		var b = w.block(x, y, wl - 1);
		if( b == null || b.type != BTWater ) return false;
		var s = w.block(x + 1, y, wl - 1);
		return s != null && s.collide && w.block(x + 1, y, wl + 1) == null;
	}

	/**
	 * orden bench: aire desde z hasta arriba en el cilindro y, si floor no es null, floor en las 3 celdas de debajo y en el aire
	 * que siga debajo hasta llegar a algo (una meseta maciza, sin cuevas justo debajo). No dice nada: donde el terreno ya era asi
	 * no cambia ni la salida del guion (lo cambiado se ve con count / top / print block)
	 */
	static function bench( w : World, x : Int, y : Int, r : Int, z : Int, floor : Block ) {
		for( dy in -r...r + 1 )
			for( dx in -r...r + 1 ) {
				if( dx * dx + dy * dy > r * r ) continue;
				var cx = x + dx, cy = y + dy;
				for( zz in z...World.HEIGHT - 1 )
					if( zz >= 1 && w.block(cx, cy, zz) != null ) w.setBlock(cx, cy, zz, null);
				if( floor == null ) continue;
				var zz = z - 1;
				while( zz >= 1 && (zz >= z - 3 || w.block(cx, cy, zz) == null) ) {
					if( w.block(cx, cy, zz) != floor ) w.setBlock(cx, cy, zz, floor);
					zz--;
				}
			}
	}

	/** orden edkube: los .kube de la carpeta kubes de los datos de prueba (EditorKubes) */
	static function editorKube( app : GalaxyApp, g : GameView, a : Array<String> ) {
		var data = Sys.getEnv("GALAXY55_DATA");
		if( a[1] != "refresh" && (data == null || data == "") ) {
			Sys.println("edkube: solo con GALAXY55_DATA (devrun.ps1)");
			return;
		}
		var dir = KubeData.dir();
		switch( a[1] ) {
		case "import":
			var id = a.length > 3 ? a[3] : EditorKubes.idOf(a[2]);
			sys.io.File.copy(a[2], dir + "/" + id + ".kube");
			Sys.println("edkube: " + a[2] + " -> kubes/" + id + ".kube");
		case "make":
			// la forma pedida, de un color y con el borde mas oscuro en todas sus caras
			var k = new KubeData(a.slice(6).join(" "));
			k.shape = KubeData.shapeById(a[3]);
			k.render = ["opaque", "cutout", "blend"].indexOf(a[4]);
			if( k.render < 0 ) k.render = 0;
			if( k.shape.id == "door" ) k.box = KubeData.BOXES.get("door").copy();
			if( k.shape.id == "box" ) k.box = KubeData.BOXES.get("slab").copy();
			if( k.shape.id == "painting" ) k.box = KubeData.BOXES.get("pcenter").copy();
			var c = (Std.parseInt("0x" + a[5].substr(0, 2)) << 24) | Std.parseInt("0x" + a[5].substr(2));
			var edge = (c & 0xFF000000) | ((c >> 1) & 0x7F7F7F);
			for( f in 0...KubeData.FACES.length )
				for( y in 0...KubeData.SIZE ) for( x in 0...KubeData.SIZE )
					k.faces[f][y * KubeData.SIZE + x] = x < 2 || y < 2 || x > KubeData.SIZE - 3 || y > KubeData.SIZE - 3 ? edge : c;
			var path = dir + "/" + a[2] + ".kube";
			// KubeData.save escribe en k.file si ya existe en la carpeta: asi el archivo se llama como se pide
			sys.io.File.saveContent(path, "");
			k.file = path;
			k.save(null, [for( _ in KubeData.FACES ) false]);
			Sys.println("edkube: kubes/" + a[2] + ".kube '" + k.name + "' " + k.shape.id + " " + k.blockType());
		case "fill":
			// fill N: N cubos de prueba (lot-1 ... lot-N), para pasar de EditorKubes.MAX
			var n = Std.parseInt(a[2]);
			for( i in 0...n ) {
				var k = new KubeData("Lot " + (i + 1));
				for( f in 0...KubeData.FACES.length ) for( p in 0...KubeData.SIZE * KubeData.SIZE ) k.faces[f][p] = 0xFF000000 | ((i * 37) & 0xFF) << 16 | ((i * 91) & 0xFF) << 8 | 0x80;
				var path = dir + "/lot-" + (i + 1) + ".kube";
				sys.io.File.saveContent(path, "");
				k.file = path;
				k.save(null, [for( _ in KubeData.FACES ) false]);
			}
			Sys.println("edkube: " + n + " kubes lot-N en kubes/");
		case "delete":
			sys.FileSystem.deleteFile(dir + "/" + a[2] + ".kube");
			Sys.println("edkube: kubes/" + a[2] + ".kube borrado");
		case "clear":
			for( p in KubeData.list() ) sys.FileSystem.deleteFile(p);
			Sys.println("edkube: carpeta kubes vacia");
		case "names", "recipe":
			// names ARCHIVO es|en|fr TEXTO: su nombre en ese idioma; recipe ARCHIVO CUANTOS BLOQUE:forma:lado...: su receta, craftable
			// (BLOQUE: un BlockKind o kube:ARCHIVO; forma single, line o square). Se vuelve a guardar sin su miniatura
			var path = dir + "/" + a[2] + ".kube", k = KubeData.load(path);
			if( k == null ) {
				Sys.println("edkube: no se puede leer kubes/" + a[2] + ".kube");
				return;
			}
			if( a[1] == "names" ) k.names[KubeCore.LANGS.indexOf(a[3])] = a.slice(4).join(" ");
			else {
				k.craftable = true;
				k.recipe = { count : Std.parseInt(a[3]), layers : [for( l in a.slice(4) ) {
					var p = l.split(":"), size = Std.parseInt(p.pop()), shape = KubeCore.LAYER_SHAPES.indexOf(p.pop());
					{ shape : shape, size : size, ref : p.join(":") };
				}] };
			}
			k.save(null, [for( _ in KubeData.FACES ) false]);
			Sys.println("edkube: kubes/" + a[2] + ".kube nombres " + k.names.join("|") + " receta " + haxe.Json.stringify(KubeCore.recipeToJson(k.recipe)));
		case "refresh":
			if( g != null ) EditorKubes.attach(g.info) else EditorKubes.refresh();
			Sys.println(EditorKubes.devInfo());
		default:
			Sys.println("edkube: orden desconocida " + a[1]);
		}
	}

	/**
	 * print edsave: los kubes del editor de la partida guardada en disco (SaveArchive: sus nombres "editor:<archivo>#<variante>" en
	 * la tabla de bloques), cuantas celdas y casillas los usan, y cuantos quedan en bloques de remplazo al leerla ahora
	 */
	static function editorSave( app : GalaxyApp ) {
		var info = app.curInfo();
		if( info == null ) {
			Sys.println("edsave: sin partida");
			return;
		}
		var disk = SaveData.read(info.id);
		if( disk == null ) {
			Sys.println("edsave: no se puede leer: " + SaveData.lastError);
			return;
		}
		var ids = [], cells = 0, slots = 0, waiting = 0;
		SaveNames.mapBlocks(disk, function(k, where) {
			var b = Block.all[k];
			var n = SaveNames.placeholderName(b);
			var e = n != null ? SaveNames.parseEditor(n) : null;
			var id = e != null ? e.id : EditorKubes.idOfBlock(b);
			if( id == null ) return k;
			if( ids.indexOf(id) < 0 ) ids.push(id);
			if( where == "items" ) slots++ else cells++;
			if( e != null ) waiting++;
			return k;
		});
		ids.sort(Reflect.compare);
		Sys.println("edsave: " + (ids.length == 0 ? "sin kubes del editor" : "kubes " + ids.join(",") + " | celdas " + cells + " | casillas " + slots
			+ " | en bloques de remplazo " + waiting) + " | desconocidos " + UnknownBlocks.total(UnknownBlocks.count(disk)));
	}

	/**
	 * savecopy: copia una partida (.g55, o un .json de antes y su .png) a la carpeta de datos de prueba, con la fecha de ahora (la
	 * primera de la lista). Un .json se queda asi: se migra al jugarla
	 */
	static function saveCopy( path : String ) {
		var data = Sys.getEnv("GALAXY55_DATA");
		if( data == null || data == "" ) {
			Sys.println("savecopy: solo con GALAXY55_DATA (devrun.ps1)");
			return;
		}
		if( !sys.FileSystem.exists(path) ) {
			Sys.println("savecopy: no existe " + path);
			return;
		}
		var id = haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(path));
		if( StringTools.endsWith(path, ".g55") ) {
			var info = SaveArchive.decode(sys.io.File.getBytes(path), id);
			info.saved = Date.now().getTime();
			SaveArchive.writeFile(SaveData.archivePath(id), SaveArchive.encode(info, null, sys.io.File.getBytes(path)));
			Sys.println("savecopy: " + id + " '" + info.name + "'");
			return;
		}
		var o : Dynamic = haxe.Json.parse(sys.io.File.getContent(path));
		o.id = id;
		o.saved = Date.now().getTime();
		sys.io.File.saveContent(SaveData.jsonPath(id), haxe.Json.stringify(o, null, "  "));
		var png = haxe.io.Path.withoutExtension(path) + ".png";
		if( sys.FileSystem.exists(png) ) sys.io.File.copy(png, SaveData.thumbPath(id));
		Sys.println("savecopy: " + id + " '" + o.name + "'");
	}

	/** breaksave: la primera partida de la lista deja de poder leerse (prueba de los errores al modificarla: Continuar > Modificar) */
	static function breakSave() {
		var data = Sys.getEnv("GALAXY55_DATA");
		if( data == null || data == "" ) {
			Sys.println("breaksave: solo con GALAXY55_DATA (devrun.ps1)");
			return;
		}
		var l = SaveData.list();
		if( l.length == 0 ) {
			Sys.println("breaksave: no hay partidas");
			return;
		}
		var p = SaveData.archivePath(l[0].id);
		var b = sys.io.File.getBytes(p);
		sys.io.File.saveBytes(p, b.sub(0, b.length >> 1));
		for( e in [".tmp", ".bak"] ) if( sys.FileSystem.exists(p + e) ) sys.FileSystem.deleteFile(p + e);
		Sys.println("breaksave: '" + l[0].name + "' cortada (" + (b.length >> 1) + " de " + b.length + " bytes)");
	}

	/**
	 * unknownsave: la partida en curso, guardada aparte con bloques que esta version no conoce (nombres BDesconocido1..3) en cada
	 * sitio que guarda bloques (UnknownBlocks): inventario, cantina, terreno, nave, nave del hangar, planeta visitado y precios
	 */
	static function unknownSave( g : GameView, name : String ) {
		if( g == null ) {
			Sys.println("unknownsave: no hay partida en curso");
			return;
		}
		var info : SaveData.SaveInfo = haxe.Json.parse(haxe.Json.stringify(g.toInfo()));
		var u = [for( i in 1...4 ) SaveNames.resolve("BDesconocido" + i).index];
		info.id = SaveData.newId();
		info.name = name;
		info.saved = Date.now().getTime();
		while( info.inv.t.length < 2 ) info.inv.t.push(null);
		info.inv.t[0] = { k : u[0], n : 64 };
		info.inv.t[1] = { k : u[1], n : 10 };
		if( info.chests == null ) info.chests = [];
		info.chests.push({ key : "p0:1,1,1", t : [{ k : u[2], n : 5 }, null, null, null] });
		// terreno: delante del jugador, una celda y la de encima con nivel de agua (bits altos: World.applySaved)
		var s = g.world.size;
		inline function cell( x : Int, y : Int, z : Int, size : Int ) return ((((x % size) + size) % size + (((y % size) + size) % size) * size) << World.ZBITS) | z;
		var x = Std.int(g.px + Math.cos(g.yaw) * 3), y = Std.int(g.py + Math.sin(g.yaw) * 3), z = Std.int(g.pz) + 1;
		info.edits = info.edits.concat([cell(x, y, z, s), u[0], cell(x, y, z + 1, s), u[1] | (3 << 16)]);
		// nave: un cambio a bordo y una celda de la nave del hangar (la primera que no hace falta para jugar)
		info.shipEdits = (info.shipEdits != null ? info.shipEdits : []).concat([cell(10, 10, 5, Const.SIZE), u[2]]);
		var raw = haxe.zip.Uncompress.run(Hangar.currentShip(info));
		var p = 3;
		while( p + 1 < raw.length ) {
			var id = raw.get(p) | (raw.get(p + 1) << 8);
			if( id != 0 && !SaveNames.isPlaceholder(Block.all[id]) && !Block.all[id].k.match(BShipEntry | BShipComputer | BCrafter | BCrafterComputer) ) break;
			p += 2;
		}
		raw.set(p, u[1] & 0xFF);
		raw.set(p + 1, u[1] >> 8);
		info.shipData = haxe.crypto.Base64.encode(haxe.zip.Compress.run(raw, 9));
		// un planeta ya visitado y los precios del robot (la partida de prueba, creativa, aun no tiene universo ni robot: se crean)
		if( info.uni == null )
			info.uni = { seed : info.seed, planetId : 0, pos : [2, 0], start : { seed : info.seed, biome : info.biome, size : info.sizeChunks }, planets : [],
				licenses : [0], main : 0, mainChanges : 0, abandoned : [], gone : [] };
		if( info.uni.planets.length == 0 ) info.uni.planets.push({ id : 1, edits : [], genVersion : gen.Generator.VERSION });
		info.uni.planets[0].edits = info.uni.planets[0].edits.concat([cell(1, 1, 60, 128), u[0]]);
		if( info.market == null ) info.market = Market.create();
		info.market.items.push({ key : "b" + u[0], bought : 1., sold : 0. });
		SaveData.write(info, null, false);
		var r = UnknownBlocks.count(info);
		Sys.println("unknownsave: " + info.id + " '" + name + "' " + UnknownBlocks.where(r) + " nombres " + r.names.join(","));
	}

	/** print unknown: bloques desconocidos de cada partida (leida entera), md5 de su archivo y copias en backups */
	static function unknownInfo() : String {
		var out = [];
		var md5 = function(p : String) return haxe.crypto.Md5.make(sys.io.File.getBytes(p)).toHex();
		for( l in SaveData.list() ) {
			var i = SaveData.peek(l.id);
			if( i == null ) {
				out.push("'" + l.name + "' " + l.id + " ilegible: " + SaveData.lastError);
				continue;
			}
			var r = UnknownBlocks.count(i);
			var prices = i.market == null ? 0 : [for( it in i.market.items ) if( it.key.charAt(0) == "b" && SaveNames.isUnknown(Block.all[Std.parseInt(it.key.substr(1))]) ) it].length;
			out.push("'" + i.name + "' " + i.id + " desconocidos=" + UnknownBlocks.total(r) + " (" + UnknownBlocks.where(r) + ") nombres=" + r.names.join(",")
				+ " precios=" + prices + " md5=" + md5(l.legacy == true ? SaveData.jsonPath(i.id) : SaveData.archivePath(i.id)));
		}
		var dir = SaveData.dir() + "/" + UnknownBlocks.BACKUPS;
		var copies = sys.FileSystem.exists(dir) ? sys.FileSystem.readDirectory(dir) : [];
		copies.sort(Reflect.compare);
		return out.length + " partidas:\n  " + out.join("\n  ") + "\ncopias en " + UnknownBlocks.BACKUPS + ": "
			+ (copies.length == 0 ? "ninguna" : [for( c in copies ) c + (StringTools.endsWith(c, ".json") ? " md5=" + md5(dir + "/" + c) : "")].join(", "));
	}

	/**
	 * migrate ID upstream|fork: vuelve a migrar la partida .json de antes ID (desde saves/backups) con la tabla de esa linea
	 * (SaveNames.legacyTable), por si se migro con la que no era; sin linea, la otra que la de este juego
	 */
	static function remigrate( a : Array<String> ) {
		var id = a[1];
		if( id == null ) {
			Sys.println("migrate: falta el id de la partida");
			return;
		}
		var lineage = a.length > 2 ? a[2] : (SaveNames.lineage() == "fork" ? "upstream" : "fork");
		try {
			var info = SaveData.migrate(id, lineage);
			Sys.println("migrate: " + id + " con la tabla " + lineage + " | desconocidos " + UnknownBlocks.total(UnknownBlocks.count(info)));
		} catch( e : Dynamic ) {
			Sys.println("migrate: " + id + " no se puede migrar: " + e);
		}
	}

	/**
	 * invscreen ORDEN: pantalla de inventario del modo aventura (InvScreen) con eventos del raton de verdad, como la orden mouse.
	 * Las casillas son 0-9; "out" = un punto fuera del panel, "panel" = dentro del panel sin casilla. r = boton derecho.
	 *   open | close | move N | down N [r] | up N [r] | click N [r] | drag A B (apretar en A, pasar a B, soltar) | dbl N (doble clic)
	 *   rdrag A B... (clic derecho apretado en A y arrastrado por las demas) | nav left|right|a|x|y (flechas, A, X, Y del mando)
	 */
	function invScreen( app : GalaxyApp, a : Array<String> ) {
		if( a[1] == "open" ) {
			app.openInventory();
			if( app.invScreen == null ) Sys.println("invscreen: no se ha abierto");
			return;
		}
		var s = app.invScreen;
		if( s == null ) {
			Sys.println("invscreen: la pantalla de inventario no esta abierta");
			return;
		}
		inline function pt( n : String ) return s.devPoint(n == "out" ? -1 : n == "panel" ? -2 : Std.parseInt(n));
		var right = a[a.length - 1] == "r" ? 1 : 0;
		switch( a[1] ) {
		case "close": @:privateAccess app.closeInventory();
		case "move": mouseAt(pt(a[2]), EMove);
		case "down":
			mouseAt(pt(a[2]), EMove);
			mouseAt(pt(a[2]), EPush, right);
		case "up":
			mouseAt(pt(a[2]), EMove);
			mouseAt(pt(a[2]), ERelease, right);
		case "click", "dbl":
			for( i in 0...(a[1] == "dbl" ? 2 : 1) ) {
				mouseAt(pt(a[2]), EMove);
				mouseAt(pt(a[2]), EPush, right);
				mouseAt(pt(a[2]), ERelease, right);
			}
		case "drag":
			mouseAt(pt(a[2]), EMove);
			mouseAt(pt(a[2]), EPush);
			mouseAt(pt(a[3]), EMove);
			mouseAt(pt(a[3]), ERelease);
		case "rdrag":
			mouseAt(pt(a[2]), EMove);
			mouseAt(pt(a[2]), EPush, 1);
			for( n in a.slice(3) ) mouseAt(pt(n), EMove);
			mouseAt(pt(a[a.length - 1]), ERelease, 1);
		case "nav":
			var k = a[2];
			s.nav(k == "left" ? -1 : k == "right" ? 1 : 0, k == "a", k == "x", k == "y");
		default: Sys.println("invscreen: orden desconocida " + a[1]);
		}
	}

	/** casillas con arrastrar y soltar abiertas (SlotGrid): las del stockage de la nave o las de la cantina; null = ninguna */
	function openGrid( app : GalaxyApp ) : SlotGrid {
		var gift = Std.downcast(@:privateAccess app.current, GiftScreen);
		return app.storage != null ? app.storage.grid : app.chest != null ? app.chest.grid : gift != null ? gift.grid : null;
	}

	/** tipo de carga de un nombre: yellow|blue|pink|hexalite (CBonus) o el de ChargeKind (CYellow...); -1 = ninguno */
	static function chargeOf( n : String ) : Int {
		var i = ["yellow", "blue", "pink", "hexalite"].indexOf(n);
		return i >= 0 ? i : Type.getEnumConstructs(ChargeKind).indexOf(n);
	}

	/** deja n cargas de tipo k en la lista (0 = la quita) */
	static function setCharge( list : Protocol.UserCharges, k : Int, n : Int ) {
		for( c in list.copy() ) if( c.c == k ) list.remove(c);
		if( n > 0 ) list.push({ c : k, n : n });
	}

	/** upgrade ID N: la mejora en ese estado, sin pagar (por niveles o contador: el nivel; las demas, comprada si N > 0) */
	static function devUpgrade( info : SaveData.SaveInfo, id : String, n : Int ) {
		var u = EscorpUpgrades.get(id);
		if( u == null || info == null ) {
			Sys.println("upgrade: mejora desconocida " + id);
			return;
		}
		switch( u.kind ) {
		case KLevels, KCounter:
			if( info.upgradeLevels == null ) info.upgradeLevels = new haxe.DynamicAccess<Int>();
			info.upgradeLevels.set(id, n);
		case KOnce, KSwitch:
			if( info.upgrades == null ) info.upgrades = [];
			info.upgrades.remove(id);
			if( info.upgradesOff != null ) info.upgradesOff.remove(id);
			if( n > 0 ) info.upgrades.push(id);
			if( id == EscorpUpgrades.KEEP_MAIN ) info.keepMainPlanet = n > 0 && info.uni != null ? info.uni.main : null;
		}
	}

	/** storage ORDEN: stockage de la nave (ShipStorage), ver la cabecera */
	function storage( app : GalaxyApp, a : Array<String> ) {
		var info = app.curInfo();
		switch( a[1] ) {
		case "open":
			app.openStorage();
			if( app.storage == null ) Sys.println("storage: no se ha abierto");
		case "close": app.closeStorage();
		case "forget": if( info != null ) info.storage = null;
		case "claim":
			// storage claim: Recevoir le cadeau (el regalo que se ensena), como al pulsarlo
			if( app.storage == null || app.storage.gift == null ) Sys.println("storage claim: ningun regalo en el stockage");
			else app.storage.onClaim(app.storage.gift.id);
		case "put":
			var st = StorageData.ensure(info);
			var n = a.length > 3 ? Std.parseInt(a[3]) : 1;
			var got = new Inventory({ maxWeight : 64, t : st.t, charges : st.charges }).addBlocks(bk(a[2]), n);
			if( got < n ) Sys.println("storage put: solo caben " + got);
		case "charge", "invcharge":
			var k = chargeOf(a[2]);
			if( k < 0 ) {
				Sys.println("storage: carga desconocida " + a[2]);
				return;
			}
			var g = @:privateAccess app.game;
			if( a[1] == "charge" ) setCharge(StorageData.ensure(info).charges, k, Std.parseInt(a[3]));
			else if( g != null ) {
				setCharge(g.inv.inv.charges, k, Std.parseInt(a[3]));
				g.inv.display();
			}
		default: Sys.println("storage: orden desconocida " + a[1]);
		}
	}

	/**
	 * slots ORDEN: las casillas abiertas (SlotGrid) con eventos del raton de verdad, como invscreen. Una casilla es Z:N (zona Z,
	 * casilla N; en la cantina 0 = la cantina y 1 = el inventario); "out" = un punto fuera de todas. r = boton derecho.
	 *   move C | down C [r] | up C [r] | click C [r] | drag A B (apretar en A, pasar a B, soltar) | dbl C (doble clic)
	 *   rdrag A B... (clic derecho apretado en A y arrastrado por las demas) | nav left|right|up|down|a|x (flechas, A, X del mando)
	 */
	function slots( app : GalaxyApp, a : Array<String> ) {
		var g = openGrid(app);
		if( g == null ) {
			Sys.println("slots: no hay casillas abiertas");
			return;
		}
		function pt( n : String ) : h2d.col.Point {
			if( n == "out" ) return g.devPoint(-1, -1);
			var p = n.split(":");
			return g.devPoint(Std.parseInt(p[0]), Std.parseInt(p[1]));
		}
		var right = a[a.length - 1] == "r" ? 1 : 0;
		switch( a[1] ) {
		case "move": mouseAt(pt(a[2]), EMove);
		case "down":
			mouseAt(pt(a[2]), EMove);
			mouseAt(pt(a[2]), EPush, right);
		case "up":
			mouseAt(pt(a[2]), EMove);
			mouseAt(pt(a[2]), ERelease, right);
		case "click", "dbl":
			for( i in 0...(a[1] == "dbl" ? 2 : 1) ) {
				mouseAt(pt(a[2]), EMove);
				mouseAt(pt(a[2]), EPush, right);
				mouseAt(pt(a[2]), ERelease, right);
			}
		case "drag":
			mouseAt(pt(a[2]), EMove);
			mouseAt(pt(a[2]), EPush);
			mouseAt(pt(a[3]), EMove);
			mouseAt(pt(a[3]), ERelease);
		case "rdrag":
			mouseAt(pt(a[2]), EMove);
			mouseAt(pt(a[2]), EPush, 1);
			for( n in a.slice(3) ) mouseAt(pt(n), EMove);
			mouseAt(pt(a[a.length - 1]), ERelease, 1);
		case "nav":
			var k = a[2];
			g.nav(k == "left" ? -1 : k == "right" ? 1 : 0, k == "up" ? -1 : k == "down" ? 1 : 0, k == "a", k == "x");
		default: Sys.println("slots: orden desconocida " + a[1]);
		}
	}

	/** evento del raton de verdad en el punto p de la zona W x H (como la orden mouse) */
	function mouseAt( p : h2d.col.Point, kind : hxd.Event.EventKind, button = 0 ) {
		var area = Ui.Theme.visibleArea(), eng = h3d.Engine.getCurrent();
		var mx = (p.x - area.x) * eng.width / area.w, my = (p.y - area.y) * eng.height / area.h;
		var win = hxd.Window.getInstance();
		@:privateAccess { win.curMouseX = Std.int(mx); win.curMouseY = Std.int(my); }
		mousePos = [mx, my];
		var e = new hxd.Event(kind, mx, my);
		e.button = button;
		win.event(e);
	}

	/** codigo de una tecla de press, release y tap: un nombre o una letra */
	static function keyCode( n : String ) : Int {
		var K = hxd.Key;
		return switch( n ) {
			case "shift": K.SHIFT;
			case "ctrl": K.CTRL;
			case "backspace": K.BACKSPACE;
			case "delete": K.DELETE;
			case "alt": K.ALT;
			case "f2": K.F2;
			case "f11": K.F11;
			case "f5": K.F5;
			case "up": K.UP;
			case "down": K.DOWN;
			case "left": K.LEFT;
			case "right": K.RIGHT;
			case "enter": K.ENTER;
			case "esc": K.ESCAPE;
			case "tab": K.TAB;
			case "space": K.SPACE;
			case "pgup": K.PGUP;
			case "pgdown": K.PGDOWN;
			case "mouseright": K.MOUSE_RIGHT; // boton derecho del raton
			case "mousemiddle": K.MOUSE_MIDDLE; // boton del medio (copiar el bloque apuntado): llega como el raton de verdad (keyEvent)
			case "numpad+": K.NUMPAD_ADD;
			case "numpad-": K.NUMPAD_SUB;
			default: n.toUpperCase().charCodeAt(0);
		}
	}

	static function keyEvent( down : Bool, code : Int ) {
		// el boton del medio, como lo manda la ventana (SDL o el navegador): EPush / ERelease del boton 2 donde esta el puntero
		if( code == hxd.Key.MOUSE_MIDDLE ) {
			var win = hxd.Window.getInstance();
			var e = new hxd.Event(down ? EPush : ERelease, win.mouseX, win.mouseY);
			e.button = code;
			win.event(e);
			return;
		}
		var e = new hxd.Event(down ? EKeyDown : EKeyUp);
		e.keyCode = code;
		hxd.Window.getInstance().event(e);
	}

	/** condiciones de waitfor: los tiempos de carga y de viaje cambian mucho de un PC a otro */
	static function reached( app : GalaxyApp, g : GameView, what : String ) : Bool {
		var playing = Type.enumConstructor(@:privateAccess app.state) == "Playing";
		return switch( what ) {
			case "map": g == null && app.explorer != null;
			// el mapa ya hecho y conectado con la partida (al rehacerse, p. ej. tras SForeign, "map" ya se cumple mientras carga)
			case "mapready": g == null && app.explorer != null && app.explorer.ready && @:privateAccess app.space != null;
			// en el sector y con la animacion de salida del sistema ya terminada (mientras dura, el mapa no hace caso)
			case "sector": app.explorer != null && !app.explorer.inSystem() && !@:privateAccess app.explorer.locked && !@:privateAccess app.explorer.serverLock;
			case "window": app.explorer != null && app.explorer.devWindowOpen();
			// la nave saltando: del destello de salida (entrada o salida de un sistema) a su llegada
			case "jump": app.explorer != null && !@:privateAccess app.explorer.shipVisible;
			// dentro de un sistema solar, con la animacion de entrada ya terminada
			case "system": app.explorer != null && app.explorer.inSystem() && !@:privateAccess app.explorer.locked && !@:privateAccess app.explorer.serverLock;
			case "planet": playing && g != null && g.info.mothership != true && g.hangar == null;
			case "mother": playing && g != null && g.info.mothership == true;
			case "ready": playing || (g == null && app.explorer != null);
			case "ground": g != null && g.onGround();
			case "menu": Type.enumConstructor(@:privateAccess app.state) == "Menu" && @:privateAccess app.bgWorlds.length > 0;
			// wheelsN: la ventana ha recibido N ruedas desde el ultimo print wheels
			case w if( StringTools.startsWith(w, "wheels") ): @:privateAccess app.dev.wheelLog.length >= Std.parseInt(w.substr(6));
			// multijugador (anadido del port): dentro de la partida, el fin de la conexion, y N jugadores conectados (mpplayers3)
			case "mp": app.mp != null && app.mp.isPlaying();
			case "mpend": app.mp == null || app.mp.ended != null; // al acabar, GalaxyApp.endMulti la quita enseguida
			case "mpforeign": app.mp != null && app.mp.foreign.length > 0;
			case w if( StringTools.startsWith(w, "mpremotes") ): g != null && g.net != null && g.net.remotes.count() >= Std.parseInt(w.substr(9));
			// mplaser: se ve el laser de otro jugador del planeta (RemotePlayers)
			case "mplaser": g != null && g.net != null && g.net.remotes.laserShown();
			// partsN: hay N trozos de bloque o mas en el aire (Parts)
			case w if( StringTools.startsWith(w, "parts") ): g != null && @:privateAccess g.parts.list.length >= Std.parseInt(w.substr(5));
			case w if( StringTools.startsWith(w, "mpplayers") ): app.mp != null && Lambda.count(app.mp.players) >= Std.parseInt(w.substr(9));
			case w if( StringTools.startsWith(w, "mpchat") ): app.mp != null && app.mp.chat.length >= Std.parseInt(w.substr(6));
			// mpsaidTEXTO: ha llegado un mensaje del chat con TEXTO (sin espacios); para que dos guiones vayan a la par
			case w if( StringTools.startsWith(w, "mpsaid") ): app.mp != null && Lambda.exists(app.mp.chat, c -> c.msg.indexOf(w.substr(6)) >= 0);
			// toasttextTEXTO: el aviso de abajo se ve con TEXTO (sin espacios), p. ej. el de la inactividad (toasttextToujours)
			case w if( StringTools.startsWith(w, "toasttext") ): @:privateAccess app.toast.visible && @:privateAccess app.toast.text.indexOf(w.substr(9)) >= 0;
			// mphiddenN: soy invisible para los demas (1) o no (0), segun el servidor (SHidden)
			case w if( StringTools.startsWith(w, "mphidden") ): app.mp != null && (app.mp.hidden ? 1 : 0) == Std.parseInt(w.substr(8));
			// mproleN: mi papel en el servidor es N (Msg.Role: 0 jugador, 1 moderador, 2 administrador)
			case w if( StringTools.startsWith(w, "mprole") ): app.mp != null && (app.mp.role : Int) == Std.parseInt(w.substr(6));
			// mpgrantN: tengo los derechos N del servidor (Msg.Grant: 1 creativo, 2 licencias sin limite, 3 los dos; 0 ninguno)
			case w if( StringTools.startsWith(w, "mpgrant") ): app.mp != null && app.mp.grants == Std.parseInt(w.substr(7));
			// mponN: otro jugador esta en tu planeta N (lo que ve Liberar una licencia)
			case w if( StringTools.startsWith(w, "mpon") ): @:privateAccess app.playersOn(Std.parseInt(w.substr(4))).length > 0;
			// mpadminrowsN: Gestion de derechos tiene la respuesta del servidor con N jugadores o mas (SAdminPlayers)
			case w if( StringTools.startsWith(w, "mpadminrows") ): app.mp != null && app.mp.adminPlayers != null && app.mp.adminPlayers.list.length >= Std.parseInt(w.substr(11));
			// mpgiftsN: me esperan N regalos (SGifts)
			case w if( StringTools.startsWith(w, "mpgifts") ): app.mp != null && app.mp.gifts.length == Std.parseInt(w.substr(7));
			// mpatX: otro jugador esta en X en la lista de jugadores (NetPlayer.place sin "|planeta"): S espacio, H hangar, M nave
			// nodriza, P un planeta o una cometa (su bioma)
			case w if( StringTools.startsWith(w, "mpat") ): app.mp != null && Lambda.exists(app.mp.players, function( p ) {
				var at = p.place.split("|")[0], want = w.substr(4);
				return p.id != app.mp.myId && (want == "S" ? at == "" : want == "P" ? at.length > 1 : at == want);
			});
			default: true;
		}
	}
	/** en cada imagen de la carga de un planeta (orden loadshot) */
	public function loadingFrame( app : GalaxyApp ) {
		if( loadShot == null || --loadShotWait > 0 ) return;
		app.capture(shotPath(loadShot), false);
		loadShot = null;
	}

	/**
	 * pantalla de arranque (Generando el planeta..., hasta que esta el planeta del fondo del menu): las primeras lineas del guion
	 * que empiezan por "boot" se hacen aqui, una por imagen. boot print: su texto, el idioma y si es la primera vez (sin
	 * settings.json); boot shot NOMBRE: captura. Con -Data en una carpeta vacia es el primer arranque (port/dev/arranque_idioma.txt)
	 */
	public function bootFrame( app : GalaxyApp ) @:privateAccess {
		if( pc >= lines.length || !StringTools.startsWith(lines[pc], "boot ") ) return;
		var a = lines[pc++].split(" ").filter(function(s) return s != "");
		switch( a[1] ) {
		case "print":
			Sys.println("arranque: '" + (app.barText != null ? app.barText.text : "") + "' idioma " + Lang.code() + " ajustes " + Settings.lang + (Settings.firstRun ? " (primera vez)" : ""));
		case "shot":
			app.capture(shotPath(a[2]), false);
		default:
			Sys.println("orden desconocida: " + a.join(" "));
		}
	}

	/** una orden por actualizacion; devuelve true al terminar */
	public function tick( app : GalaxyApp, g : GameView ) : Bool {
		if( fadeLog != null && g != null ) logFade(app, g);
		if( tapKey >= 0 ) {
			keyEvent(false, tapKey);
			tapKey = -1;
		}
		if( waiting > 0 ) {
			waiting--;
			return false;
		}
		if( waitCond != null ) {
			if( reached(app, g, waitCond) ) waitCond = null;
			else if( --waitMax <= 0 ) {
				Sys.println("waitfor " + waitCond + ": no llego");
				waitCond = null;
			} else return false;
		}
		if( mining != null && g != null ) {
			// mine: se espera a que el bloque se rompa (20 s como mucho)
			var m = mining;
			var broken = g.world.block(m.x, m.y, m.z) != m.b;
			if( !broken && g.playSeconds - m.t0 < 20 ) {
				m.power = g.miningPower;
				return false;
			}
			g.debugKey = null;
			mining = null;
			Sys.println("excavar " + m.b.k + ": " + (broken ? Math.round((g.playSeconds - m.t0) * 100) / 100 + " s" : "no se rompe") + " con potencia " + m.power);
		}
		if( untilWhat != null && g != null && --untilLeft > 0 && (untilWhat == "tele" ? g.enteringShip : g.fadeAlpha()) < untilValue )
			return false;
		untilWhat = null;
		while( pc < lines.length ) {
			var l = lines[pc++];
			var a = l.split(" ").filter(function(s) return s != "");
			// en el mapa de estrellas no hay planeta cargado (g = null): solo valen las ordenes del mapa y las generales
			var w = g != null ? g.world : null;
			var sdx = w != null ? w.shipDX : 0, sdy = w != null ? w.shipDY : 0, sz = World.SHIP_Z;
			try {
				if( a[0] != "type" ) a = a.map(foundCoord);
				switch( a[0] ) {
				case "wait":
					waiting = Std.parseInt(a[1]);
					return false;
				case "waitfor":
					waitCond = a[1];
					waitMax = a.length > 2 ? Std.parseInt(a[2]) : 2000;
				case "mp":
					mpCommand(a, app);
				case "until":
					untilWhat = a[1];
					untilValue = f(a[2]);
					untilLeft = 600;
					return false;
				case "tp", "tpl":
					var l = a[0] == "tpl";
					g.px = f(a[1]) + (l ? sdx : 0);
					g.py = f(a[2]) + (l ? sdy : 0);
					g.pz = StringTools.startsWith(a[3], "top") ? w.topCollide(Std.int(g.px), Std.int(g.py)) + 0.01 + (a[3].length > 3 ? Std.parseInt(a[3].substr(3)) : 0) : f(a[3]) + (l ? sz : 0);
					if( a.length > 5 ) {
						g.yaw = f(a[4]);
						g.pitch = f(a[5]);
					}
				case "look":
					g.yaw = f(a[1]);
					g.pitch = f(a[2]);
				case "nudge":
					// nudge dx dy [dz]: mover al jugador desde donde esta (alejarse un poco de la cantina abierta)
					g.px += f(a[1]);
					g.py += f(a[2]);
					if( a.length > 3 ) g.pz += f(a[3]);
				case "tpremote":
					// tpremote [DIST]: a DIST bloques (4) de otro jugador del planeta, un poco mas alto, mirandole: su nombre y su
					// bocadillo salen en la captura sea cual sea el terreno (port/dev/mp_seguridad_host.txt)
					var d = a.length > 1 ? f(a[1]) : 4.;
					if( g.net != null ) for( r in @:privateAccess g.net.remotes.remotes ) {
						g.px = r.x - d;
						g.py = r.y;
						g.pz = r.z + 2.5;
						g.yaw = 0;
						g.pitch = Math.atan2(r.z + 2.2 - (g.pz + g.viewZ), d);
						break;
					}
				case "lookat", "lookl":
					var l = a[0] == "lookl";
					var dx = f(a[1]) + (l ? sdx : 0) - g.px, dy = f(a[2]) + (l ? sdy : 0) - g.py, dz = f(a[3]) + (l ? sz : 0) - (g.pz + g.viewZ);
					g.yaw = Math.atan2(dy, dx);
					g.pitch = Math.atan2(dz, Math.sqrt(dx * dx + dy * dy));
				case "lookremote":
					var r = null;
					if( g.net != null ) for( x in @:privateAccess g.net.remotes.remotes ) if( r == null ) r = x;
					if( r == null ) Sys.println("lookremote: nadie en el planeta");
					else {
						var dx = r.x - g.px, dy = r.y - g.py, dz = r.z + 1.6 - (g.pz + g.viewZ);
						g.yaw = Math.atan2(dy, dx);
						g.pitch = Math.atan2(dz, Math.sqrt(dx * dx + dy * dy));
					}
				case "ship": g.gotoShip(true);
				// pilotar la nave (anadido del port): pilot empieza (como el boton del ordenador), pilotgo DX DY la mueve de golpe,
				// pilotkeys AVANCE LADO mantiene las teclas (-1..1; "pilotkeys 0 0" las suelta), pilotland la deja como E (frena y
				// aterriza sola), pilotstop la deja ya mismo
				case "pilot":
					g.startPiloting();
					Sys.println("pilotar: " + (g.piloting ? "si" : "no (canPilot=" + g.canPilot() + " licencia=" + g.pilotLicensed() + ")"));
				case "pilotgo": g.pilotSlide(f(a[1]), f(a[2]));
				case "pilotkeys": g.debugPilot = f(a[1]) == 0 && f(a[2]) == 0 ? null : { speed : f(a[1]), strafe : f(a[2]) };
				case "pilotland": g.stopPiloting();
				case "pilotstop":
					g.finishPiloting();
					Sys.println("nave dejada en " + g.ship.x + "," + g.ship.y + " suelo z=" + g.ship.z + " desplazamiento=" + w.shipDX + "," + w.shipDY + " jugador=" + Std.int(g.px * 100) / 100 + "," + Std.int(g.py * 100) / 100 + "," + Std.int(g.pz * 100) / 100);
				case "planet": g.gotoShip(false);
				case "tele": g.enteringShip = 0; // como si se hubiera apartado y vuelto a pisar
				case "tpdock":
					g.px = g.ship.x + 0.5 + f(a[1]);
					g.py = g.ship.y + 0.5 + f(a[2]);
					g.pz = g.ship.z + (a.length > 3 ? f(a[3]) : 0);
				case "dockp":
					// dockp DZ BLOQUE|none: setp / breakp en la columna del rayo, DZ sobre su bloque de arriba
					var x = g.ship.x, y = g.ship.y, z = Math.ceil(g.ship.z) - 1 + Std.parseInt(a[1]);
					var old = w.block(x, y, z);
					var nb = a[2] == "none" ? null : bk(a[2]);
					if( nb == null ) {
						if( old != null ) g.breakBlock(x, y, z, old);
					} else {
						if( nb.type == BTWater ) w.setWater(x, y, z, nb, WorldProcess.PLACED) else w.setBlock(x, y, z, nb);
						g.process.onSet(x, y, z, old, nb);
					}
					Sys.println("dockp " + x + "," + y + "," + z + " antes=" + (old == null ? "aire" : "" + old.k) + " ahora=" + (nb == null ? "aire" : "" + nb.k));
				case "slot": g.inv.select(Std.parseInt(a[1]));
				case "life":
					// life N [OXIGENO]: pone la vida (y el oxigeno)
					g.life = f(a[1]);
					if( a.length > 2 ) g.oxygen = f(a[2]);
				case "hurt": g.hit(f(a[1]));
				case "die":
					var c = a.length > 1 ? DeathCause.byName(a[1]) : DeathCause.DOther;
					if( c == null ) Sys.println("die: causa desconocida " + a[1]);
					else if( g.creative ) Sys.println("die: en creativo no se muere");
					else g.hit(g.life + 1, c);
				case "shake": g.shake = f(a[1]); // shake V: pone el temblor (la bomba antigua lo pone a 1)
				case "waves": Settings.waterWaves = a[1] == "1"; // waves 0|1: opcion de olas del agua
				case "fov": Settings.fov = Std.parseInt(a[1]); // fov N: opcion de campo de vision
				case "seaflood": w.waterFlood = w.floodThreshold() - (a.length > 1 ? Std.parseInt(a[1]) : 1);
				case "seadrop": w.reduceWater();
				case "vitals":
					Sys.println("vida " + Math.round(g.life * 10) / 10 + " oxigeno " + Math.round(g.oxygen * 10) / 10 + " fundido " + Math.round(g.fadeAlpha() * 100) / 100 + " pos " + Math.round(g.px * 10) / 10 + "," + Math.round(g.py * 10) / 10 + "," + Math.round(g.pz * 10) / 10 + " nadando " + g.swimming + " ojos " + Math.round(g.viewZ * 100) / 100 + " tele " + Math.round(g.enteringShip * 100) / 100);
				case "drop":
					// drop x y z Bloque [vida]: un bloque suelto quieto (sin velocidad) con esa vida en segundos (180)
					var d = g.drops.add(f(a[1]), f(a[2]), f(a[3]), bk(a[4]));
					d.vx = d.vy = 0;
					if( a.length > 5 ) d.time = f(a[5]);
				case "give":
					var b = bk(a[1]);
					g.inv.addBlocks(b, a.length > 2 ? Std.parseInt(a[2]) : 50);
				case "deathdrop":
					// deathdrop on|off: la opcion de la partida en curso. deathdrop oldship dx dy Bloque n: un contenedor de a bordo
					// ("s") a dx, dy del jugador, como los de las partidas de antes (morir a bordo ya no los crea)
					if( a[1] == "oldship" ) {
						var l = DeathDrops.list(g.info), id = 1;
						for( d in l ) if( d.id >= id ) id = d.id + 1;
						var t : Protocol.BlockInventory = [for( i in 0...g.inv.inv.t.length ) null];
						t[0] = { k : bk(a[4]).index, n : Std.parseInt(a[5]) };
						var d : DeathDrops.DeathDropInfo = { id : id, key : "s", x : DeathDrops.wrap(g.px + f(a[2]) - w.shipDX, w.size),
							y : DeathDrops.wrap(g.py + f(a[3]) - w.shipDY, w.size), z : g.pz + 0.5, t : t, charges : [] };
						l.push(d);
						DeathDropsPlay.spawn(g, d);
					} else {
						g.info.dropOnDeath = a[1] == "on";
						// la barra ensena las bouees solo con la opcion
						if( @:privateAccess app.invBar != null ) @:privateAccess app.invBar.refresh();
					}
				case "charge":
					// charge CPink N: deja N cargas de ese tipo (0 = ninguna)
					var ck = Type.enumIndex(Type.createEnum(ChargeKind, a[1])), n = Std.parseInt(a[2]);
					var cs = g.inv.inv.charges;
					for( c in cs.copy() ) if( c.c == ck ) cs.remove(c);
					if( n > 0 ) cs.push({ c : ck, n : n });
					g.inv.display();
				case "hand": g.setSlot(bk(a[1])); // hand Bloque: lo pone en la casilla elegida, como la paleta creativa
				case "signtext":
					// signtext X Y Z linea1|linea2|linea3: el texto del panneau de esa celda, como al cerrar su ventana (GameView.setSignText)
					var rest = unescape(l.split(" ").slice(4).join(" "));
					g.setSignText(Std.parseInt(a[1]), Std.parseInt(a[2]), Std.parseInt(a[3]), rest.split("|"));
				case "signall":
					// signall R linea1|linea2|linea3: ese texto en todos los panneaux a menos de R bloques del jugador (pruebas de rendimiento:
					// %i% es el numero de cada uno, para que no compartan textura)
					var r = Std.parseInt(a[1]), rest = unescape(l.split(" ").slice(2).join(" ")), n = 0;
					var cx = Std.int(g.px), cy = Std.int(g.py), cz = Std.int(g.pz);
					for( dx in -r...r + 1 ) for( dy in -r...r + 1 ) for( dz in -r...r + 1 ) {
						var x = cx + dx, y = cy + dy, z = cz + dz;
						if( z < 1 || z >= World.SHIP_Z ) continue;
						if( !Sign.isSign(w.block(x, y, z)) ) continue;
						g.setSignText(x, y, z, rest.split("%i%").join("" + (++n)).split("|"));
					}
					Sys.println("signall: " + n + " panneaux");
				case "signlost":
					// signlost: las texturas de los panneaux, perdidas como con el contexto del navegador (se repintan: print signs)
					g.signs.devLose();
				case "find":
					if( !findPlace(w, g, a) ) findBlock(w, g, a[1], a.length > 2 ? Std.parseInt(a[2]) : 64);
				case "bench":
					bench(w, Std.parseInt(a[1]), Std.parseInt(a[2]), Std.parseInt(a[3]), Std.parseInt(a[4]), a.length < 6 ? Block.get(BRock) : a[5] == "none" ? null : bk(a[5]));
				case "tploose":
					// tploose Bloque: pone al jugador a un bloque (x - 1) del primer suelto de ese bloque, como si llegara andando (justo
					// encima, la atraccion 0.2 / d^2 lo lanzaria lejos)
					var b = bk(a[1]);
					for( d in @:privateAccess g.drops.list )
						if( d.block == b ) {
							g.px = d.x - 1;
							g.py = d.y;
							g.pz = d.z + 0.01;
							break;
						}
				case "set", "setl":
					var l = a[0] == "setl";
					var x = Std.parseInt(a[1]) + (l ? sdx : 0), y = Std.parseInt(a[2]) + (l ? sdy : 0), z = Std.parseInt(a[3]) + (l ? sz : 0);
					var b = a[4] == "none" ? null : bk(a[4]);
					w.setBlock(x, y, z, b);
					if( z >= sz ) g.ship.craft(x, y, z, b, g);
				case "setp", "breakp", "breakl":
					// setp X Y Z BLOQUE / breakp X Y Z: como al jugar (avisa a Process: agua, lava, hierba, anclas); breakl = locales de la nave
					var l = a[0] == "breakl";
					var x = Std.parseInt(a[1]) + (l ? sdx : 0), y = Std.parseInt(a[2]) + (l ? sdy : 0);
					var z = StringTools.startsWith(a[3], "top") ? w.topCollide(x, y) + (a[3].length > 3 ? Std.parseInt(a[3].substr(3)) : 0) : Std.parseInt(a[3]) + (l ? sz : 0);
					var old = w.block(x, y, z);
					if( a[0] != "setp" ) {
						if( old != null ) g.breakBlock(x, y, z, old);
					} else {
						var nb = a[4] == "none" ? null : bk(a[4]);
						if( nb != null && nb.type == BTWater ) w.setWater(x, y, z, nb, WorldProcess.PLACED) else w.setBlock(x, y, z, nb);
						// multijugador: como al poner jugando, lo pone el servidor (casilla 1 si no es creativo) y aqui solo cuentan los
						// turbos mineros (GameView.place)
						if( g.net != null ) {
							if( nb != null ) g.net.sentPlace(x, y, z, nb, 0, 1);
							g.process.trackSet(x, y, z, old, nb);
						} else g.process.onSet(x, y, z, old, nb);
					}
					Sys.println(a[0] + " " + x + "," + y + "," + z + " antes=" + (old == null ? "aire" : "" + old.k));
				case "shore":
					// shore: busca una orilla (agua al nivel del mar con roca o tierra al lado) y pone ahi al jugador mirando al agua
					var wl = w.waterLevel(), found = false;
					for( y in 0...w.size ) {
						for( x in 0...w.size ) {
							var b = w.block(x, y, wl - 1);
							if( b == null || b.type != BTWater ) continue;
							var s = w.block(x + 1, y, wl - 1);
							if( s == null || !s.collide || w.block(x + 1, y, wl + 1) != null ) continue;
							g.px = x + 1.5; g.py = y + 0.5; g.pz = w.topCollide(x + 1, y) + 0.01;
							g.yaw = Math.PI; g.pitch = -0.6;
							shoreX = x; shoreY = y;
							this.found = { x : x, y : y, z : wl - 1 };
							Sys.println("shore agua=" + x + "," + y + "," + (wl - 1) + " suelo=" + (x + 1) + " top=" + Std.int(g.pz) + " mar=" + wl);
							found = true;
							break;
						}
						if( found ) break;
					}
					if( !found ) {
						var hist = new Map<Int, Int>();
						for( y in 0...w.size ) for( x in 0...w.size ) for( z in 1...World.HEIGHT ) {
							var b = w.block(x, y, z);
							if( b != null && b.type == BTWater ) { var c = hist.get(z); hist.set(z, c == null ? 1 : c + 1); }
						}
						Sys.println("shore: no hay orilla; mar=" + wl + " bioma=" + w.biomeName + " agua por altura=" + [for( k in hist.keys() ) k + ":" + hist.get(k)].join(" "));
					}
				case "shoredig":
					// shoredig N: zanja de N bloques tierra adentro desde la orilla, de la superficie hasta 2 bajo el mar
					var wl = w.waterLevel();
					for( i in 1...Std.parseInt(a[1]) + 1 ) {
						var x = shoreX + i, y = shoreY;
						var z = w.topCollide(x, y);
						while( z >= wl - 2 ) {
							var old = w.block(x, y, z);
							if( old != null ) g.breakBlock(x, y, z, old);
							z--;
						}
					}
				case "shorelvl":
					// shorelvl N: nivel del agua en la zanja, columna a columna (m = mar, p = puesta, 1..4 = pasos)
					var out = [];
					for( i in 1...Std.parseInt(a[1]) + 1 ) {
						var col = [];
						for( z in w.waterLevel() - 4...w.waterLevel() + 1 ) {
							var b = w.block(shoreX + i, shoreY, z);
							if( b == null || b.type != BTWater ) { col.push("."); continue; }
							var l = w.waterLevelAt(shoreX + i, shoreY, z);
							col.push(l == 0 ? "m" : (l == WorldProcess.PLACED ? "p" : "" + l));
						}
						out.push(col.join(""));
					}
					Sys.println("zanja (de abajo arriba): " + out.join(" | "));
				case "shorecount":
					var n = 0;
					for( i in 1...Std.parseInt(a[1]) + 1 )
						for( z in 1...World.HEIGHT ) {
							var b = w.block(shoreX + i, shoreY, z);
							if( b != null && b.type == BTWater ) n++;
						}
					Sys.println("agua en la zanja: " + n);
				case "wlvl":
					// wlvl X1 Y1 X2 Y2: agua por altura y nivel (0 = fuente, 8 = cae)
					var h = new Map<String, Int>();
					for( x in Std.parseInt(a[1])...Std.parseInt(a[3]) + 1 )
						for( y in Std.parseInt(a[2])...Std.parseInt(a[4]) + 1 )
							for( z in 1...World.HEIGHT ) {
								var b = w.block(x, y, z);
								if( b == null || b.type != BTWater ) continue;
								var k = "z" + z + "/n" + w.waterLevelAt(x, y, z);
								var c = h.get(k);
								h.set(k, c == null ? 1 : c + 1);
							}
					var ks = [for( k in h.keys() ) k];
					ks.sort(Reflect.compare);
					Sys.println("wlvl " + [for( k in ks ) k + "=" + h.get(k)].join(" "));
				case "palette":
					@:privateAccess app.openPalette();
					if( a.length > 1 && app.palette != null ) for( i in 0...Std.parseInt(a[1]) ) app.palette.scroll(1);
				case "palnav":
					// palnav left|right|up|down|lb|rb|a: como la cruceta, LB/RB o A del mando con la paleta abierta
					var k = a[1];
					if( app.palette != null ) app.palette.nav(k == "left" ? -1 : k == "right" ? 1 : 0, k == "up" ? -1 : k == "down" ? 1 : 0, k == "lb" ? -1 : k == "rb" ? 1 : 0, k == "a");
				case "palhover":
					// palhover N [out]: el raton entra en la casilla N de la pagina de la paleta (out: sale de ella)
					if( app.palette != null ) app.palette.devHover(Std.parseInt(a[1]), a[2] != "out");
				case "invscreen":
					invScreen(app, a);
				case "slots":
					slots(app, a);
				case "storage":
					storage(app, a);
				case "row":
					// row X1 X2 Y Z: nivel del agua en una fila (m = mar, p = puesta, 1..4 = pasos, . = sin agua)
					var y = Std.parseInt(a[3]), z = Std.parseInt(a[4]), out = [];
					for( x in Std.parseInt(a[1])...Std.parseInt(a[2]) + 1 ) {
						var b = w.block(x, y, z);
						if( b == null || b.type != BTWater ) { out.push("."); continue; }
						var l = w.waterLevelAt(x, y, z);
						out.push(l == 0 ? "m" : (l == WorldProcess.PLACED ? "p" : "" + l));
					}
					Sys.println("fila z=" + z + ": " + out.join(""));
				case "filla":
					// filla x1 y1 x2 y2 z1 z2 BLOQUE: rellena un prisma con alturas absolutas
					var bb = a[7] == "none" ? null : bk(a[7]);
					for( x in Std.parseInt(a[1])...Std.parseInt(a[3]) + 1 )
						for( y in Std.parseInt(a[2])...Std.parseInt(a[4]) + 1 )
							for( z in Std.parseInt(a[5])...Std.parseInt(a[6]) + 1 )
								w.setBlock(x, y, z, bb);
				case "top":
					Sys.println("top " + a[1] + "," + a[2] + " = " + w.topCollide(Std.parseInt(a[1]), Std.parseInt(a[2])));
				case "count":
					// count BLOQUE X1 Y1 X2 Y2: cuantos hay en esa zona (todas las alturas)
					var kb = bk(a[1]), n = 0;
					for( x in Std.parseInt(a[2])...Std.parseInt(a[4]) + 1 )
						for( y in Std.parseInt(a[3])...Std.parseInt(a[5]) + 1 )
							for( z in 1...World.HEIGHT )
								if( w.block(x, y, z) == kb ) n++;
					Sys.println("count " + a[1] + " = " + n);
				case "fillt":
					// fillt x1 y1 x2 y2 dz1 dz2 BLOQUE: rellena un prisma; dz es la altura sobre el punto mas alto de la zona
					var base = 0;
					for( x in Std.parseInt(a[1])...Std.parseInt(a[3]) + 1 )
						for( y in Std.parseInt(a[2])...Std.parseInt(a[4]) + 1 ) {
							var t = w.topCollide(x, y);
							if( t > base ) base = t;
						}
					var bb = a[7] == "none" ? null : bk(a[7]);
					for( x in Std.parseInt(a[1])...Std.parseInt(a[3]) + 1 )
						for( y in Std.parseInt(a[2])...Std.parseInt(a[4]) + 1 )
							for( z in base + Std.parseInt(a[5])...base + Std.parseInt(a[6]) + 1 )
								w.setBlock(x, y, z, bb);
				case "activate", "activatel":
					var l = a[0] == "activatel";
					var x = Std.parseInt(a[1]) + (l ? sdx : 0), y = Std.parseInt(a[2]) + (l ? sdy : 0), z = Std.parseInt(a[3]) + (l ? sz : 0);
					var b = w.block(x, y, z);
					Sys.println("activar " + x + "," + y + "," + z + ": " + (b == null ? "nada" : "" + b.k));
					if( b != null ) g.activateBlock(x, y, z, b);
					if( @:privateAccess app.current != null ) inPause = true; // el ordenador de a bordo abre un menu: el guion sigue en el (close lo cierra)
				case "synth":
					var c = g.ship.crafts[Std.parseInt(a[1])];
					g.ship.activateCraft(c.out.x + sdx, c.out.y + sdy, c.out.z + sz, g);
				case "explore": app.startExplorer();
				case "expsys": app.explorer.devClickSystem(Std.parseInt(a[1]));
				case "expplanet": app.explorer.devClickPlanet(Std.parseInt(a[1]));
				case "expbutton": app.explorer.devPressButton(a.length > 1 ? Std.parseInt(a[1]) : 0);
				case "toast":
					// toast CLAVE [SEGUNDOS]: el aviso de abajo con Lang.t(CLAVE) (0,7 s, los scripts ui_fit); toast TEXTO: con el texto tal
					// cual (6 s, toast_boutons.txt). Donde lo pone el juego (placeToast)
					var key = a.length <= 3 && Lang.t(a[1]) != a[1] && (a.length < 3 || !Math.isNaN(f(a[2])));
					@:privateAccess app.showToast(key ? Lang.t(a[1]) : a.slice(1).join(" "), key ? (a.length > 2 ? f(a[2]) : 0.7) : 6);
				case "rowact":
					// rowact N ACCION: la accion ACCION de la fila N de la pantalla abierta (ServerListScreen), como al pulsarla
					var l = Std.downcast(@:privateAccess app.current, MultiServers.ServerListScreen), i = Std.parseInt(a[1]);
					var row = l == null || i == null || i < 0 || i >= l.rows.length ? null : l.rows[i];
					if( row == null || row.actions.indexOf(a[2]) < 0 ) Sys.println("rowact: no hay fila " + a[1] + " con " + a[2]);
					else {
						row.action = row.actions.indexOf(a[2]);
						row.activate();
					}
				case "rowfocus":
					// rowfocus N [ACCION]: la fila N con el foco y ACCION marcada, sin pulsarla
					var l = Std.downcast(@:privateAccess app.current, MultiServers.ServerListScreen), i = Std.parseInt(a[1]);
					var row = l == null || i == null || i < 0 || i >= l.rows.length ? null : l.rows[i];
					if( row == null ) Sys.println("rowfocus: no hay fila " + a[1]);
					else {
						l.setFocus(l.widgets.indexOf(row));
						if( a.length > 2 && row.actions.indexOf(a[2]) >= 0 ) row.action = row.actions.indexOf(a[2]);
					}
				case "button":
					// button N: activa el control N de la ventana de confirmacion o del menu abierto (print menu los lista)
					var s = @:privateAccess (app.modal != null && app.modal.parent != null ? app.modal : app.current);
					if( s != null && s.widgets.length > Std.parseInt(a[1]) ) s.widgets[Std.parseInt(a[1])].activate();
					else Sys.println("button: no hay control " + a[1]);
				case "licenses":
					// licenses clock H: adelanta H horas la hora de las licencias; licenses open: la pantalla del ordenador de a bordo;
					// licenses credits N: deja N creditos; licenses forget: la partida como antes de las licencias (para probar migrate)
					var info = app.curInfo();
					switch( a[1] ) {
					case "clock": Licenses.devShift += f(a[2]) * 3600;
					case "open": @:privateAccess app.openLicenses();
					case "release": @:privateAccess app.openRelease();
					case "credits": info.credits = Std.parseInt(a[2]);
					case "forget":
						var u = info.uni;
						u.licenses = u.abandoned = u.gone = null;
						u.main = u.mainChanges = null;
						u.mainTime = null;
					default: Sys.println("licenses: orden desconocida " + a[1]);
					}
				case "comet":
					// cometas (Comets, aÃ±adido del port): comet force N = el sistema N tiene cometa en cualquier franja (y se ve ya si
					// estas en el); comet time S = quedan S segundos en la cometa; comet speed = velocidad de la nave y tiempo de amarre;
					// comet stats = cometas de cada sistema ahora y proporcion en 6000 franjas
					var info = app.curInfo();
					switch( a[1] ) {
					case "force":
						Comets.devForce = Std.parseInt(a[2]);
						if( app.explorer != null ) app.explorer.addComet();
					case "time": if( info.comet != null ) info.comet.left = f(a[2]);
					case "speed":
						var s = Hangar.speedOf(Hangar.currentShip(info));
						Sys.println("cometa: nave a " + s + " PC/s, amarre " + Comets.clock(Comets.dockTime(s)) + " | " + [for( v in [0.1, 0.2, 0.25, 0.3, 0.4, 0.5, 0.6, 1.0, 2.75, 3.0] ) v + "->" + Comets.clock(Comets.dockTime(v))].join(" "));
					case "stats":
						var u = info.uni, n = 0, tot = 0;
						var now = [for( s in ExpData.ExpOffline.make(u.seed, u.start, u.licenses, u.pos, u.abandoned, u.gone).systems ) { var c = Comets.of(u, s); s.id + (c == null ? ":-" : ":" + c.biome + "/franja " + c.comet); }];
						for( s in 0...10 )
							for( k in Comets.slot(u.seed, s, Licenses.now()) - 300...Comets.slot(u.seed, s, Licenses.now()) + 300 ) {
								tot++;
								if( Comets.drawn(u.seed, s, k) ) n++;
							}
						Sys.println("cometas ahora: " + now.join(" ") + " | con cometa " + n + " de " + tot + " franjas (1 de " + Math.round(tot / n * 100) / 100 + ")");
					default: Sys.println("comet: orden desconocida " + a[1]);
					}
				case "expgo": app.explorer.devClickPoint(f(a[1]), f(a[2]));
				case "expgor": app.explorer.devClickPoint(f(a[1]), f(a[2]), true); // expgor DX DY: punto relativo a la nave
				case "expangle": Sys.println(app.explorer.devShipAngle());
				case "expship": app.explorer.devDumpShip(shotPath(a[1]));
				case "expinfo": Sys.println(app.explorer.devInfo());
				case "explabels": Sys.println(SectorLabels.devScan(a.length > 1 ? Std.parseInt(a[1]) : 1, a.length > 2 ? Std.parseInt(a[2]) : 1000));
				case "exprobot": app.explorer.devClickRobot();
				case "exprsys": app.explorer.devClickRobotSystem(); // el sistema abierto mas cercano al robot
				case "exprinfo": Sys.println(app.explorer.devRobotInfo());
				case "expdock": @:privateAccess app.dockRobot(); // como acoplarse al robot en el mapa: se entra en la nave nodriza
				case "exppause": @:privateAccess app.openMapPause(); // Esc en el mapa
				case "landhome": app.devLandHome(); // aterrizar en el planeta del que despegaste
				case "reload": app.devReload(); // Menu principal y Continuar con esta partida
				case "newgame": newGame(app, a.slice(1));
				case "expesc": app.explorer.escape(); // Esc o Start del mando en el mapa
				case "screen2": @:privateAccess app.show(a[1]); // abre una pantalla de menu sin cambiar de estado
				case "setlang":
					// setlang es|en|fr: como el selector de idioma de Opciones > General
					Settings.lang = a[1];
					Lang.setCode(a[1]);
					Settings.save();
					@:privateAccess app.rebuildScreens("options.general");
					Sys.println("pantalla " + @:privateAccess app.currentName + " mapa " + (app.explorer != null) + " pausa " + (app.explorer != null && app.explorer.paused));
				case "closewin":
					// closewin: lo que hace la X de la ventana (guardar), sin cerrar el juego
					hxd.Window.getInstance().onClose();
					var i = SaveData.read(app.curInfo().id);
					var u = i != null ? i.uni : null;
					Sys.println("guardado: pos " + (u != null ? "" + u.pos : "-") + (u != null && u.space == true ? " en el espacio" : "") + (u != null && u.ship != null ? " nave " + Std.int(u.ship.x) + "," + Std.int(u.ship.y) : ""));
				case "walk":
					g.debugSpeed = f(a[1]) * 0.15;
					g.debugStrafe = a.length > 2 ? f(a[2]) * 0.15 : 0;
				case "jet": g.debugJet = a[1] == "1";
				// el pseudo del multijugador (antes de mp host o mp join): los guiones del chat escriben a un pseudo conocido
				case "pseudo": Settings.pseudo = unescape(l.substr(l.indexOf(" ") + 1));
				case "chatopt":
					// chatopt OPCION 0|1: una de Opciones > Chat (ChatBox.ChatKind), guardada como desde el menu
					var on = a[2] == "1";
					switch( a[1] ) {
						case "mydeath": Settings.chatMyDeath = on;
						case "deaths": Settings.chatDeaths = on;
						case "joins": Settings.chatJoins = on;
						case "planet": Settings.chatPlanet = on;
						default: Sys.println("chatopt: " + a[1] + "? (mydeath, deaths, joins, planet)");
					}
					Settings.save();
				case "press", "release":
					// eventos de teclado de la ventana: hxd.Key los ve como si se hubieran pulsado (isPressed en la siguiente actualizacion)
					for( n in a.slice(1) ) keyEvent(a[0] == "press", keyCode(n));
				case "tap":
					keyEvent(true, keyCode(a[1]));
					tapKey = keyCode(a[1]);
				case "type":
					// por caracteres, como SDL (un emoji, un evento con todo su punto de codigo, no sus dos mitades)
					var text = unescape(l.substr(l.indexOf(" ") + 1)), i = 0;
					while( i < text.length ) {
						var c = text.charCodeAt(i++);
						if( c >= 0xD800 && c <= 0xDBFF && i < text.length ) c = (((c - 0xD800) << 10) | (text.charCodeAt(i++) - 0xDC00)) + 0x10000;
						var e = new hxd.Event(ETextInput);
						e.charCode = c;
						hxd.Window.getInstance().event(e);
					}
				case "wheel":
					// donde dejo el raton la ultima orden mouse (la lista del editor de kubes solo la recibe encima); sin ella, en 0,0
					var e = mousePos == null ? new hxd.Event(EWheel) : new hxd.Event(EWheel, mousePos[0], mousePos[1]);
					e.wheelDelta = f(a[1]);
					hxd.Window.getInstance().event(e);
				case "webwheel":
					// un gesto del navegador: tras una pausa (otro gesto), un evento cada 16 ms, por WheelSteps como en WebMain.wheel
					var mode = a[1], shift = StringTools.startsWith(mode, "shift-");
					if( shift ) mode = mode.substr(6);
					if( mode != "mac" && mode != "win" && mode != "lines" && mode != "px" ) throw "webwheel: modo " + a[1];
					webClock += 1000;
					var steps = [], p = mousePos == null ? [0., 0.] : mousePos;
					for( s in a.slice(2) ) {
						var d = f(s);
						webClock += 16;
						// wheelDeltaY: Chrome y Safari en un Mac, -3 x deltaY (0.1 lineas de macOS = 4 px = 12); Chrome en Windows, 120 por 100 px
						var wd = mode == "mac" ? Math.round(-3 * d) : mode == "win" ? Math.round(-1.2 * d) : 0;
						var n = shift ? WheelSteps.browser.step(d, 0, true, mode == "lines" ? 1 : 0, wd, 0, webClock) : WheelSteps.browser.step(0, d, false, mode == "lines" ? 1 : 0, 0, wd, webClock);
						steps.push(n);
						WheelSteps.dispatch(n, p[0], p[1]);
					}
					// antes (Heaps: deltaY / 120) cada evento con deltaY daba un paso; la rueda en horizontal (deltaY 0), ninguno
					Sys.println("webwheel " + a[1] + ": " + steps.length + " eventos, " + steps.filter(n -> n != 0).length + " pasos (antes " + (shift ? 0 : steps.length) + ")  " + steps.join(" "));
				case "mouse":
					// de la zona W x H a pixeles de la ventana (LetterBox)
					var area = Ui.Theme.visibleArea(), eng = h3d.Engine.getCurrent();
					var mx = (f(a[1]) - area.x) * eng.width / area.w, my = (f(a[2]) - area.y) * eng.height / area.h;
					var win = hxd.Window.getInstance();
					// como un movimiento de verdad, la ventana sabe donde esta el puntero (Screen.holdHover lo mira)
					@:privateAccess { win.curMouseX = Std.int(mx); win.curMouseY = Std.int(my); }
					mousePos = [mx, my];
					win.event(new hxd.Event(EMove, mx, my));
					// down / up: apretar o soltar solo, para arrastrar (mouse X Y down, mouse X2 Y2, mouse X2 Y2 up)
					if( a[3] == "click" || a[3] == "down" ) win.event(new hxd.Event(EPush, mx, my));
					if( a[3] == "click" || a[3] == "up" ) win.event(new hxd.Event(ERelease, mx, my));
				case "menu":
					@:privateAccess app.toMainMenu();
					inMenu = true;
				case "devsaves": app.devSaves(Std.parseInt(a[1]));
				case "savecopy": saveCopy(a[1]);
				case "breaksave": breakSave();
				case "unknownsave": unknownSave(g, l.substr(l.indexOf(" ") + 1));
				case "migrate": remigrate(a);
				case "trace": trace = true;
				case "shop": app.openShop();
				case "screen": @:privateAccess app.show(a[1]);
				case "keyrow":
					// keyrow ACCION CASILLA: en Configurar las teclas (KeysScreen), el foco en esa casilla de esa accion
					var ks = Std.downcast(@:privateAccess app.current, KeysScreen);
					if( ks == null ) Sys.println("keyrow: la pantalla de teclas no esta abierta");
					else for( i in 0...ks.rows.length ) if( ks.rows[i].id == a[1] ) {
						ks.setFocus(i);
						ks.rows[i].slot = Std.parseInt(a[2]);
					}
				case "kubeinvite":
					// como la primera vez: la ventana sale al entrar en el editor (una vez, como en el juego)
					kubeInvite = a[1] != "0";
					if( kubeInvite ) Settings.kubeInvited = false;
				case "kube":
					var k = Std.downcast(@:privateAccess app.current, KubeEditor);
					if( k == null ) Sys.println("kube: el editor de kubes no esta abierto");
					else switch( a[1] ) {
						case "load": k.devLoadBlock(bk(a[2]));
						case "shape": k.devShape(a[2]);
						case "face": k.devFace(KubeData.FACES.indexOf(a[2]));
						case "paint":
							var c = a[6] == "0" ? 0 : (Std.parseInt("0x" + a[6].substr(0, 2)) << 24) | Std.parseInt("0x" + a[6].substr(2));
							k.devPaint(Std.parseInt(a[2]), Std.parseInt(a[3]), Std.parseInt(a[4]), Std.parseInt(a[5]), c);
						case "name": k.devName(a.slice(2).join(" "));
						case "tab": k.devTab(Std.parseInt(a[2]));
						case "file": k.devLoadFile(Std.parseInt(a[2]));
						case "save": k.saveKube();
						case "tile": k.devTiles(Std.parseInt(a[2]));
						case "zoom": k.devZoom(f(a[2]));
						case "view": k.devView();
						case "px": Sys.println("kube px " + a[2] + "," + a[3] + ": " + k.devPixels(Std.parseInt(a[2]), Std.parseInt(a[3]), a.length > 4 ? Std.parseInt(a[4]) : 1));
						// pagina Bloque (KubeBlockPage): page 0|1, bname es|en|fr TEXTO, craftable, layer N (elegir), addlayer, dellayer N,
						// lshape N single|line|square LADO, count N, pick BLOQUE (clic en Kubes del juego), pickfile N (en Mis kubes)
						case "page": k.devPage(Std.parseInt(a[2]));
						case "bname": k.devBlockPage().devName(a[2], a.slice(3).join(" "));
						case "craftable": k.devBlockPage().devCraftable();
						case "layer": k.devBlockPage().devSelect(Std.parseInt(a[2]));
						case "addlayer": k.devBlockPage().devAdd();
						case "dellayer": k.devBlockPage().devRemove(Std.parseInt(a[2]));
						case "lshape": k.devBlockPage().devShape(Std.parseInt(a[2]), a[3], a.length > 4 ? Std.parseInt(a[4]) : 1);
						case "count": k.devBlockPage().devCount(Std.parseInt(a[2]));
						case "pick": k.devPickBlock(bk(a[2]));
						case "pickfile": k.devPickFile(Std.parseInt(a[2]));
						default: Sys.println("kube: orden desconocida " + a[1]);
					}
				case "edkube":
					editorKube(app, g, a);
				case "winsize":
					// winsize ANCHO ALTO: tamano de la ventana, para probar ventanas mas anchas o mas altas que 16:9
					hxd.Window.getInstance().resize(Std.parseInt(a[1]), Std.parseInt(a[2]));
				case "uifit":
					// uifit [NOMBRE]: lo que se sale de su sitio en lo que se ve (UiFit): textos fuera de su boton, de su panel o de
					// la ventana, textos o botones encima de otros
					var e = h3d.Engine.getCurrent();
					var bad = UiFit.check(@:privateAccess app.s2d, @:privateAccess app.ui);
					var head = "uifit " + (a.length > 1 ? a[1] + " " : "") + "(" + e.width + "x" + e.height + " " + Lang.code() + ", " + @:privateAccess app.currentName + ")";
					Sys.println(head + (bad.length == 0 ? ": OK" : ": " + bad.length));
					for( b in bad ) Sys.println("  " + b);
				case "buttonk":
					// buttonk CLAVE: activa el control de la ventana o del menu abierto cuyo texto es Lang.t(CLAVE) (Anadir, Crear...)
					var s = @:privateAccess (app.modal != null && app.modal.parent != null ? app.modal : app.current), done = false;
					if( s != null ) for( w in s.widgets ) if( !done && @:privateAccess w.label.text == Lang.t(a[1]) ) {
						s.setFocus(s.widgets.indexOf(w));
						w.activate();
						done = true;
					}
					if( !done ) Sys.println("buttonk: no hay control " + a[1]);
				case "ask":
					// ask password|create|server|kubes|newgen: abre esa ventana (o el editor de kubes con su invitacion, despues de
					// kubeinvite; newgen: la pregunta de una partida de un generador mas reciente)
					@:privateAccess switch( a[1] ) {
						case "password": app.askPassword({ name : "Serveur de la Galaxie lointaine", host : "127.0.0.1", port : 55055 });
						case "create": app.askCreate(app.current);
						case "server": app.askServer(app.current, null, null);
						case "kubes": app.openKubes();
						// la pregunta mas larga (titulo en dos lineas y el aviso en cuatro): partida de un generador mas reciente
						case "newgen": app.askConfirm(app.current, Lang.t("newgen.ask"), Lang.t("newgen.warn"), Ui.Theme.DANGER, function() {}, null, null, Lang.t("continue"), Lang.t("back"));
						default: Sys.println("ask: ventana desconocida " + a[1]);
					}
				case "giftnotice":
					// giftnotice N DE: el aviso violeta de N regalos (1: de DE) arriba a la izquierda, como al recibirlos
					var n = Std.parseInt(a[1]), from = a.slice(2).join(" ");
					var l : Array<Msg.NetGift> = [for( i in 0...n ) { id : i, from : from, t : 0, items : [{ k : Block.get(BWood).index, n : 40 }] }];
					@:privateAccess app.giftNotify.push(app.giftNews(l));
				case "cover":
					// cover NOMBRE: lo abierto tapa toda la ventana? (y guarda port/out/cover_NOMBRE.png con solo eso dibujado)
					Sys.println("cover " + (a.length > 1 ? a[1] + " " : "") + app.devCover(a[1]));
				case "close":
					// close: cierra la tienda, el cofre, el inventario, la paleta, el mapa de estrellas o el menu abierto (como Esc)
					@:privateAccess {
						app.closeChest();
						app.closeStorage();
						app.closeInventory();
						app.closeShop();
						app.closeContracts();
						app.closePalette();
						if( app.explorer != null ) app.devLandHome(); // del mapa se sale aterrizando
						if( app.current != null ) app.resume();
					}
					inPause = false;
				case "pause":
					@:privateAccess app.pause();
					inPause = true;
				case "f2":
					// como la tecla: soltar y pulsar F2; la captura se hace en la siguiente actualizacion
					var win = hxd.Window.getInstance();
					for( k in [hxd.Event.EventKind.EKeyUp, hxd.Event.EventKind.EKeyDown] ) {
						var e = new hxd.Event(k);
						e.keyCode = hxd.Key.F2;
						win.event(e);
					}
				case "creative": @:privateAccess g.creative = true;
				case "creativegame":
					g.info.creative = true;
					@:privateAccess g.creative = true;
				case "mode":
					// mode survival|creative: si no esta ya en ese modo, la bascula como desde el boton (en aventura no hace nada)
					if( g.creative == (a[1] == "survival") ) app.switchMode();
					Sys.println("modo: " + modeInfo(app, g));
				case "hidebutton":
					// el boton Devenir invisible / Redevenir visible de la paleta abierta (administrador en multijugador)
					var b = @:privateAccess app.hideBtn;
					if( b == null ) Sys.println("hidebutton: no hay boton (paleta cerrada, o no es administrador en multijugador)");
					else b.activate();
				case "modebutton":
					if( app.invScreen != null && app.invScreen.corner != null ) cast(app.invScreen.corner, Ui.Button).activate();
					else if( app.palette != null )
						for( c in app.palette )
							if( Std.isOfType(c, Ui.Button) ) {
								cast(c, Ui.Button).activate();
								break;
							}
				case "fadelog":
					if( a[1] == "on" ) fadeLog = { frames : 0, t0 : g.playSeconds, a : 0., col : 0, low : 0., riseCol : 0, rises : [], steps : [], max : 0. };
					else if( fadeLog != null ) {
						fadeSummary(g);
						fadeLog = null;
					}
				case "maxfps": Settings.maxFps = Std.parseInt(a[1]);
				case "fps": Sys.println("fps " + Std.int(hxd.Timer.fps()));
				case "chunksort":
					// chunksort on|off: la pasada opaca de cerca a lejos (GameRenderer) o en el orden de la escena, como --nochunksort
					GameRenderer.sortChunks = a[1] != "off";
				case "perf":
					// perf start | perf stop ETIQUETA: media, mediana, p95 y maximo del intervalo entre imagenes (GalaxyApp.perfStop)
					if( a[1] == "start" ) app.perfStart();
					else Sys.println(app.perfStop(a.length > 2 ? a.slice(2).join(" ") : ""));
				case "helptext":
					// helptext 0|1: opcion de ayuda en pantalla (no se guarda); helptext old: settings.json como el de una version
					// anterior (showHelp true, sin helpText), que se lee la proxima vez que se abra el juego
					if( a[1] == "old" ) {
						var path = Settings.dir() + "/settings.json";
						var o : Dynamic = haxe.Json.parse(sys.io.File.getContent(path));
						Reflect.deleteField(o, "helpText");
						Reflect.setField(o, "showHelp", true);
						sys.io.File.saveContent(path, haxe.Json.stringify(o, null, "  "));
					} else
						Settings.showHelp = a[1] == "1";
				case "wheelwrap":
					// wheelwrap 0|1: opcion Rueda del raton en bucle (se guarda); wheelwrap old: quita el campo de settings.json, como el
					// de una version anterior (la proxima vez que se abra el juego, la opcion vuelve a la de por defecto)
					if( a[1] == "old" ) {
						var path = Settings.dir() + "/settings.json";
						var o : Dynamic = haxe.Json.parse(sys.io.File.getContent(path));
						Reflect.deleteField(o, "wheelWrap");
						sys.io.File.saveContent(path, haxe.Json.stringify(o, null, "  "));
					} else {
						Settings.wheelWrap = a[1] == "1";
						Settings.save();
					}
				case "hangar": app.startHangar();
				case "talk":
					// talk: como el clic sobre el robot comerciante: dice si se le apunta (GameView.aimedMerchant) y, si si, abre el panel
					// de hablar con el (el guion sigue en el; button N elige y close lo cierra)
					var aimed = g.aimedMerchant();
					Sys.println("robot apuntado: " + aimed);
					if( aimed ) {
						app.openRobotTalk();
						inPause = true;
					}
				case "computer":
					// el menu del ordenador de a bordo, como al activarlo (el guion sigue; close lo cierra)
					@:privateAccess app.openComputer();
					inPause = true;
				case "upgrade":
					// upgrade ID [N] (sin pagar) | upgrade buy|on|off ID (como los botones de la pantalla)
					var info = app.curInfo();
					if( a[1] == "buy" || a[1] == "on" || a[1] == "off" ) {
						var act : EscorpUpgrades.UpgradeAction = a[1] == "buy" ? UBuy : a[1] == "on" ? UOn : UOff;
						var u = EscorpUpgrades.get(a[2]);
						Sys.println("upgrade " + a[1] + " " + a[2] + ": " + (u != null && @:privateAccess app.upgradeAction(u, act)));
					} else devUpgrade(info, a[1], a.length > 2 ? Std.parseInt(a[2]) : 1);
					if( @:privateAccess app.invBar != null ) @:privateAccess app.invBar.refresh();
				case "buoys":
					devUpgrade(app.curInfo(), EscorpUpgrades.BUOY, Std.parseInt(a[1]));
					if( @:privateAccess app.invBar != null ) @:privateAccess app.invBar.refresh();
				case "escorp":
					// escorp [upgrades]: el submenu Contactar con la ESCorp abierto desde el ordenador de a bordo, como el jugador (y su
					// pantalla de Mejoras ESCorp); el guion sigue, close lo cierra. escorp button: pulsa el boton Contactar con la ESCorp
					// del ordenador abierto (su sitio cambia en el tutorial). escorp hexalite N: deja N de hexalita (la carga CBonus)
					if( a[1] == "hexalite" ) {
						var k = Type.enumIndex(CBonus), cs = g.inv.inv.charges;
						for( c in cs.copy() ) if( c.c == k ) cs.remove(c);
						if( Std.parseInt(a[2]) > 0 ) g.inv.addCharge(CBonus, Std.parseInt(a[2])) else g.inv.display();
					} else if( a[1] == "button" ) {
						var b = @:privateAccess app.computerEscorp;
						if( b != null && @:privateAccess app.current != null && @:privateAccess app.current.widgets.indexOf(b) >= 0 ) b.activate();
						else Sys.println("escorp button: el ordenador de a bordo no esta abierto");
					} else {
						@:privateAccess {
							app.openComputer();
							app.openEscorp();
							if( a[1] == "upgrades" ) app.openUpgrades();
						}
						inPause = true;
					}
				case "shipmenu":
					// shipmenu: el submenu Nave (Pilotar la nave, Modificar la nave) abierto desde el ordenador de a bordo, como el
					// jugador; el guion sigue, close lo cierra. shipmenu button: pulsa el boton Nave del ordenador abierto
					if( a[1] == "button" ) {
						var b = @:privateAccess app.computerShip;
						if( b != null && @:privateAccess app.current != null && @:privateAccess app.current.widgets.indexOf(b) >= 0 ) b.activate();
						else Sys.println("shipmenu button: el ordenador de a bordo no esta abierto");
					} else {
						@:privateAccess {
							app.openComputer();
							app.openShip();
						}
						inPause = true;
					}
				case "tuto":
					// tuto new|notuto [semilla]: partida de aventura nueva, en el espacio (con o sin tutorial); tuto step N; tuto skip
					switch( a[1] ) {
					case "new", "notuto": app.devNewGame(a[1] == "new", a.length > 2 ? Std.parseInt(a[2]) : 1234);
					case "step": if( app.curInfo().tuto != null ) app.curInfo().tuto.step = Std.parseInt(a[2]);
					case "skip": app.skipTutorial();
					case "spot":
						// tuto spot N: el bloque N del tutorial (TutoInfo.spots, en el orden de print tuto) en fx fy fz; tras pasar o
						// acabar el tutorial (sin bloques), los de la ultima lista vista
						var info = app.curInfo(), sp = info.tuto == null ? null : info.tuto.spots;
						if( sp != null && sp.length > 0 ) tutoSpots = sp.copy();
						var i = Std.parseInt(a[2]) * 4;
						found = tutoSpots == null || i + 2 >= tutoSpots.length ? null : { x : tutoSpots[i], y : tutoSpots[i + 1], z : tutoSpots[i + 2] };
						if( found == null ) Sys.println("tuto spot " + a[2] + ": no hay");
					case "ask": @:privateAccess app.askSkip(app.current); // la ventana de confirmacion (con la pausa abierta)
					case "rule":
						// tuto rule place|break x y z Bloque: lo que dicen las reglas del hangar del tutorial (null = se puede)
						var r = g.hangarRule;
						Sys.println("regla " + a[2] + " " + a[3] + "," + a[4] + "," + a[5] + " " + a[6] + ": " + (r == null ? "sin reglas" : "" + r(a[2] == "place", Std.parseInt(a[3]), Std.parseInt(a[4]), Std.parseInt(a[5]), bk(a[6]))));
					case "view":
						// de pie a 6 bloques del primer objetivo, por su lado libre, mirandolo (para las capturas)
						var t = @:privateAccess app.tutorial.targets(g)[0];
						if( t != null ) {
							var d = [1, 0];
							for( o in [[-1, 0], [1, 0], [0, -1], [0, 1]] ) if( w.block(t.x + o[0], t.y + o[1], t.z) == null ) d = o;
							lines.insert(pc, "lookat " + (t.x + 0.5) + " " + (t.y + 0.5) + " " + (t.z + 0.5));
							lines.insert(pc, "tp " + (t.x + 0.5 + d[0] * 6) + " " + (t.y + 0.5 + d[1] * 6) + " top");
						}
					case "goto", "goin", "mine", "activate":
						// sobre el primer objetivo marcado: goto = de pie a 1,5 bloques mirandolo; goin = dentro de su celda (el rayo de
						// la nave, que hay que pisar); mine y activate como esas ordenes
						var t = @:privateAccess app.tutorial.targets(g)[0];
						if( t == null ) Sys.println("tuto " + a[1] + ": sin objetivo");
						else if( a[1] == "goin" ) lines.insert(pc, "tp " + (t.x + 0.5) + " " + (t.y + 0.5) + " " + t.z);
						else if( a[1] == "goto" ) {
							// en una celda libre junto a el (con sitio para la cabeza): el hueco del risco, el lado del filon
							var at = null;
							for( o in [[-1, 0, 0], [1, 0, 0], [0, -1, 0], [0, 1, 0], [0, 0, 1]] )
								if( at == null && w.block(t.x + o[0], t.y + o[1], t.z + o[2]) == null && w.block(t.x + o[0], t.y + o[1], t.z + o[2] + 1) == null )
									at = { x : t.x + o[0], y : t.y + o[1], z : t.z + o[2] };
							lines.insert(pc, "lookat " + (t.x + 0.5) + " " + (t.y + 0.5) + " " + (t.z + 0.5));
							lines.insert(pc, at == null ? "tp " + (t.x - 1.5) + " " + (t.y + 0.5) + " top" : "tp " + (at.x + 0.5) + " " + (at.y + 0.5) + " " + at.z);
						} else {
							// mine: despues se pone en la celda que queda libre para recoger lo que suelta
							if( a[1] == "mine" ) {
								lines.insert(pc, "wait 40");
								lines.insert(pc, "tp " + (t.x + 0.5) + " " + (t.y + 0.5) + " " + t.z);
							}
							lines.insert(pc, a[1] + " " + t.x + " " + t.y + " " + t.z);
						}
					}
				case "mothership": app.startMothership();
				case "settop":
					// pone un bloque encima del primero que haya en la columna (para probar el hangar)
					var x = Std.parseInt(a[1]), y = Std.parseInt(a[2]), z = 14;
					while( z > 0 && w.block(x, y, z) == null ) z--;
					w.setBlock(x, y, z + 1, bk(a[3]));
					Sys.println("settop " + x + "," + y + "," + (z + 1));
				case "hangarexit":
					// sin partida (en el mapa) no hace nada; con la nave no valida abre la ventana de salir sin guardar (el juego en
					// pausa): el guion sigue en ella
					if( g != null && g.onHangarExit != null ) g.onHangarExit();
					if( Type.enumConstructor(@:privateAccess app.state) == "Paused" ) inPause = true;
				case "chestclick":
					// chestclick LADO N: clic de verdad en la casilla N de la cantina (0) o del inventario (1), como slots click
					if( app.chest != null ) slots(app, ["slots", "click", a[1] + ":" + a[2]]);
				case "chestfocus": if( app.chest != null ) app.chest.devFocus(Std.parseInt(a[1]), Std.parseInt(a[2]));
				case "shopclose": if( app.shop != null ) @:privateAccess app.closeShop();
				case "contracts":
					switch( a[1] ) {
					case null:
						// lo que tarda en abrirse (una linea por contrato en curso: mp fakecontracts)
						var t0 = haxe.Timer.stamp();
						app.openContracts();
						Sys.println("contratos: panel abierto en " + Std.int((haxe.Timer.stamp() - t0) * 1000) + " ms, " + Contracts.active(g.info).length + " en curso");
					case "close": app.closeContracts();
					case "slot":
						var s = Std.parseInt(a[2]);
						Contracts.devSlot = s < 0 ? null : s;
					case "fill":
						// fill i [n]: bloques del contrato i del tablero; fill a J [n]: los que faltan al contrato en curso J; fill s [n]:
						// tierra roja, la que falta al contrato especial (o n)
						if( a[2] == "s" ) {
							g.inv.addBlocks(Contracts.specialBlock(), a[3] != null ? Std.parseInt(a[3]) : Contracts.SPECIAL_N - Contracts.specialGiven(g.info));
							if( app.contracts != null ) @:privateAccess app.contracts.refresh();
						} else if( a[2] == "a" ) {
							var ac = Contracts.active(g.info)[Std.parseInt(a[3])];
							g.inv.addBlocks(Contracts.blockOf(ac), a[4] != null ? Std.parseInt(a[4]) : ac.n - ac.given);
						} else {
							var c = Contracts.board(Contracts.slot())[Std.parseInt(a[2])];
							g.inv.addBlocks(c.block, a[3] != null ? Std.parseInt(a[3]) : c.n);
						}
					case "abandon":
						// abandon J: con el panel abierto, su boton Abandonar (confirmacion: button 1 = Si); si no, sin preguntar
						var ac = Contracts.active(g.info)[Std.parseInt(a[2])];
						if( app.contracts != null ) app.contracts.askAbandon(ac) else Sys.println("abandon -> " + (ac != null && Contracts.abandon(g.info, ac)));
					case "empty":
						// empty: vacia las casillas del inventario (la partida de prueba empieza casi llena), para probar los dones parciales
						for( k in 0...g.inv.inv.t.length ) g.inv.inv.t[k] = null;
						g.inv.display();
					case "full":
						// full: llena las casillas vacias del inventario con una roca cada una (contrato especial con el inventario lleno)
						for( k in 0...g.inv.inv.t.length ) if( g.inv.inv.t[k] == null ) g.inv.inv.t[k] = { k : Block.get(BRock).index, n : 1 };
						g.inv.display();
						if( app.contracts != null ) @:privateAccess app.contracts.refresh();
					case "old":
						// old: los contratos como en una partida de antes de los contratos en curso (sin abandonados ni en curso), para
						// probar que se leen tras savegame y reload
						var c = Contracts.state(g.info);
						g.info.contracts = { slot : c.slot, done : c.done };
					case "load": @:privateAccess Contracts.config = Contracts.load(a[2]);
					default:
					}
				case "kub":
					// Base de datos ESCorp (Kubindex): abrir, cerrar, pestana, ficha, categoria, flechas; olvidar todo, localizar o
					// recuperar un bloque como al jugar; leer otro kubindex.json
					var info = app.curInfo();
					switch( a[1] ) {
					case null: app.openDatabase();
					case "close": app.closeDatabase();
					case "tab": if( app.database != null ) app.database.setTab(Std.parseInt(a[2]));
					case "pick": if( app.database != null ) app.database.pick(KubData.get().entryOrCharge(bk(a[2])));
					case "page": if( app.database != null ) app.database.view.page(Std.parseInt(a[2]));
					case "nav": if( app.database != null ) app.database.view.nav(Std.parseInt(a[2]), Std.parseInt(a[3]));
					// scroll N: N pasos de la rueda hacia abajo en la pestana (el final de las recetas: las de los kubes del editor)
					case "scroll": if( app.database != null ) for( _ in 0...Std.parseInt(a[2]) ) app.database.view.scroll(1);
					case "forget": info.kub = Kubindex.empty();
					case "visit": Kubindex.visit(info);
					case "all":
						// todo recuperado: cada ficha, un planeta de cada tipo, cada tipo de cometa y cada anomalia (sin nada nuevo)
						var k = Kubindex.ensure(info), d = KubData.get();
						k.got = [for( e in d.entries.concat(d.charges) ) Type.enumConstructor(e.k)];
						k.seen = [];
						k.fresh = [];
						var types : Array<String> = KubData.PLANETS;
						k.planets = [for( i in 0...types.length ) { id : -1 - i, b : types[i] }];
						k.comets = [for( i in 0...Comets.KINDS.length ) { sys : -1, slot : i, b : Comets.KINDS[i] }];
						k.anomalies = [for( a in d.anomalies ) a.id];
					case "anomaly": Kubindex.encounter(info, a[2]);
					case "goanomaly":
						// junto a la anomalia N del planeta (World.anomalies)
						var an = w.anomalies()[Std.parseInt(a[2])];
						g.px = an.x + 0.5;
						g.py = an.y + 0.5;
						// a su altura (las de las cuevas): la celda libre mas cercana con suelo debajo y sitio para la cabeza; si no, sobre el suelo
						g.pz = w.topCollide(an.x, an.y) + 0.01;
						var free = function(x, y, z) return w.block(x, y, z) == null;
						var done = false;
						for( r in 0...8 ) {
							for( dx in -r...r + 1 ) {
								for( dy in -r...r + 1 ) {
									for( z in an.z - 2...an.z + 8 ) {
										var x = an.x + dx, y = an.y + dy;
										if( done || !free(x, y, z) || !free(x, y, z + 1) || free(x, y, z - 1) ) continue;
										g.px = x + 0.5;
										g.py = y + 0.5;
										g.pz = z + 0.01;
										done = true;
									}
								}
							}
							if( done ) break;
						}
						Sys.println("anomalia " + an.n + " en " + an.x + "," + an.y + "," + an.z + " jugador z=" + Std.int(g.pz));
					case "see": Kubindex.see(info, bk(a[2]));
					case "got": Kubindex.gain(info, bk(a[2]));
					case "break": Kubindex.broke(info, bk(a[2]));
					case "load": KubData.reload(a[2]);
					case "desc":
						// kub desc Bloque idioma texto: descripcion de prueba de la ficha (solo en memoria; \n = salto de linea); sin
						// texto, la quita
						var words = l.split(" ").filter(function(s) return s != "");
						var d = KubData.get();
						d.setDescription(d.entryOrCharge(bk(a[2])), a[3], words.slice(4).join(" ").split("\\n").join("\n"));
					default:
					}
				case "savegame": @:privateAccess app.saveGame(false); // guardar la partida como F5 (sin aviso)
				case "autosave": @:privateAccess app.autosaveTimer = 120; // la guardada automatica, ya
				case "ctxlost":
					#if web
					// el camino de verdad: el navegador quita el contexto (webglcontextlost, que WebMain trata) y lo devuelve a los 2 s
					// (webglcontextrestored): la pagina no se recarga sola ni vuelve a dibujar
					var gl : Dynamic = @:privateAccess (cast app.engine.driver : h3d.impl.GlDriver).gl;
					var lose : Dynamic = gl.getExtension("WEBGL_lose_context");
					if( lose == null ) Sys.println("ctxlost: este navegador no tiene WEBGL_lose_context");
					else {
						lose.loseContext();
						haxe.Timer.delay(function() lose.restoreContext(), 2000);
						Sys.println("ctxlost: contexto WebGL perdido (vuelve a los 2 s)");
					}
					#else
					Sys.println("ctxlost: solo existe en la version web");
					#end
				case "genversion": app.curInfo().genVersion = Std.parseInt(a[1]);
				case "events": app.curInfo().events = a[1] == null || a[1] == "off" ? null : a[1].split(",");
				case "shipat":
					var gv = @:privateAccess app.game;
					if( gv != null && gv.ship != null ) app.curInfo().shipAt = { x : Std.int(gv.ship.x) + Std.parseInt(a[1]), y : Std.int(gv.ship.y) + Std.parseInt(a[2]) };
				case "date": CalendarEvents.forcedDay = a[1] == "off" ? null : CalendarEvents.parseDay(a[1]);
				case "snowtime": @:privateAccess app.snow.devTime = a[1] == "off" ? null : f(a[1]);
				case "deliver":
					// deliver i: da lo que llevas a la linea i del tablero; deliver a J: al contrato en curso J (con el panel abierto, como
					// su boton)
					var ok : Bool, what : String;
					if( a[1] == "s" ) {
						// deliver s: al contrato especial
						what = "especial";
						ok = app.contracts != null ? app.contracts.giveSpecial() : Contracts.giveSpecial(g.info, g.inv);
					} else if( a[1] == "a" ) {
						var ac = Contracts.active(g.info)[Std.parseInt(a[2])];
						what = "en curso " + a[2];
						ok = ac != null && (app.contracts != null ? app.contracts.give(ac) : Contracts.give(g.info, g.inv, ac));
					} else {
						var i = Std.parseInt(a[1]);
						what = "" + i;
						ok = app.contracts != null ? app.contracts.deliver(i) : Contracts.deliver(g.info, g.inv, i);
					}
					Sys.println("deliver " + what + " -> " + (ok ? "dado" : "rechazado") + " creditos=" + g.info.credits);
				case "shopnav": if( app.shop != null ) app.shop.devNav(Std.parseInt(a[1]), Std.parseInt(a[2]), a[3] == "a");
				case "buy", "sell":
					// buy CLAVE n / sell CLAVE n (clave de Market: b<bloque> o c<carga>; o el nombre del bloque, p.ej. BWood)
					var w = Market.ware(a[1]);
					if( w == null ) w = Market.wareOfBlock(bk(a[1]));
					if( app.shop != null ) { if( a[0] == "buy" ) app.shop.doBuy(w, Std.parseInt(a[2])) else app.shop.doSell(w, Std.parseInt(a[2])); }
					Sys.println(a[0] + " " + w.block.k + " x" + a[2] + " -> creditos=" + g.info.credits + " compra=" + g.market.buyPrice(w) + " venta=" + g.market.sellPrice(w));
				case "mine":
					// mine X Y Z: apunta al centro del bloque, excava con el excavador y dice cuanto tarda en romperse
					var x = Std.parseInt(a[1]), y = Std.parseInt(a[2]), z = Std.parseInt(a[3]);
					var dx = x + 0.5 - g.px, dy = y + 0.5 - g.py, dz = z + 0.5 - (g.pz + GameView.VIEW_Z);
					g.yaw = Math.atan2(dy, dx);
					g.pitch = Math.atan2(dz, Math.sqrt(dx * dx + dy * dy));
					g.inv.select(0);
					g.debugKey = "dig";
					mining = { x : x, y : y, z : z, b : w.block(x, y, z), t0 : g.playSeconds, power : g.miningPower };
				case "key": g.debugKey = a[1];
				case "unkey": g.debugKey = null;
				case "print": print(a, g, app);
				case "loadshot":
					loadShot = a[1];
					loadShotWait = a.length > 2 ? Std.parseInt(a[2]) : 5;
				case "shot":
					// "%b" = bioma: un mismo guion sirve para varios biomas (--bgbiome)
					app.capture(shotPath(w != null ? StringTools.replace(a[1], "%b", w.biomeName) : a[1]), false);
				case "quit":
					return true;
				case "boot":
					// solo al principio del guion, en la pantalla de arranque (bootFrame)
					Sys.println(l + ": el arranque ya habia terminado");
				default:
					Sys.println("orden desconocida: " + l);
				}
			} catch( e : Dynamic ) {
				Sys.println("ERROR en '" + l + "': " + e);
			}
			// tras cada orden se deja pasar una actualizacion para que el juego la procese
			return false;
		}
		return true;
	}

	/** orden newgame: el formulario de Nueva partida, buscando sus filas por el titulo (como las ve el jugador) */
	function newGame( app : GalaxyApp, args : Array<String> ) @:privateAccess {
		if( app.game != null || app.explorer != null ) app.toMainMenu();
		app.show("new");
		var biome : Ui.Selector = null, create : Ui.Widget = null;
		for( w in app.current.widgets ) {
			// el bioma solo se elige en creativo (PR 54): se pasa el modo a Creativo antes
			if( Std.isOfType(w, Ui.Selector) && cast(w, Ui.Selector).title == Lang.t("mode") ) {
				var m : Ui.Selector = cast w;
				m.index = 1;
				m.onChange(1);
			}
			if( Std.isOfType(w, Ui.Selector) && cast(w, Ui.Selector).title == Lang.t("biome") ) biome = cast w;
			else if( w.label.text == Lang.t("create") ) create = w;
		}
		// la semilla se elige en Personalizar (askCustom): aqui se deja como si se hubiera aceptado alli
		app.nSeed = args[0];
		app.refreshCustom();
		// un clic del raton en la fila del bioma a la altura x (h2d.Interactive.onClick con relX)
		function click( x : Float ) {
			app.current.setFocus(app.current.widgets.indexOf(biome));
			biome.inter.onClick(new hxd.Event(ERelease, x, biome.h * 0.5));
		}
		var v = biome.value;
		for( act in args.slice(1) ) {
			var before = biome.choices[biome.index];
			switch( act ) {
			case "izq": biome.onLeft();
			case "der": biome.onRight();
			case "ok": biome.activate();
			case "clic<": click(v.x + 6);
			case "clic>": click(v.x + v.textWidth * v.scaleX - 6);
			case "clicfila": click(40);
			default: Sys.println("newgame: accion desconocida " + act);
			}
			Sys.println("newgame " + act + ": " + before + " -> " + biome.choices[biome.index]);
		}
		Sys.println("formulario: bioma " + biome.choices[biome.index] + " (" + biome.index + "), semilla " + app.nSeed);
		create.activate();
		Sys.println("partida creada: " + app.loadInfo.name + " bioma " + app.loadInfo.biome + " semilla " + app.loadInfo.seed);
	}

	static function r3( v : Float ) return Math.round(v * 1000) / 1000;

	/**
	 * Orden fadelog, en cada imagen: opacidad y color del fundido tal como los pinta el HUD (GalaxyApp.hurtRect). Una subida
	 * es un destello que empieza: la opacidad sube 0.1 sobre la mas baja desde la subida anterior, o el color cambia a la
	 * vista (0.1 en un canal de la pantalla). Ademas se apunta cada imagen en que la opacidad sube algo o el color cambia:
	 * entre dos de ellas el fundido solo baja o se queda, asi que la pantalla no puede destellar mas veces que esas.
	 */
	function logFade( app : GalaxyApp, g : GameView ) {
		var L = fadeLog;
		var r = @:privateAccess app.hurtRect;
		var a = r.visible ? r.alpha : 0.;
		var c = r.color;
		var col = a > 0 ? (Math.round(c.r * 255) << 16) | (Math.round(c.g * 255) << 8) | Math.round(c.b * 255) : 0;
		L.frames++;
		if( a < L.low ) L.low = a;
		inline function ch( v : Int, s : Int ) return ((v >> s) & 0xFF) / 255;
		var dc = 0.;
		if( a > 0 && L.a > 0 )
			for( s in [0, 8, 16] ) dc = Math.max(dc, Math.abs(ch(col, s) - ch(L.riseCol, s)) * Math.min(a, L.a));
		var rise = a - L.low >= 0.1 || dc >= 0.1;
		if( rise ) {
			L.rises.push(g.playSeconds);
			L.low = a;
			L.riseCol = col;
		}
		var step = a > L.a + 0.001 || (a > 0 && L.a > 0 && col != L.col);
		if( step ) L.steps.push(g.playSeconds);
		if( a > L.max ) L.max = a;
		if( a > 0 || L.a > 0 )
			Sys.println("fundido img " + L.frames + " t=" + r3(g.playSeconds - L.t0) + " opacidad " + r3(a) + " color " + StringTools.hex(col, 6)
				+ (rise ? "  SUBE" : step ? "  (sube algo)" : ""));
		L.a = a;
		L.col = col;
	}

	/** fadelog off: subidas en total y como mucho en un segundo cualquiera */
	function fadeSummary( g : GameView ) {
		var L = fadeLog;
		function perSecond( ts : Array<Float> ) {
			var best = 0, j = 0;
			for( i in 0...ts.length ) {
				while( ts[i] - ts[j] > 1 ) j++;
				if( i - j + 1 > best ) best = i - j + 1;
			}
			return best;
		}
		var secs = g.playSeconds - L.t0;
		Sys.println("fadelog: " + L.frames + " imagenes en " + r3(secs) + " s (" + Math.round(L.frames / secs) + " por segundo), opacidad maxima " + r3(L.max));
		Sys.println("fadelog: destellos (sube 0.1 o cambia de color) " + L.rises.length + ", como mucho " + perSecond(L.rises) + " en un segundo (WCAG 2.3.1: 3)");
		Sys.println("fadelog: imagenes en que sube algo o cambia de color " + L.steps.length + ", como mucho " + perSecond(L.steps) + " en un segundo");
		Sys.println("fadelog: destellos a los " + [for( t in L.rises ) r3(t - L.t0)].join(" ") + " s");
	}

	/**
	 * Multijugador (anadido del port): mp host PUERTO [adventure] (hospeda en 127.0.0.1 con sus archivos en la carpeta de datos,
	 * mp_serveur; adventure: como una partida de aventura compartida, sin creativo ni licencias sin limite),
	 * mp join PUERTO [contrasena], mp say TEXTO, mp chat TEXTO (lo escrito en la linea del chat y Intro: tambien las ordenes, /join
	 * pseudo, /seed...), mp pm ID TEXTO, mp admin OP ID [ARG], mp mode 0|1, mp leave; accesos de tu planeta
	 * PID: mp invite PID ID (dar acceso al jugador ID), mp servervisit PID 0|1 (visita de todo el servidor), mp accessopen (la
	 * pantalla Acceso al planeta del ordenador de a bordo, del planeta en el que estas); mp adminopen PANTALLA (Administracion:
	 * adminrights, adminstats, adminhistory, pidiendo lo suyo al servidor; Rejoindre con rowact N goto y button 1), mp hide 1|0
	 * (invisible para los demas; con la paleta abierta, hidebutton pulsa su boton), mp giftsend (Envoyer en la pantalla de un
	 * regalo, abierta con rowact N gift y llenada con slots drag 1:I 0:J; luego button 0), mp creative CASILLA Bloque N (CCreative
	 * a mano, como un cliente trucado), mp serverinv ID (anfitrion: inventario y modo del jugador ID en su servidor), mp
	 * servermap ID, serverlife ID y servertuto ID (anfitrion: el mapa de estrellas, la vida y el paso del tutorial del jugador ID en
	 * su servidor), mp serverplace ID (anfitrion: el sitio del jugador ID en su partida del servidor, dentro de la nodriza tambien,
	 * y si esta escrito en su base), mp servership ID (anfitrion: celdas del plano de la nave del jugador ID en su servidor; print shipsig, lo de este
	 * juego), mp lag MS (anfitrion: cada mensaje con su servidor tarda MS en cada sentido, como un servidor de verdad)
	 */
	function mpCommand( a : Array<String>, app : GalaxyApp ) {
		var rest = a.slice(2).join(" ");
		switch( a[1] ) {
		case "host":
			var m = MultiSession.host(Settings.dir() + "/mp_serveur", Std.parseInt(a[2]), "127.0.0.1", null, a.length > 3 && a[3] == "adventure");
			m.autoNewGame = false;
			app.startMulti(m);
		case "join":
			var m = MultiSession.join("127.0.0.1", Std.parseInt(a[2]), a.length > 3 ? a[3] : "", null, 0);
			m.autoNewGame = false;
			// el servidor al que se ha entrado, como desde la lista (joinServer): Se reconnecter tras salir por inactividad vuelve a el
			@:privateAccess app.joining = { name : "127.0.0.1", host : "127.0.0.1", port : Std.parseInt(a[2]) };
			app.startMulti(m);
		case "jointuto":
			// mp jointuto PUERTO: como join, pero un jugador nuevo empieza con el tutorial
			var m = MultiSession.join("127.0.0.1", Std.parseInt(a[2]), "", null, 1);
			m.autoNewGame = true;
			app.startMulti(m);
		case "joinat":
			// mp joinat HOST PUERTO: un servidor de otro equipo o sistema (pruebas entre Windows, Linux y macOS)
			var m = MultiSession.join(a[2], Std.parseInt(a[3]), "", null, 0);
			m.autoNewGame = false;
			app.startMulti(m);
		case "say":
			app.mp.say(unescape(rest));
		case "chat":
			var c = @:privateAccess app.chatBox;
			if( c != null ) c.submit(unescape(rest));
		case "pm":
			app.mp.say(a.slice(3).join(" "), CPrivate, Std.parseInt(a[2]));
		case "admin":
			app.mp.client.send(CAdmin(Std.parseInt(a[2]), Std.parseInt(a[3]), a.length > 4 ? a[4] : ""));
		case "servervisit":
			app.mp.client.send(CAccess(Std.parseInt(a[2]), a[3] == "1"));
		case "invite":
			app.mp.client.send(CInvite(Std.parseInt(a[2]), Std.parseInt(a[3])));
		case "accessopen":
			@:privateAccess app.openPlanetAccess();
		case "give":
			// mp give ID Bloque [n]: solo el anfitrion, directo a su servidor (el inventario es del servidor)
			var s = app.mp.server == null ? null : app.mp.server.sessionById(Std.parseInt(a[2]));
			if( s == null ) Sys.println("mp give: no hospeda o no hay jugador " + a[2]);
			else app.mp.server.worlds.items.devGive(s, bk(a[3]), a.length > 4 ? Std.parseInt(a[4]) : 50);
		case "loose":
			// mp loose ID Bloque N: solo el anfitrion, su servidor suelta N sueltos de uno a los pies del jugador ID, como al romper
			// grandes cristales de hexalita (25 cada uno). Un monton igual sea cual sea el terreno (port/dev/mp_recogida_monton_*)
			var s = app.mp.server == null ? null : app.mp.server.sessionById(Std.parseInt(a[2]));
			if( s == null || s.instance == null || s.pos == null ) Sys.println("mp loose: no hospeda o el jugador " + a[2] + " no esta en un planeta");
			else for( i in 0...Std.parseInt(a[4]) ) app.mp.server.worlds.items.spawn(s.instance, s.pos.x, s.pos.y, s.pos.z + 0.5, bk(a[3]));
		case "landforeign":
			app.devLandForeign();
		case "adminopen":
			// mp adminopen PANTALLA: una pantalla de la Administracion pidiendo lo suyo al servidor (adminrights, adminstats...)
			@:privateAccess app.openAdmin(a[2]);
		case "fakecontracts":
			// mp fakecontracts ID N: el servidor del anfitrion le pone al jugador ID N contratos en curso del periodo actual y se los
			// manda, como uno roto u hostil (si caben en un SPatch, Msg.PATCH_MAX; si no, solo en su partida: llegan al volver a entrar)
			var s = app.mp.server == null ? null : app.mp.server.sessionById(Std.parseInt(a[2]));
			if( s == null ) Sys.println("mp fakecontracts: no hospeda o no hay jugador " + a[2]);
			else {
				var slot = Contracts.slot();
				s.record.contracts = { slot : slot, done : [], abandoned : [],
					active : [for( i in 0...Std.parseInt(a[3]) ) { block : "BRock", n : 50, reward : 20, given : 1, slot : slot, index : i % 3 }] };
				var json = haxe.Json.stringify(s.record.contracts);
				if( json.length <= Msg.PATCH_MAX ) s.send(SPatch("contracts", json));
				Sys.println("mp fakecontracts: " + s.record.contracts.active.length + " en curso" + (json.length <= Msg.PATCH_MAX ? ", mandados" : ", solo en la partida"));
			}
		case "fakeplayers":
			// mp fakeplayers N: N jugadores inventados en la lista del cliente (Tab, Acceso...) para probar listas largas; ya no se
			// quitan hasta salir de la sesion (solo los ve este cliente)
			for( i in 0...Std.parseInt(a[2]) ) app.mp.players.set(9000 + i, { id : 9000 + i, name : "Jugador" + (i + 1), role : 0, grants : 0, bonus : 0, place : "" });
		case "chatfill":
			// mp chatfill N: N lineas locales en el chat (el servidor no deja mandar tantas seguidas) para probar el historial
			for( i in 0...Std.parseInt(a[2]) ) @:privateAccess app.chatBox.local("Linea " + (i + 1) + " del historial");
		case "fakestats":
			// mp fakestats: Statistiques con lo que puede mandar el servidor de mas largo (diez mejores jugadores de pseudo largo, un
			// tipo de planeta de cada, cifras grandes), sin pedirlo
			var l : Array<Msg.NetStat> = [];
			for( k in ["players.total", "players.online", "players.today", "players.peak", "players.play", "planets", "comets", "anoms.generated",
				"anoms.counted", "anoms.found", "anoms.entries", "anoms.types", "place", "break", "walk", "ship", "buy", "sell", "spent", "earned"] )
				l.push({ k : k, v : 1234567 });
			l.push({ k : "players.avg7", v : 123.4 });
			l.push({ k : "players.avg30", v : 123.4 });
			l.push({ k : "since", v : 1.7e9 });
			for( d in 1...8 ) l.push({ k : "day:2026-12-" + StringTools.lpad("" + d, "0", 2), v : 12345 });
			for( b in ["BIAutumn", "BIWinterPeaks", "BIMars", "BIMoon", "BIAcidForest", "BICometCinder"] ) l.push({ k : "biome:" + b, v : 12345 });
			for( i in 0...5 ) l.push({ k : "top.play:MaximilienWWGalactique4" + i, v : 9876543 });
			for( i in 0...5 ) l.push({ k : "top.finds:MaximilienWWGalactique4" + i, v : 12345 });
			app.mp.adminStats = l;
			@:privateAccess app.openAdmin("adminstats", false);
		case "mode":
			app.mp.client.send(CSetMode(a[2] == "1"));
		case "creative":
			// mp creative CASILLA Bloque N: pedir al servidor lo que pide la paleta creativa (CCreative), sin pasar por el juego (como
			// un cliente trucado); el servidor solo lo hace a quien esta en creativo
			app.mp.client.send(CCreative(0, Std.parseInt(a[2]), bk(a[3]).index, Std.parseInt(a[4])));
		case "servership":
			// mp servership ID: solo el anfitrion, el plano de la nave del jugador ID como lo tiene su servidor (celdas)
			var s = app.mp.server == null ? null : app.mp.server.sessionById(Std.parseInt(a[2]));
			if( s == null ) Sys.println("mp servership: no hospeda o no hay jugador " + a[2]);
			else Sys.println("servidor, nave del jugador " + a[2] + ": " + ShipData.load(ShipData.current(s.record)).cells.length + " celdas");
		case "serverinv":
			// mp serverinv ID: solo el anfitrion, el inventario y el modo del jugador ID como los tiene su servidor
			var s = app.mp.server == null ? null : app.mp.server.sessionById(Std.parseInt(a[2]));
			if( s == null ) Sys.println("mp serverinv: no hospeda o no hay jugador " + a[2]);
			else Sys.println("servidor, jugador " + a[2] + ": " + (s.creative ? "creativo" : "supervivencia") + " inv: "
				+ [for( x in s.record.inv.t ) x == null ? "-" : Block.all[x.k].k + "x" + x.n].join(" ") + " creditos: " + s.record.credits);
		case "servermap":
			// mp servermap ID: solo el anfitrion, el mapa de estrellas del jugador ID como lo tiene su servidor (CMap) y si esta escrito en
			// su base (sin escribir: aun en ServerWorlds.lazyRecord)
			var s = app.mp.server == null ? null : app.mp.server.sessionById(Std.parseInt(a[2]));
			if( s == null || s.record == null || s.record.uni == null ) Sys.println("mp servermap: no hospeda o no hay jugador " + a[2]);
			else {
				var u = s.record.uni;
				var lazy = @:privateAccess app.mp.server.worlds.lazyRecords.exists(s.uid);
				Sys.println("servidor, mapa del jugador " + a[2] + ": pos " + u.pos + (u.ship != null ? " nave " + Std.int(u.ship.x) + "," + Std.int(u.ship.y)
					+ (u.ship.sys != null ? " en el sistema " + u.ship.sys : "") : " sin nave") + (u.robot != null ? " robot " + Std.int(u.robot.x) + ","
					+ Std.int(u.robot.y) : " sin robot") + " recorrido " + Std.int(u.traveled == null ? 0 : u.traveled) + (lazy ? " (sin escribir)" : ""));
			}
		case "serverlife":
			// mp serverlife ID: solo el anfitrion, la vida del jugador ID como la tiene su servidor (CLife) y si esta escrita en su base
			var s = app.mp.server == null ? null : app.mp.server.sessionById(Std.parseInt(a[2]));
			if( s == null || s.record == null ) Sys.println("mp serverlife: no hospeda o no hay jugador " + a[2]);
			else Sys.println("servidor, vida del jugador " + a[2] + ": " + s.record.life
				+ (@:privateAccess app.mp.server.worlds.lazyRecords.exists(s.uid) ? " (sin escribir)" : ""));
		case "serverplace":
			// mp serverplace ID: solo el anfitrion, el sitio del jugador ID en su partida como la tiene su servidor (ServerWorlds.keepPlace,
			// backAboard; en su nave: -1), donde esta (espacio, planeta, hangar o nodriza: CWhere), el sitio dentro de la nodriza (inMother,
			// CMap) y si falta escribirlo en su base (lazyRecord, o la partida marcada). Con "estado", su ultimo estado (CState): el sitio
			// que keepPlace pone en su partida cada vez que la escribe, al ir al hangar o a la nodriza y al salir
			var s = app.mp.server == null ? null : app.mp.server.sessionById(Std.parseInt(a[2]));
			if( s == null || s.record == null ) Sys.println("mp serverplace: no hospeda o no hay jugador " + a[2]);
			else {
				var r = s.record, m = r.inMother, q = s.pos;
				var where = s.clientPlace == WHangar ? "hangar" : s.clientPlace == WMother ? "nodriza" : r.uni != null && r.uni.space == true ? "espacio" : "planeta";
				var unsaved = @:privateAccess (app.mp.server.worlds.lazyRecords.exists(s.uid) || app.mp.server.worlds.dirtyRecords.exists(s.uid));
				Sys.println("servidor, sitio del jugador " + a[2] + ": " + where + " " + Math.round(r.px * 10) / 10 + "," + Math.round(r.py * 10) / 10 + ","
					+ Math.round(r.pz * 10) / 10 + (s.toShip ? " (volviendo a su nave)" : "")
					+ (q == null ? "" : " estado " + Math.round(q.x * 10) / 10 + "," + Math.round(q.y * 10) / 10 + "," + Math.round(q.z * 10) / 10)
					+ (m == null ? "" : " nodriza " + Math.round(m.x * 10) / 10 + "," + Math.round(m.y * 10) / 10 + "," + Math.round(m.z * 10) / 10)
					+ (unsaved ? " (sin escribir)" : ""));
			}
		case "servertuto":
			// mp servertuto ID: solo el anfitrion, el paso del tutorial del jugador ID como lo tiene su servidor (CTuto)
			var s = app.mp.server == null ? null : app.mp.server.sessionById(Std.parseInt(a[2]));
			if( s == null || s.record == null ) Sys.println("mp servertuto: no hospeda o no hay jugador " + a[2]);
			else Sys.println("servidor, tutorial del jugador " + a[2] + ": " + (s.record.tuto == null ? "no" : "paso " + s.record.tuto.step));
		case "sync":
			// mp sync ID: solo el anfitrion jugando con el jugador ID (el suyo, 1): el inventario (casillas y cargas) y los creditos del
			// juego son los de su servidor? "mp sync: coinciden" o "mp sync: NO coinciden" con los dos
			var s = app.mp.server == null ? null : app.mp.server.sessionById(Std.parseInt(a[2]));
			var g = @:privateAccess app.game;
			if( s == null || s.record == null || g == null ) Sys.println("mp sync: no hospeda, no hay jugador " + a[2] + " o no hay partida");
			else {
				function inv( i : Protocol.InventoryInfos, credits : Null<Int> ) {
					var ch = [for( c in i.charges ) if( c.n > 0 ) c.c + "x" + c.n];
					ch.sort(Reflect.compare);
					return [for( x in i.t ) x == null ? "-" : Block.all[x.k].k + "x" + x.n].join(" ") + " cargas " + ch.join(" ")
						+ " creditos " + (credits == null ? Market.START_CREDITS : credits);
				}
				var mine = inv(g.inv.inv, g.info.credits), theirs = inv(s.record.inv, s.record.credits);
				Sys.println(mine == theirs ? "mp sync: coinciden (" + mine + ")" : "mp sync: NO coinciden | juego " + mine + " | servidor " + theirs);
			}
		case "hide":
			// mp hide 1|0: invisible para los demas o no (CHide, sin la paleta)
			app.mp.client.send(CHide(a[2] == "1"));
		case "giftsend":
			// mp giftsend: Envoyer en la pantalla del regalo abierta (GiftScreen; despues button 0 = Oui en la confirmacion)
			var gs = Std.downcast(@:privateAccess app.current, GiftScreen);
			if( gs == null ) Sys.println("mp giftsend: la pantalla del regalo no esta abierta");
			else gs.onSend();
		case "lag":
			// mp lag MS: retraso de cada mensaje entre el juego del anfitrion y su servidor (LocalTransport), en los dos sentidos: una
			// ida y vuelta como la de un servidor de verdad (2 x MS)
			Transport.LocalTransport.lag = f(a[2]);
		case "leave":
			app.mp.close();
		default:
			Sys.println("mp desconocido: " + a[1]);
		}
	}

	/** lo desplazada que esta cada zona (KubScroll) de una pestana de la Base de datos ESCorp, en el orden del arbol */
	static function kubScrolls( o : h2d.Object ) : Array<Int> {
		var out = [];
		for( c in o ) {
			if( Std.isOfType(c, KubScroll) ) out.push(Std.int(cast(c, KubScroll).top));
			out = out.concat(kubScrolls(c));
		}
		return out;
	}

	/** el tipo de una malla del planeta por su material, para print meshstats y meshhide: opaco, hojas-7(back), hojas-1(2 caras) o alpha(...) */
	static function meshKind( m : h3d.scene.Mesh ) : String {
		var mt = m.material, ps = mt.mainPass;
		if( mt.textureShader != null && mt.textureShader.killAlpha ) return ps.culling == Back ? "hojas-7(back)" : "hojas-1(2 caras)";
		return ps.name == "alpha" ? "alpha(" + mt.blendMode + ",layer" + ps.layer + ")" : "opaco";
	}

	function print( a : Array<String>, g : GameView, app : GalaxyApp ) {
		if( a[1] == "mploots" ) {
			// el anfitrion: los sueltos de su servidor (id bloque x n en x,y,z; espera; contenedor)
			if( app.mp == null || app.mp.server == null ) Sys.println("mploots: no hospeda");
			else for( inst in @:privateAccess app.mp.server.worlds.instances ) {
				var l = [for( d in inst.items.drops ) d.id + " " + d.b.k + "x" + d.n + " @" + r3(d.x) + "," + r3(d.y) + "," + r3(d.z) + (d.delay > 0 ? " espera " + r3(d.delay) : "") + (d.loot != null ? " contenedor" : "")];
				l.sort(Reflect.compare);
				Sys.println("mploots " + inst.key + ": " + l.length + (l.length > 0 ? " " + l.join(" | ") : ""));
			}
			return;
		}
		if( a[1] == "mpworld" ) {
			// el anfitrion: los planetas cargados en su servidor y su suma (la misma que print cellhash si el terreno coincide)
			if( app.mp == null || app.mp.server == null ) Sys.println("mpworld: no hospeda");
			else for( inst in @:privateAccess app.mp.server.worlds.instances ) Sys.println("mpworld " + inst.key + " " + (inst.ready() ? inst.world.cellHash() : "generando") + " jugadores " + inst.players.length);
			return;
		}
		if( a[1] == "remotes" ) {
			Sys.println(g == null || g.net == null ? "remotos: sin partida multijugador" : g.net.devInfo());
			return;
		}
		if( a[1] == "join" ) {
			// Rejoindre: derechos en el planeta (Msg.Rights), donde sale la nave al despegar (uni.pos) y el planeta de la partida
			var info = app.curInfo(), u = info == null ? null : info.uni;
			Sys.println("rejoindre: derechos " + @:privateAccess app.mpRights + " pos " + (u == null ? "-" : "" + u.pos) + " planeta "
				+ (u == null ? "-" : "" + u.planetId) + " espacio " + (u == null ? "-" : "" + u.space));
			// en el planeta: donde estoy (a pie o en mi nave) y a cuanto esta el jugador mas cercano (SJoinSpot: a unos 2 bloques)
			if( g != null && g.net != null ) {
				var s = g.world.size, best = "ninguno";
				inline function wd( v : Float ) { v %= s; return v > s * 0.5 ? v - s : v < -s * 0.5 ? v + s : v; }
				var bd = 1e9;
				for( r in @:privateAccess g.net.remotes.remotes ) {
					var t = r.target;
					var rx = t != null ? t.x : r.x, ry = t != null ? t.y : r.y, rz = t != null ? t.z : r.z;
					var dx = wd(rx - g.px), dy = wd(ry - g.py), d = Math.sqrt(dx * dx + dy * dy);
					if( d < bd ) {
						bd = d;
						best = r.name + " a " + Math.round(d * 10) / 10 + " bloques, altura " + Math.round((rz - g.pz) * 10) / 10
							+ ", de frente " + Math.round((Math.cos(g.yaw) * dx + Math.sin(g.yaw) * dy) / Math.max(0.001, d) * 100) / 100;
					}
				}
				var feet = g.world.block(Math.floor(g.px), Math.floor(g.py), Std.int(g.pz + 0.1));
				Sys.println("rejoindre: yo " + Math.round(g.px * 10) / 10 + "," + Math.round(g.py * 10) / 10 + "," + Math.round(g.pz * 10) / 10
					+ (g.pz >= World.SHIP_Z - 1 ? " en mi nave" : " a pie" + (feet != null && feet.hasFlag(BFLiquid) ? " en el agua" : ""))
					+ " | mas cerca: " + best);
			}
			return;
		}
		if( a[1] == "gifts" ) {
			// regalos que me esperan (SGifts) y, si esta abierta, la pantalla para mandar uno
			var gs = Std.downcast(@:privateAccess app.current, GiftScreen);
			Sys.println(app.mp == null ? "regalos: sin multijugador" : "regalos: " + app.mp.gifts.length + " " + [for( g in app.mp.gifts ) "#" + g.id + " de " + g.from + " ["
				+ [for( x in g.items ) x == null ? "-" : EditorKubes.label(Block.all[x.k]) + "x" + x.n].join(" ") + "]"].join(", ")
				+ (gs == null ? "" : " | pantalla: " + gs.devInfo()) + " | aviso: " + app.giftNotify.devInfo());
			return;
		}
		if( a[1] == "players" ) {
			// la lista de jugadores (Tab) tal como se ve: donde esta cada uno, y el codigo que manda el servidor
			Sys.println(app.mp == null ? "jugadores: sin multijugador" : "jugadores: " + [for( p in app.mp.players ) p.name + " = "
				+ ChatBox.PlayerList.placeName(p.place) + " [" + p.place + "]"].join(", "));
			return;
		}
		if( a[1] == "mp" ) {
			// y si el juego tiene el raton (sin cursor): al acabar la sesion en plena partida tiene que soltarlo
			Sys.println((app.mp == null ? "mp ninguno" : app.mp.devInfo()) + " raton=" + (@:privateAccess app.captured ? "capturado" : "libre"));
			return;
		}
		if( a[1] == "cellhash" && g != null ) {
			// multijugador: la misma suma que da el servidor (server.hl --gen SEMILLA BIOMA TAMANO) para el terreno generado
			Sys.println("cellhash " + g.world.seed + " " + g.world.biomeName + " " + (g.world.size >> 7) + ": " + g.world.cellHash());
			return;
		}
		if( a[1] == "overlay" ) {
			// lo que se ve encima del juego en multijugador: el chat y los nombres de los demas (no con una pantalla encima, menuOpen)
			var c = @:privateAccess app.chatBox;
			var names = g == null || g.net == null ? null : @:privateAccess g.net.remotes.s2d;
			// escribiendo: si la linea de escribir esta abierta y su canal; abrible: T o Intro lo abririan ahora (GalaxyApp.chatCanOpen)
			Sys.println("encima: menu=" + (@:privateAccess app.menuOpen() ? 1 : 0) + " chat=" + (c == null ? "-" : c.visible ? "1" : "0")
				+ " nombres=" + (names == null ? "-" : names.visible ? "1" : "0")
				+ (c == null ? "" : " escribiendo=" + (c.typing ? "1 " + @:privateAccess c.chanText.text : "0") + " abrible=" + (@:privateAccess app.chatCanOpen() ? 1 : 0)));
			return;
		}
		if( a[1] == "screen" ) {
			Sys.println("pantalla " + @:privateAccess app.currentName);
			return;
		}
		if( a[1] == "menu" ) {
			Sys.println(app.devMenuInfo());
			return;
		}
		if( a[1] == "gpu" ) {
			// texturas y buffers vivos en la tarjeta grafica (h3d MemoryManager), tambien en el mapa y en el menu: para ver fugas
			var s = h3d.Engine.getCurrent().mem.stats();
			Sys.println("gpu: texturas " + s.textureCount + " (" + Std.int(s.textureMemory / 1024) + " KB) buffers " + s.bufferCount + " (" + Std.int(s.bufferMemory / 1024) + " KB)");
			return;
		}
		if( a[1] == "waves" ) {
			// olas del agua del planeta a la vista (el de la partida o el del fondo del menu): tiempo y amplitud
			var w = g != null ? g.world : @:privateAccess (app.bgIndex < app.bgWorlds.length ? app.bgWorlds[app.bgIndex] : null);
			Sys.println(w == null || w.wave == null ? "olas: ninguna" : "olas " + w.biomeName + ": tiempo " + Math.round(w.wave.time * 100) / 100 + " amplitud " + w.wave.amp);
			return;
		}
		if( a[1] == "saves" ) {
			Sys.println(app.devSavesInfo());
			return;
		}
		if( a[1] == "icons" ) {
			Sys.println(IconMesh.Icons.devInfo());
			return;
		}
		if( a[1] == "unknown" ) {
			Sys.println(unknownInfo());
			return;
		}
		if( a[1] == "mouse" ) {
			var win = hxd.Window.getInstance(), gx = 0, gy = 0;
			// sdl.Sdl solo existe en el build SDL: en el de DirectX (game_dx.hxml) no compilaba; alli el cursor del sistema sale 0,0
			#if hlsdl sdl.Sdl.getGlobalMouseState(gx, gy); #end
			Sys.println("raton: ventana " + win.mouseX + "," + win.mouseY + " de " + win.width + "x" + win.height
				+ " | zona " + Std.int(app.s2d.mouseX) + "," + Std.int(app.s2d.mouseY) + " | sistema " + gx + "," + gy);
			return;
		}
		if( a[1] == "kube" ) {
			var k = Std.downcast(@:privateAccess app.current, KubeEditor);
			Sys.println(k == null ? "kube: el editor de kubes no esta abierto" : k.devInfo());
			return;
		}
		if( a[1] == "kubeshapes" ) {
			// bloques de la lista del editor de kubes que, cargados en el (KubeData.fromBlock), no dan la misma malla que en el juego:
			// los vertices de IconMesh.polygon del bloque y del de la vista previa, al pixel (1/32) por las cajas redondeadas
			function shape( b : Block ) : String {
				var p = IconMesh.polygon(b, true);
				if( p == null ) return "-";
				var l = [for( v in p.points ) [v.x, v.y, v.z].map(c -> "" + Math.round(c * 32)).join(",")];
				p.dispose();
				l.sort(Reflect.compare);
				var u = [];
				for( s in l ) if( u.length == 0 || u[u.length - 1] != s ) u.push(s);
				return u.join(" ");
			}
			var n = 0, bad = [];
			for( b in Block.all ) {
				if( !@:privateAccess KubeEditor.listed(b) ) continue;
				n++;
				var k = KubeData.fromBlock(b);
				if( shape(b) != shape(k.previewBlock()) ) bad.push(Type.enumConstructor(b.k) + "(" + k.shape.id + ")");
			}
			Sys.println("kubeshapes: " + n + " bloques, " + bad.length + " con otra forma en el editor" + (bad.length == 0 ? "" : ": " + bad.join(" ")));
			return;
		}
		if( a[1] == "shots" ) {
			// capturas de F2: tamano del PNG, si es el de la ventana y si es opaca
			var dir = Settings.dir() + "/screenshots";
			var files = sys.FileSystem.exists(dir) ? sys.FileSystem.readDirectory(dir) : [];
			files.sort(Reflect.compare);
			var eng = h3d.Engine.getCurrent();
			Sys.println("capturas F2: " + files.length + " (ventana " + eng.width + "x" + eng.height + ")");
			for( f in files ) {
				var d = new format.png.Reader(new haxe.io.BytesInput(sys.io.File.getBytes(dir + "/" + f))).read();
				var hd = format.png.Tools.getHeader(d);
				var px = format.png.Tools.extract32(d);
				var opaque = true;
				for( i in 0...hd.width * hd.height )
					if( px.get(i * 4 + 3) != 0xFF ) {
						opaque = false;
						break;
					}
				Sys.println("  " + f + " " + hd.width + "x" + hd.height + (hd.width == eng.width && hd.height == eng.height ? " = ventana" : " DISTINTO DE LA VENTANA") + (opaque ? ", opaca" : ", CON TRANSPARENCIA"));
			}
			return;
		}
		if( a[1] == "tuto" ) {
			// paso, bloques del tutorial, objetivos marcados y texto (tambien en el mapa)
			var info = app.curInfo(), t = @:privateAccess app.tutorial;
			var sp = info.tuto == null || info.tuto.spots == null ? [] : info.tuto.spots;
			var spots = [for( i in 0...Std.int(sp.length / 4) ) Block.all[sp[i * 4 + 3]].k + "@" + sp[i * 4] + "," + sp[i * 4 + 1] + "," + sp[i * 4 + 2]
				+ (g != null && g.world.block(sp[i * 4], sp[i * 4 + 1], sp[i * 4 + 2]) == Block.all[sp[i * 4 + 3]] ? "" : "(recogido)")];
			Sys.println("tuto: " + (info.tuto == null ? "no" : "paso " + info.tuto.step) + " objetivos " + [for( o in t.targets(g) ) o.x + "," + o.y + "," + o.z].join(" ")
				+ "\n  bloques: " + spots.join(" ") + "\n  cargas: " + [for( c in (g != null ? g.inv.inv : info.inv).charges )Type.createEnumIndex(ChargeKind, c.c) + "x" + c.n].join(" ")
				+ "\n  texto: " + t.text(info, g));
			return;
		}
		if( a[1] == "toast" ) {
			// el aviso, su linea de arriba y cuantos botones o controles tapa (GalaxyApp.placeToast: 0)
			var t = @:privateAccess app.toast;
			var h = t.textHeight * t.scaleY, tw = t.textWidth * t.scaleX;
			var over = !t.visible ? 0 : Lambda.count(@:privateAccess app.toastObstacles(640 - tw * 0.5, 640 + tw * 0.5), b -> t.y < b.yMax && t.y + h > b.yMin);
			Sys.println("aviso: " + (t.visible ? t.text + " y=" + Math.round(t.y) + " tapa " + over : "-"));
			return;
		}
		if( a[1] == "chat" ) {
			// las lineas del chat multijugador que se ven (ChatBox), de la mas vieja a la mas nueva; las que esconde Opciones > Chat no
			var c = @:privateAccess app.chatBox;
			var hid = c == null ? 0 : @:privateAccess c.lines.length - c.visibleLines().length;
			Sys.println("chat: " + (c == null ? "-" : [for( t in c.visibleLines() ) t.text].join(" | ")) + (hid > 0 ? " (" + hid + " escondidas)" : ""));
			return;
		}
		if( a[1] == "chatopt" ) {
			Sys.println("chatopt: mydeath=" + (Settings.chatMyDeath ? 1 : 0) + " deaths=" + (Settings.chatDeaths ? 1 : 0) + " joins=" + (Settings.chatJoins ? 1 : 0)
				+ " planet=" + (Settings.chatPlanet ? 1 : 0));
			return;
		}
		if( a[1] == "licenses" ) {
			// licencias de la ESCorp (Licenses): con licencia, principal, abandonados, sistemas desaparecidos, cambios y espera, creditos
			var info = app.curInfo(), u = info.uni;
			if( u == null ) {
				Sys.println("licencias: sin universo");
				return;
			}
			Sys.println("licencias: " + u.licenses + " de " + (Licenses.unlimited(info) ? "sin limite" : "" + Licenses.max(info)) + " principal " + u.main + " abandonados " + u.abandoned + " desaparecidos " + u.gone + " cambios " + u.mainChanges
				+ " precio " + Licenses.mainPrice(u) + " espera " + Std.int(Licenses.cooldown(u)) + " s creditos " + info.credits + " planeta " + u.planetId
				+ " pilotar " + (g == null ? "-" : "" + g.pilotLicensed()) + " boton=" + (@:privateAccess app.computerLicenses == null ? "-" : "" + @:privateAccess app.computerLicenses.enabled) + (app.explorer != null ? " sistemas " + [for( s in app.explorer.infos.systems ) s.id + "@" + s.x + "," + s.y].join(" ") : ""));
			return;
		}
		if( g == null ) {
			// en el mapa de estrellas
			var u = app.curInfo().uni;
			Sys.println("pos: espacio " + u.pos + (u.ship != null ? " nave " + Std.int(u.ship.x) + "," + Std.int(u.ship.y) + (u.ship.sys != null ? " en el sistema " + u.ship.sys : "") : "")
				+ (u.robot != null ? " robot " + Std.int(u.robot.x) + "," + Std.int(u.robot.y) : "") + " recorrido " + Std.int(u.traveled));
			return;
		}
		var w = g.world;
		switch( a[1] ) {
		case "names":
			// nombres de unos bloques en los tres idiomas ("all" = todos, con el indice y si se puede apuntar)
			var cur = Lang.cur;
			var all = a[2] == "all";
			for( k in (all ? [for( b in Block.all ) Type.enumConstructor(b.k)] : a.slice(2)) ) {
				var b = bk(k);
				var s = [];
				for( i in 0...3 ) { Lang.setCode(Lang.CODES[i]); s.push(b.getName()); }
				Sys.println((all ? b.index + " " : "") + k + (all && !b.hasProp(PCanPick) ? " (nopick)" : "") + ": " + s.join(" | "));
			}
			Lang.setCode(Lang.CODES[cur]);
		case "snd":
			// print snd NOMBRE: veces que ha sonado desde el ultimo print snd de ese sonido
			var n = Snd.played.get(a[2]);
			Snd.played.remove(a[2]);
			Sys.println("sonido " + a[2] + ": " + (n == null ? 0 : n));
		case "lightsum":
			// suma de la luz en un cubo (x y z radio): para comprobar que tras editar y deshacer queda igual
			var x = Std.parseInt(a[2]), y = Std.parseInt(a[3]), z = Std.parseInt(a[4]), r = Std.parseInt(a[5]);
			var s = 0, dark = 0;
			for( dz in -r...r + 1 ) for( dy in -r...r + 1 ) for( dx in -r...r + 1 ) {
				var v = @:privateAccess w.lightAt(x + dx, y + dy, z + dz);
				s += v;
				if( v == 0 && w.block(x + dx, y + dy, z + dz) == null ) dark++;
			}
			Sys.println("luz " + s + " huecos a oscuras " + dark);
		case "credits":
			Sys.println("creditos: " + g.info.credits);
		case "buoys":
			Sys.println("bouees: partida " + EscorpUpgrades.buoys(g.info) + " barra " + (@:privateAccess app.invBar == null ? "-" : "" + @:privateAccess app.invBar.devBuoys()));
		case "upgrades":
			// Mejoras ESCorp: hexalita y cada mejora: oculta, nivel o reserva, comprada (encendida o apagada), precio de la siguiente
			// compra (max = nada que comprar), si se puede comprar y el motivo si esta bloqueada; si se abren
			var ctx = @:privateAccess app.upgradeCtx();
			Sys.println("mejoras: hexalita " + EscorpUpgrades.hexalite(g.inv) + " | " + (EscorpUpgrades.ALL.length == 0 ? "ninguna"
				: [for( u in EscorpUpgrades.ALL ) {
					var p = EscorpUpgrades.price(g.info, u), why = EscorpUpgrades.blocked(g.info, u);
					u.id + (!EscorpUpgrades.shown(g.info, u, ctx) ? " OCULTA" : "") + " n=" + EscorpUpgrades.level(g.info, u.id)
						+ (EscorpUpgrades.has(g.info, u.id) ? (EscorpUpgrades.isOn(g.info, u.id) ? " ENCENDIDA" : " APAGADA") : "")
						+ " precio=" + (p < 0 ? "max" : "" + p) + (EscorpUpgrades.canBuy(g.info, g.inv, u, ctx) ? " se puede" : "")
						+ (why != null ? " bloqueada(" + why + ")" : "");
				}].join(", "))
				+ " | se abren " + Tutorial.upgradesAllowed(g.info) + " tuto=" + (g.info.tuto == null ? "-" : "" + g.info.tuto.step)
				+ " | keepMain " + g.info.keepMainPlanet + " principal " + (g.info.uni == null ? "-" : "" + g.info.uni.main)
				+ " | stockage " + StorageData.blockSlots(g.info) + " casillas, cargas " + StorageData.chargeMax(g.info).join("/")
				+ " | perder equipo " + DeathDrops.enabled(g.info));
		case "contracts":
			// periodo, tablero (bloque, cantidad, recompensa, lo que llevas, entregado, abandonado, en curso u oculto por los
			// contratos en curso), contratos en curso (bloque, dado / pedido, recompensa, periodo y linea de origen), tiempo hasta
			// el siguiente, creditos y, con el panel abierto, el boton elegido
			var board = Contracts.board(Contracts.slot()), offered = Contracts.offered(g.info);
			Sys.println("contratos: periodo " + Contracts.slot() + " | " + [for( i in 0...board.length ) {
				var c = board[i];
				i + " " + c.block.k + " x" + c.n + " +" + c.reward + " llevas " + Contracts.have(g.inv, c.block) + (Contracts.isDone(g.info, i) ? " ENTREGADO" : "")
					+ (Contracts.isAbandoned(g.info, i) ? " ABANDONADO" : "") + (Contracts.isActive(g.info, i) ? " EN CURSO" : offered.indexOf(i) < 0 ? " OCULTO" : "");
			}].join(" | ") + " | en curso: " + [for( ac in Contracts.active(g.info) ) ac.block + " " + ac.given + "/" + ac.n + " +" + ac.reward + " (periodo " + ac.slot + " linea " + ac.index + ")"].join(", ")
				+ " | quedan " + Std.int(Contracts.remaining()) + " s creditos=" + g.info.credits + " panel=" + (app.contracts == null ? "no" : "si foco " + app.contracts.devFocus() + (app.contracts.paused ? " (confirmando)" : ""))
				+ " boton=" + (@:privateAccess app.computerEscorp == null ? "-" : "" + @:privateAccess app.computerEscorp.enabled)
				+ " | especial " + Contracts.specialGiven(g.info) + "/" + Contracts.SPECIAL_N + (Contracts.specialDone(g.info) ? " CUMPLIDO" : "")
				+ " llevas " + Contracts.have(g.inv, Contracts.specialBlock()) + " conteneurs " + Contracts.have(g.inv, Contracts.specialReward())
				+ " tuto=" + (g.info.tuto == null ? "-" : "" + g.info.tuto.step) + " avisos=" + app.kubNotify.devInfo());
		case "kub":
			// Base de datos ESCorp: localizados, recuperados, nuevos, planetas y cometas explorados, recetas fabricadas, estadisticas
			// y, con el panel abierto, la pestana
			var info = app.curInfo(), k = Kubindex.ensure(info), d = KubData.get();
			Sys.println("kub: fichas " + d.entries.length + " vistos=" + k.seen.join(",") + " recuperados=" + k.got.join(",") + " nuevos=" + k.fresh.length
				+ " planetas=" + [for( p in k.planets ) p.id + ":" + p.b].join(",") + " cometas=" + [for( c in k.comets ) c.sys + "/" + c.slot + ":" + c.b].join(",")
				+ " recetas=" + [for( c in k.crafts ) c.id + "x" + c.n].join(",") + " stats=" + [for( s in k.stats ) s.k + ":" + s.p + "/" + s.b + (s.r == null ? "" : "/azar" + s.r)].join(",")
				+ " anomalias=" + k.anomalies.join(",") + " cerca=" + k.near.join(",") + (g == null ? "" : " (planeta: " + [for( an in g.world.anomalies() ) an.n + "@" + an.x + "," + an.y + "," + an.z].join(" ") + ")")
				+ " descubiertas=" + [for( r in Data.allCraft() ) if( Kubindex.recipeKnown(info, r) ) r].length + "/" + Data.allCraft().length
				+ " panel=" + (app.database == null ? "cerrado" : "pestana " + app.database.tab + " desplazado=" + kubScrolls(app.database.view).join("/"))
				+ " tuto=" + (info.tuto == null ? "-" : "" + info.tuto.step) + " avisos=" + app.kubNotify.devInfo());
		case "roll":
			// roll [N]: tira N veces (10000) cada receta al azar (Data.craftRoll) y dice cuantos de cada resultado han salido
			var n = a.length > 2 ? Std.parseInt(a[2]) : 10000;
			for( r in Data.CRAFT ) {
				if( r.random == null ) continue;
				var got = new Map<String, Int>();
				for( i in 0...n )
					for( o in Data.craftRoll(r) ) {
						var k = Std.string(o.b.k);
						got.set(k, (got.exists(k) ? got.get(k) : 0) + o.n);
					}
				Sys.println("roll receta " + r.id + " x" + n + ": " + [for( k in r.random ) Std.string(k) + "=" + (got.exists(Std.string(k)) ? got.get(Std.string(k)) : 0)].join(" "));
			}
		case "kubdesc":
			// kubdesc Bloque: la descripcion de su ficha que sale en el idioma del juego (con el que se busca si falta) y la de cada idioma
			var d = KubData.get(), e = d.entryOrCharge(bk(a[2]));
			Sys.println("kubdesc " + a[2] + " (" + Lang.code() + "): " + (d.description(e) == null ? "ninguna" : "'" + d.description(e) + "'")
				+ " | " + [for( l in Lang.CODES ) l + "=" + (d.descriptionIn(e, l) == null ? "-" : "" + d.descriptionIn(e, l).length)].join(" "));
		case "kuborder":
			// orden de la base de datos: las fichas, las de la categoria Fabricados y los resultados de las recetas
			var d = KubData.get();
			Sys.println("fichas: " + [for( e in d.sortEntries(d.entries.copy()) ) e.getName()].join(", "));
			Sys.println("fabricados: " + [for( e in d.sortEntries([for( e in d.entries ) if( d.has(e, CCraft) ) e], true) ) e.getName()].join(", "));
			Sys.println("recetas: " + [for( r in d.sortRecipes(Data.allCraft().copy()) ) Data.craftOut(r).getName()].join(", "));
		case "kubmakes":
			// kubmakes Bloque: las recetas que lo fabrican (id, esquema, cuantos da) en el orden de su ficha y en el de la pestana Recetas
			var d = KubData.get(), e = d.entryOf(bk(a[2]));
			var made = d.recipesMaking(e);
			inline function txt( l : Array<CraftRule> ) return [for( r in l ) r.id + " " + r.schema + " x" + r.count].join(" | ");
			Sys.println("ficha " + e.getName() + ": " + txt(made));
			Sys.println("pestana recetas: " + txt([for( r in d.sortRecipes(Data.allCraft().copy()) ) if( made.indexOf(r) >= 0 ) r]));
		case "paldup":
			// paleta creativa: cuantos bloques tiene, los que salen mas de una vez y donde estan las aguas
			Sys.println("paleta: " + (app.palette == null ? "cerrada" : app.palette.devRepeated()));
		case "kubdata":
			// fichas del Kubindex con sus sitios y categorias (para revisar kubindex.json)
			var d = KubData.get();
			for( e in d.entries )
				Sys.println(e.k + " '" + e.getName() + "' " + d.placeLines(app.curInfo(), e).join(" / ") + " drop=" + d.dropChance(e) + " hace=" + d.recipesMaking(e).length + " usa=" + d.recipesUsing(e).length);
		case "menu":
			// botones del menu abierto (etiqueta y y), de arriba abajo
			Sys.println("menu: " + (@:privateAccess app.current == null ? "cerrado" : [for( wd in @:privateAccess app.current.widgets ) @:privateAccess wd.label.text + "@" + Std.int(wd.y)].join(" | ")));
		case "edkubes":
			Sys.println(EditorKubes.devInfo());
		case "edsave":
			editorSave(app);
		case "palnames":
			// nombres de los bloques que deja la busqueda de la paleta
			Sys.println("paleta: " + (app.palette == null ? "cerrada" : app.palette.devNames()));
		case "palette":
			Sys.println("paleta: " + (app.palette == null ? "cerrada" : app.palette.devInfo()));
		case "invscreen":
			Sys.println("inventario: " + (app.invScreen == null ? "cerrado" : app.invScreen.devInfo()));
		case "time":
			Sys.println("tiempo: " + Std.int(g.playSeconds));
		case "life":
			// vida, tiempo de juego y ritmo desde el ultimo `print life` (vida por segundo)
			var t = g.playSeconds;
			var rate = lifeT < 0 || t <= lifeT ? "" : " ritmo " + Math.round((g.life - lifeV) / (t - lifeT) * 100) / 100 + "/s en " + Math.round((t - lifeT) * 10) / 10 + " s";
			Sys.println("vida " + Math.round(g.life * 100) / 100 + " t " + Math.round(t * 100) / 100 + rate + " z " + Math.round(g.pz * 100) / 100 + " suelo " + (g.standingBlock == null ? "-" : "" + g.standingBlock.k));
			lifeV = g.life;
			lifeT = t;
		case "sea":
			// nivel del mar, contador y agua del bioma en la capa de arriba, en la de encima y en la de debajo
			var wl = w.waterLevel(), cnt = [0, 0, 0];
			for( y in 0...w.size ) for( x in 0...w.size ) for( i in 0...3 )
				if( w.block(x, y, wl + 1 - i) == w.seaBlock ) cnt[i]++;
			Sys.println("mar: nivel " + wl + " (generador " + @:privateAccess w.gen.getWaterInfos().level + ") inundacion " + w.waterFlood + "/" + w.floodThreshold()
				+ " total " + w.waterTotal + " agua z" + (wl + 1) + "=" + cnt[0] + " z" + wl + "=" + cnt[1] + " z" + (wl - 1) + "=" + cnt[2]
				+ " trozos pendientes " + @:privateAccess w.seaChunks.length + (@:privateAccess w.seaJob != null ? " (luz a medias)" : ""));
		case "lightcheck":
			Sys.println("luz: " + w.debugLightCheck());
		case "prune":
			// poda de los cambios (World.prune): el suelo delante del jugador cambiado y vuelto a lo generado sale de editMap; el agua
			// del mar quitada y vuelta a poner se queda (initSea y la bajada del mar quitan capas generadas)
			inline function count() return [for( k in w.editMap.keys() ) if( k >= 0 ) k].length;
			inline function key( x : Int, y : Int, z : Int ) return ((x + y * w.size) << World.ZBITS) | z;
			var x = Math.floor(g.px) + 2, y = Math.floor(g.py);
			var z = w.topCollide(x, y) - 1, orig = w.block(x, y, z);
			var n0 = count();
			w.setBlock(x, y, z, Block.get(BLamp));
			var n1 = count();
			w.setBlock(x, y, z, orig);
			var out = "poda: suelo " + x + "," + y + "," + z + " (" + (orig == null ? "aire" : "" + orig.k) + ") cambios " + n0 + " -> " + n1 + " -> " + count()
				+ (w.editMap.exists(key(x, y, z)) ? " GUARDADA" : " podada");
			if( w.seaBlock == null ) out += " | sin mar";
			else {
				// la capa de arriba del mar (print sea: en z = nivel - 1)
				var wl = w.waterLevel() - 1, sx = -1, sy = -1;
				for( yy in 0...w.size ) {
					for( xx in 0...w.size ) if( w.block(xx, yy, wl) == w.seaBlock ) {
						sx = xx;
						sy = yy;
						break;
					}
					if( sx >= 0 ) break;
				}
				if( sx < 0 ) out += " | mar sin agua en z" + wl;
				else {
					w.setBlock(sx, sy, wl, Block.get(BRock));
					w.setWater(sx, sy, wl, w.seaBlock, 0);
					out += " | mar " + sx + "," + sy + "," + wl + (w.editMap.exists(key(sx, sy, wl)) ? " guardada" : " PODADA");
				}
			}
			Sys.println(out);
		case "shipsig":
			// la nave de a bordo como esta construida (bloques del mundo de la nave) y el plano de la partida (celdas)
			var plan = ShipData.load(ShipData.current(g.info)).cells.length;
			if( g.ship == null ) {
				Sys.println("shipsig: sin nave, plano " + plan + " celdas");
				return;
			}
			var sw = g.ship.world, n = 0;
			for( z in 0...WorldData.HEIGHT ) for( y in 0...sw.size ) for( x in 0...sw.size ) if( sw.block(x, y, z) != null ) n++;
			Sys.println("shipsig: a bordo " + n + " bloques, plano " + plan + " celdas");
		case "hangar":
			Sys.println("hangar: " + (g.hangar == null ? "no" : "valida=" + g.hangarValid + " error=" + g.hangar.error + " velocidad=" + g.hangar.speed) + " mensaje=" + g.message);
		case "wares":
			// "solo-compra": el robot lo compra pero no lo vende (Market.NOT_SOLD)
			for( m in Market.wares ) Sys.println("ware " + m.block.k + " " + m.base + (m.onSale ? "" : " solo-compra"));
		case "shelf":
			// lo que vende el robot, en el orden de su parte de la tienda
			Sys.println("shelf: " + [for( m in Market.shelf ) Std.string(m.block.k)].join(" "));
		case "inv":
			Sys.println("inv: " + [for( s in g.inv.inv.t ) s == null ? "-" : EditorKubes.label(Block.all[s.k]) + "x" + s.n].join(" ") + "  casilla=" + g.inv.blockIndex);
		case "helptext":
			// opcion de ayuda en pantalla, lo que dice settings.json y cuantas lineas tiene el texto de arriba a la izquierda
			var path = Settings.dir() + "/settings.json";
			var o : Dynamic = sys.FileSystem.exists(path) ? haxe.Json.parse(sys.io.File.getContent(path)) : null;
			var hud = @:privateAccess app.hud.text;
			Sys.println("helptext=" + (Settings.showHelp ? 1 : 0) + " settings.json=" + (o == null ? "no existe" : "helpText " + o.helpText + " showHelp " + o.showHelp)
				+ " hud=" + (hud == "" ? 0 : hud.split("
").length) + " lineas");
		case "wheelwrap":
			// opcion Rueda del raton en bucle y lo que dice settings.json (sin el campo: ajustes de una version anterior)
			var path = Settings.dir() + "/settings.json";
			var o : Dynamic = sys.FileSystem.exists(path) ? haxe.Json.parse(sys.io.File.getContent(path)) : null;
			Sys.println("wheelwrap=" + (Settings.wheelWrap ? 1 : 0) + " settings.json=" + (o == null ? "no existe" : o.wheelWrap == null ? "sin campo" : "" + o.wheelWrap));
		case "wheels":
			// ruedas recibidas desde el ultimo print wheels: de SDL, una por evento (con la rueda en decimales, 0 hasta que suman un paso)
			Sys.println("ruedas: " + wheelLog.length + " eventos: " + wheelLog.join(" "));
			wheelLog = [];
		case "pos":
			Sys.println("pos: " + g.px + "," + g.py + "," + g.pz + "  yaw=" + g.yaw + " pitch=" + g.pitch + "  suelo=" + (g.standingBlock == null ? "-" : "" + g.standingBlock.k));
		case "keys":
			// teclas de cada accion (Keys); ! = la usa tambien otra accion en el mismo sitio
			Sys.println("teclas: " + [for( x in Keys.ACTIONS ) x.id + "=" + [for( k in Keys.get(x.id) ) if( k != Keys.NONE ) Keys.name(k) + (Keys.conflicts(x.id, k).length > 0 ? "!" : "")].join("/")].join(" "));
		case "tutotext":
			// textos del tutorial (TutoText) tal como salen, con las teclas elegidas: print tutotext alu hangar
			for( k in a.slice(2) ) Sys.println("tuto " + k + ": " + TutoText.get(k));
		case "keyinfo":
			// linea de abajo de Configurar las teclas: ayuda, tecla esperada o conflicto
			var ks = Std.downcast(@:privateAccess app.current, KeysScreen);
			Sys.println("teclas info: " + (ks == null ? "cerrada" : @:privateAccess ks.info.text));
		case "hud":
			// texto de arriba a la izquierda (coordenadas y fps de la tecla F, ayuda en pantalla) en una linea
			var h = @:privateAccess app.hud;
			Sys.println("hud: " + h.text.split("\n").join(" | "));
			// donde acaba el texto a la derecha (ancho de lo que se ve, partido en lineas) y donde empiezan los avisos de arriba a la
			// derecha (KubNotify)
			Sys.println("hud: borde derecho " + Std.int(h.x + h.textWidth * h.scaleX) + ", avisos desde x=" + Std.int(app.kubNotify.leftX()) + " (" + app.kubNotify.devInfo() + ")");
		case "zones":
			for( i in 0...g.ship.crafts.length ) {
				var c = g.ship.crafts[i];
				Sys.println("zona " + i + " (local): x=" + c.x + ".." + (c.x + c.w - 1) + " y=" + c.y + ".." + (c.y + c.h - 1) + " z=" + c.z + " alto=" + c.zSize
					+ (c.out == null ? "" : "  ordenador=" + c.out.x + "," + c.out.y + "," + c.out.z) + "  receta=" + (c.curCraft == null ? "-" : "" + c.curCraft.out));
			}
			Sys.println("nave: entrada local de salida en planeta=" + g.ship.start.x + "," + g.ship.start.y + "," + g.ship.start.z + "  desplazamiento=" + w.shipDX + "," + w.shipDY);
		case "map":
			// corte horizontal de la nave a la altura local z (por defecto la del jugador): letra = inicial del bloque, '.' = aire, '@' = jugador
			var z = a.length > 2 ? Std.parseInt(a[2]) : Std.int(g.pz) - World.SHIP_Z;
			var ox = Std.int(g.px) - w.shipDX, oy = Std.int(g.py) - w.shipDY;
			Sys.println("corte local z=" + z + "  (x " + (ox - 12) + ".." + (ox + 12) + ", y hacia abajo " + (oy - 8) + ".." + (oy + 8) + ")");
			for( dy in -8...9 ) {
				var row = "";
				for( dx in -12...13 ) {
					var b = w.block(ox + dx + w.shipDX, oy + dy + w.shipDY, z + World.SHIP_Z);
					row += dx == 0 && dy == 0 ? "@" : (b == null ? "." : "" + ("" + b.k).charAt(1));
				}
				Sys.println(row);
			}
		case "cells":
			// bloques de la zona 0 del sintetizador (locales de la nave)
			var c = g.ship.crafts[0];
			var out = [];
			for( dx in 0...c.w ) for( dy in 0...c.h ) for( dz in 0...c.heights[dx][dy] ) {
				var b = w.block(c.x + dx + w.shipDX, c.y + dy + w.shipDY, c.z + dz + World.SHIP_Z);
				if( b != null ) out.push(b.k + "@" + (c.x + dx) + "," + (c.y + dy) + "," + (c.z + dz));
			}
			Sys.println("celdas de la zona: " + out.join("  ") + "   texto: " + c.curText);
		case "mode": Sys.println("modo: " + modeInfo(app, g));
		case "bars":
			// barras de vida y de oxigeno del casco (solo se ven si no estan llenas; en creativo, nunca la de vida)
			Sys.println("barras: vida " + (@:privateAccess app.lifeBar.visible ? "visible" : "oculta") + " oxigeno " + (@:privateAccess app.oxyBar.visible ? "visible" : "oculta"));
		case "hit": Sys.println(g.debugPick());
		case "charges":
			// contadores de cargas (cantidad / maximo), el aviso que hay junto a ellas (InvBar: lo recogido en el tutorial) y los de
			// arriba a la derecha (KubNotify: la carga que falta para minar)
			var bar = @:privateAccess app.invBar;
			Sys.println("cargas: " + [for( c in g.inv.inv.charges ) { var k = Type.createEnumIndex(ChargeKind, c.c); k + "x" + c.n + "/" + Data.getCharge(k).max; }].join(" ")
				+ " aviso=" + (bar == null ? "-" : bar.devNotice() == null ? "ninguno" : bar.devNotice()) + " avisos=" + app.kubNotify.devInfo());
		case "power":
			// potencia de excavacion (turbo minero) y el icono "power" del casco
			var ic = @:privateAccess app.statusIcon;
			Sys.println("potencia " + g.miningPower + " icono " + (ic.visible ? "visible alfa " + Math.round(ic.alpha * 100) / 100 : "no"));
		case "parts": Sys.println(@:privateAccess g.parts.devInfo(g.px, g.py));
		case "meshstats":
			// triangulos de las mallas del planeta por tipo de material (todas / las que se dibujan en esta imagen, sin cullChunks)
			var st : Map<String, { n : Int, tris : Int, vis : Int }> = new Map();
			function add( m : h3d.scene.Mesh ) {
				if( m == null ) return;
				var kind = meshKind(m);
				var e = st.get(kind);
				if( e == null ) st.set(kind, e = { n : 0, tris : 0, vis : 0 });
				var t = Std.int(m.primitive.triCount());
				e.n++;
				e.tris += t;
				if( !m.culled ) e.vis += t;
			}
			@:privateAccess {
				for( m in w.meshes ) add(m);
				for( l in w.meshExtra ) if( l != null ) for( m in l ) add(m);
			}
			var tot = 0, vis = 0;
			for( k in st.keys() ) {
				var e = st.get(k);
				tot += e.tris;
				vis += e.vis;
				Sys.println("meshstats " + k + ": " + e.n + " mallas, " + e.tris + " triangulos, " + e.vis + " visibles");
			}
			Sys.println("meshstats total: " + tot + " triangulos, " + vis + " visibles");
		case "meshhide":
			// meshhide TIPO|none: oculta las mallas cuyo tipo (meshKind) empieza por TIPO, para ver cuanto cuestan; none las muestra
			var which = a.slice(2).join(" ");
			function hide( m : h3d.scene.Mesh ) {
				if( m != null ) m.visible = which == "none" || !StringTools.startsWith(meshKind(m), which);
			}
			@:privateAccess {
				for( m in w.meshes ) hide(m);
				for( l in w.meshExtra ) if( l != null ) for( m in l ) hide(m);
			}
		case "mallas":
			var out = [];
			var worlds = g.ship != null ? [g.world, g.ship.world] : [g.world];
			for( w in worlds ) @:privateAccess {
				var used = 0;
				for( m in w.meshes ) if( m != null ) used++;
				out.push(w.meshes.length + " casillas, " + used + " con malla, " + w.freeMeshes.length + " libres");
			}
			Sys.println("mallas: planeta " + out[0] + (out.length > 1 ? " | nave " + out[1] : ""));
		case "mips": Sys.println("mipmaps del atlas: " + Math.round(Atlas.mipTime * 1000) + " ms");
		case "drops": Sys.println("sueltos: " + g.drops.count() + " " + [for( d in @:privateAccess g.drops.list ) d.block.k + " z=" + Math.round(d.z * 1000) / 1000 + " vida=" + Math.round(d.time * 100) / 100].join("  "));
		case "loose":
			// sueltos con su bloque, cantidad y posicion (en la nave, tambien la local: pilotar la mueve)
			var w = g.world;
			Sys.println("sueltos: " + [for( d in @:privateAccess g.drops.list ) d.block.k + "x" + d.n + "@" + Math.round(d.x * 100) / 100 + "," + Math.round(d.y * 100) / 100 + "," + Math.round(d.z * 100) / 100
				+ (d.z >= World.SHIP_Z ? " local " + (Math.round((d.x - w.shipDX) * 100) / 100) + "," + (Math.round((d.y - w.shipDY) * 100) / 100) : "")].join(" "));
		case "storage":
			// stockage de la nave guardado en la partida, las cargas del inventario y si el boton del ordenador esta activo
			var cs = g.inv.inv.charges.copy();
			cs.sort(function(a, b) return a.c - b.c);
			var btn = @:privateAccess app.computerStorage;
			Sys.println("stockage: " + ShipStorage.devInfo(g.info.storage) + (app.storage == null ? " (cerrado)" : " (abierto)") + "  inv cargas ["
				+ [for( c in cs ) Type.getEnumConstructs(ChargeKind)[c.c] + "x" + c.n].join(" ") + "]  boton=" + (btn == null ? "-" : "" + btn.enabled));
		case "slots":
			// casillas con arrastrar y soltar abiertas (SlotGrid): lo que se ve en cada zona, el cursor y la linea de informacion
			var sg = openGrid(app);
			Sys.println("casillas: " + (sg == null ? "cerradas" : sg.devInfo()));
		case "chest":
			// ventana de la cantina (abierta o no) y las cantinas de la partida con lo que tienen
			inline function items( t : Protocol.BlockInventory ) return [for( s in t ) s == null ? "-" : EditorKubes.label(Block.all[s.k]) + "x" + s.n].join(" ");
			var c = app.chest;
			// multijugador: en espera del servidor (NetChest.onWait) y lo que tardo la ultima: desde pedirla (al pulsar el boton) hasta su
			// contenido, y desde soltarlo hasta la ventana con lo del servidor (0: ya habia llegado)
			var link = g.net != null ? g.net.chests : @:privateAccess app.motherChests;
			var wait = link == null ? "" : "  espera: servidor " + (link.serverMs < 0 ? "-" : Std.int(link.serverMs) + " ms") + ", al soltar " + (link.showMs < 0 ? "-" : Std.int(link.showMs) + " ms");
			Sys.println("cantina: " + (c == null ? "cerrada" : "abierta [" + items(c.box) + "]" + (c.waiting ? " (en espera)" : "")) + "  guardadas: " + (g.info.chests == null ? "" : [for( e in g.info.chests ) e.key + " [" + items(e.t) + "]"].join(", ")) + wait);
		case "deathdrops": Sys.println("dejado: " + DeathDropsPlay.devInfo(g));
		case "signs":
			// panneaux en bois: los textos del mundo (SignTexts), los de la partida (solo) y la ventana
			var e = app.signEdit;
			Sys.println("panneaux: " + g.signs.devInfo() + "  ventana: " + (e == null ? "cerrada" : e.devInfo()) + "  guardados: "
				+ (g.info.signs == null ? "" : [for( s in g.info.signs ) s.key + " [" + s.l.join("|") + "]"].join(", ")));
		case "shake":
			// temblor, subida de la camara y del HUD (en pixeles de la ventana) de este fotograma, y segundos de juego
			inline function r( v : Float ) return Math.round(v * 1000) / 1000;
			var hudPx = @:privateAccess app.hudShake * h3d.Engine.getCurrent().width / Ui.Theme.visibleArea().w;
			Sys.println("temblor " + r(g.shake) + " camara " + r(g.shakeZ) + " hud " + r(hudPx) + " px  t=" + r(g.playSeconds));
		case "helmet":
			// casco (filtro de la visera): OK si tiene la escala de la ventana actual (ancho/974, alto/624, como layoutHelmet) y
			// tapa sus cuatro bordes; DESAJUSTADO si se quedo con el tamano de una ventana anterior (bandas sin filtro a los lados)
			var h = @:privateAccess app.helmet, va = Ui.Theme.visibleArea();
			if( !h.visible ) {
				Sys.println("casco oculto");
				return;
			}
			var e = h3d.Engine.getCurrent(), px = e.width / va.w;
			var x0 = h.x, x1 = h.x + h.tile.width * h.scaleX, y0 = h.y, y1 = h.y + h.tile.height * h.scaleY;
			var bad = [];
			if( Math.abs(h.scaleX / (va.w / 974) - 1) > 0.001 || Math.abs(h.scaleY / (va.h / 624) - 1) > 0.001 ) bad.push("escala");
			if( x0 > va.x ) bad.push("izquierda");
			if( x1 < va.x + va.w ) bad.push("derecha");
			if( y0 > va.y ) bad.push("arriba");
			if( y1 < va.y + va.h ) bad.push("abajo");
			inline function p( v : Float ) return Math.round(v * px);
			Sys.println("casco " + e.width + "x" + e.height + " " + (bad.length == 0 ? "OK" : "DESAJUSTADO: " + bad.join(", "))
				+ " (de " + p(x0 - va.x) + "," + p(y0 - va.y) + " a " + p(x1 - va.x) + "," + p(y1 - va.y) + " px)");
		case "cam":
			// altura de la camara y distancia hasta el primer bloque que choca encima (negativa = la camara esta dentro de el)
			var cz = @:privateAccess g.s3d.camera.pos.z, top = Math.floor(cz);
			while( top < World.HEIGHT && !w.collidePoint(g.px, g.py, top + 0.5) ) top++;
			Sys.println("camara z=" + Math.round(cz * 1000) / 1000 + " techo=" + top + " hueco=" + Math.round((top - cz) * 1000) / 1000);
		case "fov":
			// campo de vision de la camara y bloque en los ojos (en el agua: opcion * 0.8)
			var b = w.block(Math.floor(g.px), Math.floor(g.py), Std.int(g.pz + g.viewZ));
			Sys.println("fov " + Math.round(@:privateAccess g.s3d.camera.fovY * 100) / 100 + " opcion=" + Settings.fov + " ojos=" + (b == null ? "aire" : "" + b.k));
		case "msg": Sys.println("mensaje: " + g.message + (g.messageRed ? " (rojo)" : ""));
		case "block", "blockl":
			// blockl: coordenadas locales de la nave
			var l = a[1] == "blockl";
			var b = w.block(Std.parseInt(a[2]) + (l ? w.shipDX : 0), Std.parseInt(a[3]) + (l ? w.shipDY : 0), Std.parseInt(a[4]) + (l ? World.SHIP_Z : 0));
			Sys.println("bloque: " + (b == null ? "nada" : EditorKubes.label(b)));
		case "around":
			// print around X Y Z R: bloques en el cubo de lado 2R+1 (planeta, nave y roca madre) y bombas por explotar
			var x = Std.parseInt(a[2]), y = Std.parseInt(a[3]), z = Std.parseInt(a[4]), r = Std.parseInt(a[5]);
			var n = 0, s = 0, bed = 0;
			for( dz in -r...r + 1 ) for( dy in -r...r + 1 ) for( dx in -r...r + 1 ) {
				var zz = z + dz;
				if( zz < 0 ) continue;
				var b = w.block(x + dx, y + dy, zz);
				if( b == null ) continue;
				if( zz >= World.SHIP_Z ) s++ else if( b.k == BBedrock ) bed++ else n++;
			}
			Sys.println("alrededor " + x + "," + y + "," + z + " r" + r + ": planeta " + n + " roca madre " + bed + " nave " + s + "  bombas en cola " + @:privateAccess g.bombQueue.length);
		case "ids":
			// print ids X Y Z R: bloques distintos del mundo (World.cells) y, en el cubo de lado 2R+1, los distintos, las celdas con
			// id local > 255 (no cabrian en un byte) y la suma de los numeros de bloque (para comparar tras guardar y cargar)
			var x = Std.parseInt(a[2]), y = Std.parseInt(a[3]), z = Std.parseInt(a[4]), r = Std.parseInt(a[5]);
			var kinds = new Map<Int, Bool>(), high = 0, sum = 0;
			for( dz in -r...r + 1 ) for( dy in -r...r + 1 ) for( dx in -r...r + 1 ) {
				var b = w.block(x + dx, y + dy, z + dz);
				if( b == null ) continue;
				kinds.set(b.index, true);
				sum += b.index;
				if( w.voxel(x + dx, y + dy, z + dz) > 255 ) high++;
			}
			Sys.println("ids: mundo " + (@:privateAccess w.gen.blocks.length - 1) + " bloques distintos; cubo " + Lambda.count(kinds) + " distintos, " + high + " con id > 255, suma " + sum);
		case "fade":
			var f = g.fadeFX;
			Sys.println(f == null ? "fundido: ninguno" : "fundido: color " + StringTools.hex(f.col, 6) + " t=" + Math.round(f.t * 100) / 100 + " opacidad " + Math.round(g.fadeAlpha() * 100) / 100 + " bloqueo " + f.lock);
		case "land":
			// lo que deja un aterrizaje: aturdido > 0 impide saltar (Hero.hit: stun = 10), el casco baja con bobY
			inline function r( v : Float ) return Math.round(v * 1000) / 1000;
			Sys.println("aterrizaje: suelo " + (g.standingBlock == null ? "-" : "" + g.standingBlock.k) + " gravedad " + r(g.gravity) + " aturdido " + r(@:privateAccess g.stun)
				+ " casco " + r(g.bobY) + " temblor " + r(g.shake) + " fundido " + r(g.fadeAlpha()) + " vida " + r(g.life) + " creativo " + g.creative);
		case "select":
			// con un bloque en la mano: el que pondria (el giro de BFFlip o, un tableau, el de la pared apuntada) y si se puede
			var s = g.select, hand = g.inv.getCurrentBlock(), put = s == null || hand == null ? null : g.placedBlock(s, hand);
			Sys.println("select: " + (s == null ? "ninguno" : EditorKubes.label(s.b) + " @" + s.x + "," + s.y + "," + s.z + " poner=" + s.tx + "," + s.ty + "," + s.tz + " poder=" + s.power
				+ (hand == null ? "" : " pone=" + (put == null ? "nada" : EditorKubes.label(put)) + " puede=" + g.canPlace(s, hand))));
		case "sky":
			// giro de las estrellas (Sky.follow): a donde apuntan los ejes x y z del cubo de estrellas
			var m = @:privateAccess w.sky.starRot;
			function r( v : Float ) return Math.round(v * 1000) / 1000;
			if( m == null ) Sys.println("cielo: sin estrellas");
			else Sys.println("cielo: x -> " + r(m._11) + "," + r(m._12) + "," + r(m._13) + "  z -> " + r(m._31) + "," + r(m._32) + "," + r(m._33));
			// dentro de un liquido (Sky.setLiquid): el color plano que tapa el degradado y si se ven las estrellas
			@:privateAccess {
				var flat = w.sky.dome.material.mainPass.getShader(h3d.shader.FixedColor);
				var st = w.sky.stars;
				Sys.println("cielo: " + (flat == null ? "degradado" : "color " + StringTools.hex(flat.color.toColor() & 0xFFFFFF, 6))
					+ ", estrellas " + (st != null && st.visible ? "si" : "no"));
			}
		case "anomalies":
			var l = w.anomalies();
			for( i in 0...l.length ) {
				var p = l[i], b = p.box;
				Sys.println("anomalia " + i + " " + p.n + " (" + p.id + ") origen " + p.x + "," + p.y + "," + p.z + " caja x " + (p.x + b[0]) + ".." + (p.x + b[3])
					+ " y " + (p.y + b[1]) + ".." + (p.y + b[4]) + " z " + b[2] + ".." + b[5]);
			}
			Sys.println("aqui: " + (g.anomaliesHere().length == 0 ? "-" : g.anomaliesHere().join(" ")) + (g.creative ? "" : " (no creativo)"));
		case "found":
			Sys.println("find: " + (found == null ? "nada" : found.x + " " + found.y + " " + found.z));
		case "gen":
			var u = g.info.uni;
			var visited = u == null ? "-" : [for( p in u.planets ) p.id + ":" + SaveData.genVersion(p.genVersion)].join(" ");
			Sys.println("generador: mundo " + @:privateAccess w.gen.version + " actual " + gen.Generator.VERSION + " partida " + g.info.genVersion
				+ " planeta " + (u == null ? "-" : "" + u.planetId) + " visitados " + (visited == "" ? "-" : visited));
			// eventos del calendario (CalendarEvents): los de hoy (o de --date) y los del mundo cargado
			var ev = @:privateAccess w.gen.events;
			var sz = app.snowZone;
			Sys.println("nieve: " + (sz == null ? "no" : "zona " + Math.round(sz.x) + "," + Math.round(sz.y) + "," + Math.round(sz.z) + " r" + sz.r));
			var pev = g.info.events;
			Sys.println("eventos: dia " + CalendarEvents.today() + " hoy " + (CalendarEvents.active().length == 0 ? "-" : CalendarEvents.active().join(","))
				+ " mundo " + (ev.length == 0 ? "-" : ev.join(",")) + " partida " + (pev == null || pev.length == 0 ? "-" : pev.join(",")));
		case "biome":
			// bioma del mundo cargado, el de la partida y el de salida del universo; y el suelo que mas se ve (una columna de cada 8x8)
			var u = g.info.uni;
			var count = new Map<String, Int>();
			var y = 0;
			while( y < w.size ) {
				var x = 0;
				while( x < w.size ) {
					var z = World.HEIGHT - 1;
					while( z > 0 && (w.block(x, y, z) == null || w.block(x, y, z).type != BTFull) ) z--;
					var b = w.block(x, y, z);
					var k = b == null ? "-" : "" + b.k;
					count.set(k, (count.exists(k) ? count.get(k) : 0) + 1);
					x += 8;
				}
				y += 8;
			}
			var top = [for( k in count.keys() ) k];
			top.sort(function(a, b) return count.get(b) - count.get(a));
			Sys.println("bioma: mundo " + w.biomeName + ", partida " + g.info.biome + ", salida " + (u == null ? "-" : u.start.biome) + ", semilla " + g.info.seed
				+ ", suelo " + [for( k in top.slice(0, 3) ) k + "x" + count.get(k)].join(" "));
		case "pilotcam":
			// camara de pilotar (anadido del port): posicion, objetivo y centro de la nave
			var c = @:privateAccess g.s3d.camera, m = g.ship.center();
			Sys.println("camara " + [c.pos.x, c.pos.y, c.pos.z].map(v -> Math.round(v)) + " mira " + [c.target.x, c.target.y, c.target.z].map(v -> Math.round(v)) + " centro nave " + [m.x, m.y, m.z].map(v -> Math.round(v)) + " raiz " + [g.ship.world.root.x, g.ship.world.root.y, g.ship.world.root.z].map(v -> Math.round(v)));
		case "pilot":
			Sys.println("pilotando: " + (g.piloting ? "si" : "no") + " pausa: " + (@:privateAccess app.current != null) + " guardado shipAt: " + g.info.shipAt
				+ (g.ship != null ? " rumbo " + Math.round(g.ship.heading * 100) / 100 + " velocidad " + Math.round(Math.sqrt(@:privateAccess (g.pilotVX * g.pilotVX + g.pilotVY * g.pilotVY)) * 10) / 10 + " jugador " + Math.round(g.px * 100) / 100 + "," + Math.round(g.py * 100) / 100 : ""));
		case "comet":
			// cometa (Comets, aÃ±adido del port): tamano del mundo, altura del terreno, capas de roca madre, fuentes de lava,
			// etherium y la cuenta atras
			var top = 0, lava = 0, ether = 0, bed = World.HEIGHT;
			for( y in 0...w.size )
				for( x in 0...w.size ) {
					var z = 0;
					while( z < World.HEIGHT && w.block(x, y, z) != null && w.block(x, y, z).k == BBedrock ) z++;
					if( z < bed ) bed = z;
					for( z in 0...World.HEIGHT ) {
						var b = w.block(x, y, z);
						if( b == null ) continue;
						if( z + 1 > top ) top = z + 1;
						if( b.k == BLava ) lava++;
						if( b.k == BBlueCrystalDense || b.k == BBlueCrystalLight || b.k == BMarsBlueRock ) ether++;
					}
				}
			var c = g.info.comet;
			Sys.println("cometa: mundo " + w.biomeName + " " + w.size + "x" + w.size + ", terreno hasta z=" + top + ", roca madre " + bed + " capas, lava " + lava
				+ ", etherium " + ether + (c == null ? ", sin cuenta atras" : ", sistema " + c.sys + " franja " + c.slot + " quedan " + Comets.clock(c.left)
				+ ", teletransportador " + (g.cometOver() ? "bloqueado" : "libre")) + ", planeta " + (g.info.uni == null ? "-" : "" + g.info.uni.planetId)
				+ ", licencias " + (g.info.uni == null ? "-" : "" + g.info.uni.licenses) + ", principal " + (g.info.uni == null ? "-" : "" + g.info.uni.main));
		case "ship":
			if( g.ship == null ) {
				Sys.println("sin nave (nave nodriza o hangar)");
				return;
			}
			var beam = @:privateAccess g.ship.beam;
			Sys.println("nave en " + g.ship.x + "," + g.ship.y + " suelo z=" + g.ship.z + (beam == null ? "" : " rayo z=" + beam.z + " alto=" + Math.round(beam.scaleZ * 100) / 100));
		default: Sys.println("print desconocido: " + a[1]);
		}
	}
}
