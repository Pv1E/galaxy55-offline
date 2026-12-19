# Novedades (versión nativa)

[English: `CHANGELOG.en.md`](CHANGELOG.en.md) · [Français : `CHANGELOG.fr.md`](CHANGELOG.fr.md)

## Sin publicar
- **En multijugador el servidor lleva la partida** (PR 299, 350-354 y 356-358): el sitio donde estás, la vida, la nave y el
  robot comerciante en el mapa de estrellas, el paso del tutorial y la Base de datos ESCorp (con lo fabricado en el
  sintetizador y sus tiradas) los guarda el servidor mientras juegas. Tras una expulsión, un corte o al cerrar la pestaña se
  vuelve donde se estaba y con todo al día (antes, a la última partida que había mandado el juego, de hasta 2 minutos antes).
  El juego ya no manda su partida: F5 sigue diciendo que está guardada y el autoguardado de cada 2 minutos ya no saca ningún
  aviso (PR 255). En el planeta de otro jugador se guarda el sitio y una reconexión vuelve a él (antes la carga siguiente
  podía quedarse parada).
- **Galería de kubes** (añadido del port, PR 279, 281, 283, 294, 313 y 314): en la versión del navegador, con la cuenta de
  Eternaltwin, el botón "Proponer a la galería" del editor de kubes lo manda a la galería del sitio, con una descripción
  opcional (200 caracteres) y tras aceptar sus normas; la primera vez da consejos para hacer un buen kube. El equipo lo
  revisa antes de publicarlo, viendo el kube por delante, por detrás y por debajo, y sus caras. Solo se aceptan kubes
  originales: ni la copia de un bloque del juego ni el nombre de un bloque o de un kube del servidor; 10 kubes enviados al
  día como mucho. Mis kubes dice en qué estado está cada uno, y guardar un kube ya propuesto recuerda volver a proponerlo. La
  página Kubes (`/kubes`) muestra los aceptados (últimos, al azar, populares, búsqueda por nombre o por autor), cada uno con
  su ficha, una vista 3D que gira, un "me gusta" por cuenta y si está Implementado, Previsto o No previsto en el juego.
- **Controles táctiles** (añadido del port, PR 242): en un móvil o una tableta el juego del navegador muestra sus propios
  controles: palanca a la izquierda, deslizar para mirar, tocar una casilla de la barra para elegirla, botones de acción,
  salto, tirar, inventario, chat y pausa, y uno para dejar la nave al pilotar. Los menús se tocan como con un clic, con un
  botón Volver, y un campo de texto abre el teclado del teléfono. Si el navegador no tiene pantalla completa (iPhone), el
  juego ocupa toda la página; en vertical, una línea pide girar el dispositivo.
- **Chat en el espacio** (añadido del port, PR 257): T o Intro abren el chat multijugador también en el mapa de estrellas,
  dentro de un sistema y en el sector (pilotando, Intro sigue dejando la nave; Intro lo abre también en un planeta). Mientras
  se escribe, el mapa no toma los clics. Allí el canal del planeta se llama Espacio y llega a los que están en el espacio.
- **Anomalías** (añadido del port, PR 241 y 249): en multijugador, el primer jugador que entra en una de las seis anomalías
  más raras (Cápsula estrellada, Seta gigante, Gran cráter, Pilares extraños, Pirámide y Robot abandonado) sale en dorado en
  el chat de todos, una sola vez por anomalía. Nueva mejora de la ESCorp, "Detector de anomalías" (600 de hexalita, se apaga
  y se enciende gratis): la primera vez que pasas cerca de una anomalía de un tipo ya identificado, un aviso arriba a la
  derecha dice "ESCorp · Anomalía cercana" con su nombre.
- **Barra de Eternaltwin** (añadido del port, PR 285 y 288): arriba de cada página del sitio, el portal de Eternaltwin y sus
  otros 13 juegos a la izquierda; a la derecha los idiomas y Conectarse, o tu nombre, que abre tu cuenta (Mi cuenta, Jugar,
  Kubes, Novedades con una marca hasta leerlas, Moderación para el equipo y Salir). Un enlace al sitio compartido en Discord
  o en una red social muestra una tarjeta con su imagen.
- Ordenador de a bordo (añadido del port, PR 233 y 262): Pilotar la nave y Modificar la nave están en el submenú "Nave".
  Durante el tutorial solo salen los botones que ya permite (antes salían en gris): al principio Despegar, Nave, Cerrar y
  Saltar el tutorial; la Base de datos ESCorp y Contactar con la ESCorp aparecen en su paso, el Almacén y las licencias al
  acabarlo. En la nave nodriza, el ordenador de la nave aparcada dice "Despegar" (antes "Volver a tu nave").
- Los salvavidas cuestan 30 de hexalita (antes 50) y se compran varios a la vez, hasta 20 (PR 237). La "Salvaguarda del
  equipo: planeta principal" protege también a los demás jugadores: quien muere en ese planeta, o vuelve con Mayús+K,
  conserva su equipo mientras el propietario la tenga encendida (PR 345).
- El tiempo de excavación ya no depende de los FPS (PR 264: antes se tardaba un 7 % más a 60 FPS, un 11 % a 144, un 33 % a 24
  y hasta 1,5 veces más cerca de 32), y algunas duraciones bajan como mucho 31 ms.
- Planetas nuevos (generador versión 4 y 5; los planetas ya visitados no cambian): la Tierra fértil de la Arboleda ya no
  queda en el aire donde los agujeros o un cráter han vaciado el suelo (fallo del original), ya no sale la aguja de roca
  recta de unos 100 bloques de alto (PR 266), y un cráter que llega al agua de un lago ya no deja un damero de agua y tierra
  en su borde ni la copa de un árbol flotando (PR 275).
- Multijugador: un jugador nuevo recibe la bienvenida en el chat de todos al acabar o saltar el tutorial (PR 232); quien no
  hace nada durante 15 minutos (se cambia en Opciones multijugador, también a Nunca; el anfitrión no se desconecta) sale del
  servidor, con un aviso un minuto antes y un botón Reconectar (PR 269); un jugador solo recibe un planeta cedido al día (PR
  295); una cantina abierta pasa a otro jugador que la pide si quien la tiene se ha alejado, ha salido del planeta o no la
  toca desde hace 2 minutos (PR 308); en un servidor hospedado en un PC, solo el propietario cambia la contraseña, el nombre,
  la red local, el equipo al suelo y el tiempo de inactividad, y los moderadores los ven en gris (PR 342). Pausa > Menú
  principal pregunta antes de desconectarte (al anfitrión le dice que el servidor se para para todos, PR 235).
- Chat (PR 239): se lee sobre cualquier fondo (una franja oscura detrás de cada línea, avisos del juego en un gris más
  claro); ves tu propia llegada; los nombres van con el color de su papel también en las llegadas, salidas y llegadas al
  planeta, que empiezan con la etiqueta [Planeta].
- Moderadores y administradores (PR 258 y 268): "Ir" (Jugadores conectados) los deja a pie junto al jugador y de cara a él
  (junto al haz de su nave si está a bordo o en el hangar). En el chat, un administrador escribe `/join pseudo` para ir junto
  a un jugador y `/seed` para ver la semilla, el tipo, el tamaño, la versión del generador y los eventos del planeta, con las
  opciones de una partida de prueba que lo genera igual (copiadas al portapapeles).
- Interfaz (PR 278): barras de desplazamiento en todas las listas (se arrastran, un clic en el carril pasa una página, la
  rueda avanza una línea), también donde faltaban: editor de kubes, historial del chat (Re Pág), lista de jugadores (Tab),
  estadísticas de la administración, mejoras de la ESCorp, Novedades y confirmaciones largas. Con el dedo las listas se
  deslizan con inercia, y la rueda ya no cambia la casilla de la barra detrás de un panel abierto.
- Esc cierra lo que está abierto sin salir de la pantalla completa en el navegador; con nada abierto, Esc sale de ella sin
  abrir la pausa. F11 (y Alt+Intro en PC) pone o quita la pantalla completa (PR 273 y 277).
- Texto (PR 230, 246 y 247): en francés los textos tratan de usted (vous); la primera pantalla sale en el idioma del jugador
  (el de la página en el navegador, el del sistema en PC), no en español; el navegador acepta las letras con acento de
  cualquier idioma (teclas muertas, pegar), y las que la fuente no tiene se dibujan con su letra base en vez de "?".
- Imagen: las caras de los bloques enteros muestran su textura como el original (se leían al revés: el EXIT del
  teletransportador, el ordenador de la nave; las flechas del suelo del hangar señalan el morro de la nave), sin cambiar los
  kubes ya hechos en el editor (PR 250 y 253); la nieve se dibuja en la escena 3D: ya no se ve a través de un tronco, unas
  hojas o un tejado y no cambia de dibujo al cruzar el borde del planeta (PR 243 y 244); dos bloques de hojas juntos ya no
  parpadean (PR 267); el Citronox en la mano ya no se ve por dentro (PR 245); las jaulas del editor ya no parpadean contra
  los bloques de al lado (PR 259); la barra de inventario vuelve a ir sobre el casco y los menús también, y los fundidos de
  golpe, muerte, bomba y teletransporte van bajo el casco, como en el original (PR 231); Cuadro del claro de luna retocado y
  el interrogante del Kube misterioso al derecho (PR 286); las hojas de un bosque espeso cuestan menos de dibujar (PR 276).
- Correcciones: los sonidos salen en el fotograma que los pide (antes uno después) y en el navegador el primero ya no llega
  tarde (PR 234); un bloque excavado con una casilla vacía elegida ya no se vuelve a poner mientras se mantiene el botón
  (cambio del port: en el original también volvía a ponerse, PR 240); la rueda del ratón funciona con un trackpad de Mac o
  una rueda suave, y Mayús + rueda cambia también de casilla (PR 248); en el navegador el clic central ya no se come la tecla
  siguiente, y en multijugador el hangar y la nave nodriza respetan tu modo creativo (clic central, paleta; PR 251); las
  cantinas de la nave tienen un solo contenido, el de a bordo: en el hangar no se abren ni se quitan llenas, y lo que el
  hangar de antes dejó sin cantina vuelve como regalo de la ESCorp (PR 252); al salir del hangar en línea, una nave que el
  servidor rechaza ya no se queda construida (PR 256); el láser de otro jugador ya no cruza todo el planeta cerca del borde,
  y los trozos de lo que rompe salen a su lado (PR 260); lo vendido en la tienda de la nave nodriza ya no vuelve al
  inventario en multijugador (PR 263); en línea las cantinas se abren en cuanto se suelta el botón (PR 270); recoger un
  montón de sueltos ya no te expulsa por "Demasiados mensajes" ni deja cristales que no se pueden recoger (PR 349); una
  partida guardada dentro de la nave vuelve dentro aunque la nave se haya movido (PR 310); el mar que baja ya no vuelve a
  subir una capa al recargar el planeta (PR 311); los sistemas de otros jugadores conservan su sitio en el mapa (PR 312);
  cualquier planeta cedido se puede abandonar (PR 319); al anfitrión ya no lo rechaza la contraseña de su propio servidor (PR
  317) y hospedar en un puerto ocupado lo dice en vez de abrir un mundo vacío (PR 300); el orden del inventario en la nave
  nodriza ya no vuelve atrás (PR 321); lo que queda suelto a bordo (lo que sale del sintetizador, lo tirado) va al inventario
  al salir (PR 322); varios movimientos rápidos en una cantina ya no vuelven atrás (PR 323); `settings.json`,
  `multijoueur.json` y los `.kube` ya no quedan vacíos si el juego se corta mientras los escribe (PR 320); una partida o un
  `settings.json` estropeados, una respuesta de la red local o un servidor roto ya no cierran ni congelan el juego (PR
  332-337, 343, 344, 346 y 347).
- Navegador (PR 236, 272, 297, 298 y 326-331): tras pilotar, el ratón vuelve con un clic, y Espacio o Intro dejan la nave; en
  pantallas anchas el juego ocupa el ancho de la ventana (antes 984 px); el juego se abre en una sola pestaña por cuenta
  (otra pestaña ofrece "Jugar aquí") y una pestaña olvidada ya no escribe encima de una partida guardada en otro sitio; la
  partida se manda al cerrar la pestaña; un mundo borrado en otro sitio ya no vuelve; si la cuenta rechaza un guardado o el
  servidor no responde, el juego lo dice; una conexión muerta se nota a los 45 s; un kube enorme ya no congela el editor.
- Servidor y seguridad (PR 289-293, 302-306, 315, 316, 318, 340 y 341): límites de conexiones, de mensajes, de peticiones web
  y de lo que se descomprime; inicio de sesión de Eternaltwin más estricto; las sesiones de una cuenta vetada o desconectada
  cierran su partida; la contraseña de un servidor hospedado se guarda con PBKDF2 (las de antes se convierten en el siguiente
  inicio de sesión bueno); en Windows el azar seguro ya no depende de PowerShell; UPnP solo habla con el router de la red
  local y su redirección dura una hora y se renueva; los registros del anfitrión ya no llenan el disco; un salto de la hora
  del sistema ya no desconecta a todos; un error ya no para el servidor ni los demás planetas.
- Banco de pruebas: tiempos por fotograma (`perf`), familias de bloques para la dureza y las cargas (sin cambio de
  duraciones, PR 265) y un guion o una prueba de red por arreglo (ver `port/RESUMEN.md`).
## v1.1
- **Galaxy55 en el navegador, en el servidor multijugador de Eternaltwin** (añadido del port, PR 177, 189-197, 199 y
  201-203): se juega en https://galaxy55.eternaltwin.org con la cuenta de Eternaltwin, sin instalar nada. El menú abre
  primero el mundo de Eternaltwin, un mundo multijugador de aventura para todos que guarda el servidor (la pausa no tiene
  "Guardar"); también hay hasta 3 mundos en solitario, guardados en la cuenta. En el mundo de Eternaltwin solo hay bloques
  oficiales, el equipo cae al suelo al morir y se comercia con el robot comerciante ("Contactar con la ESCorp" desde la nave
  guarda los contratos y las mejoras, sin "Comerciar"). El editor de kubes descarga e importa archivos `.kube`. Los jugadores
  siguen conectados con la pestaña oculta, y si el servidor se reinicia el juego lo dice. El sitio presenta el juego, con un
  enlace al Discord, y el menú tiene un recuadro de Novedades. La versión de PC no cambia, con su multijugador y su servidor
  dedicado.
- **Escaleras** (añadido del port, PR 184 y 211): siete escaleras con el aspecto de su muro: Escalera de madera, de piedra,
  de volcanita, blindada, de escarcha, de roca ácida y de ladrillos. Receta: 2 bloques del material en línea y 1 encima de
  uno de ellos dan 2 escaleras. Se ponen de cara al jugador (apuntando al lado de un bloque, la parte alta se apoya en él; en
  el suelo o en el techo, hacia donde se mira), se suben andando, sin saltar, y se bajan sin caer. Las cascadas y la lava no
  las rompen; en el hangar ninguna cuenta como casco (una Escalera blindada en una pared deja un agujero). El robot las
  compra, pero no las vende. El editor de kubes tiene la forma Escalera.
- **Chat renovado** (añadido del port, PR 204, 213, 214 y 222): mensajes de hasta 255 caracteres (antes 200), la hora en cada
  línea y los nombres en color (el tuyo en verde), también en la lista de jugadores (Tab); más historial mientras se escribe
  (rueda, Re Pág y Av Pág), Arriba y Abajo para recuperar lo enviado, `/r` para responder al último mensaje privado, `/clear`
  para vaciar el chat y `/help` para ver todo esto. Lo que dicen los jugadores cercanos sale unos segundos en una burbuja
  encima de su nombre. El chat dura toda la sesión y lo de antes se vuelve a mostrar al conectarse y al aterrizar. Las
  llegadas y salidas de jugadores del planeta salen en gris, y Opciones > Chat oculta las muertes propias, las de los demás,
  las conexiones y las llegadas y salidas.
- **Muertes con causa** (añadido del port, PR 205): caída, lava, agua ácida, ahogamiento, arena movediza, brasas, dryadias
  urticantes, bomba exótica u otra, con 8 frases por causa. En solitario la frase sale abajo de la pantalla; en multijugador
  va al chat de todos, en rojo, como mucho una vez cada 5 minutos por jugador.
- **Nombres de estrellas** (cambio del port, PR 185: en el original eran los mismos en todos los universos): los sectores, los
  sistemas y los planetas toman su nombre de la semilla del sector: una constelación latina para el sector (Sector Lyra), una
  estrella o una designación de Bayer para el sistema (Capella, Epsilon Lyrae) y, para el planeta, su estrella y su órbita
  (Epsilon Lyrae III) o un nombre mitológico (Thalassa, Hyperion Borealis). La misma semilla da siempre los mismos nombres; los
  universos que ya existen reciben los nombres nuevos. En el mapa del sector los nombres de los sistemas ya no se pisan (PR 188).
- **Multijugador** (añadido del port, PR 198, 206, 207 y 215): el acceso a los planetas es más sencillo: ordenador de a bordo
  > "Acceso al planeta" lista los invitados y los jugadores conectados, un clic da o quita el acceso y ceder el planeta está
  en la fila; los invitados construyen, rompen y fabrican como el propietario (ya no hay papel de visitante; las partidas de
  antes no dan a nadie más que antes). Un invitado puede renunciar a un planeta desde su ventana en el mapa o desde el
  ordenador de a bordo. La lista de jugadores dice dónde está cada uno (Espacio, Hangar, Robot comerciante o el tipo de
  planeta). Los demás jugadores se pierden en la niebla como el terreno y su nombre se ve a cualquier distancia (antes "?").
  Los administradores pueden regalar bloques a un jugador conectado: sale un aviso arriba a la derecha y el regalo se recoge
  en ordenador de a bordo > Almacén. Los papeles se llaman ahora Administrador y Moderador, y el equipo del servidor tiene
  herramientas de administración y moderación (PR 193, 194, 200, 208 y 209).
- **Editor de kubes: página Bloque** (añadido del port, PR 179, 210 y 212): junto a Modelo, el nombre del kube en francés,
  inglés y español, "Fabricable" y su receta del sintetizador (hasta 4 capas, cada una con un bloque del juego u otro kube
  del editor, y cuántos da), con un aviso si la receta no puede funcionar. El juego usa ese nombre según el idioma y la
  receta en el sintetizador y en la Base de datos ESCorp, también en multijugador. La primera vez que se abre el editor, una
  ventana invita a crear muchos kubes y a mandarlos al Discord de Galaxy55. Las plantas en caja ya no salen en la lista de
  kubes del juego (como modelo solo daban la caja).
- La nave necesita sus losas de ensamblaje juntas (cambio del port, PR 186: antes bastaba con una): todas se tocan por un lado,
  forman un cuadrado de 2x2 como la nave de serie y cada una tiene 2 bloques vacíos encima y se alcanza a pie. Las zonas de
  fabricación son las losas que se tocan (una losa de más junto al cuadrado ya no lo parte en tiras). Las naves de antes siguen
  volando igual; la regla se aplica al guardar en el hangar.
- La Ciudad muerta desaparece, con sus cinco bloques (PR 182): nunca se terminó (probabilidad 0 en el original) y solo salía en
  Nueva partida, en creativo. Los demás planetas no cambian. Una partida cuyo bioma no conoce esta versión se abre en Otoño, con
  sus cambios en su sitio, en lugar de cerrar el juego (PR 181).
- En creativo, el jugador (en multijugador, un administrador o un moderador) rompe la roca madre que ha puesto un jugador; la
  del terreno sigue sin romperse (PR 183).
- Hangar, mapa y menú (añadido del port, PR 223): en el hangar, la ventana de salir sin guardar responde al teclado y al
  mando; en el mapa se guarda la posición de la nave dentro de un sistema solar; las olas del agua se mueven en el planeta
  del menú principal; los iconos de los bloques pequeños salen más grandes y centrados; el aviso de bloques desconocidos dice
  qué versión guardó la partida.
- Cargas más rápidas (PR 224): en PC los planetas grandes cargan unas dos veces más rápido (un gigante, de 16-17 s a 7,5 s) y
  la generación de los planetas va un 40 % más rápida, con exactamente los mismos mundos; el mapa de las estrellas se prepara
  antes y en el navegador se abre sin congelar la pantalla de carga; llegar a un sistema ya no hace una pausa; el primer
  sonido de la partida ya no congela el juego. El teclado y el mando a la vez ya no doblan la velocidad.
- Correcciones: en multijugador el tutorial sigue después de aterrizar (se quedaba pidiendo bajar por el teletransportador,
  PR 190); en multijugador, poner en el hangar una escalera, una puerta o un cuadro girados ya no hace que el servidor
  rechace la nave (PR 218); los cofres de la nave tienen lo mismo en el hangar y en la nave nodriza (parecían vacíos y un
  depósito podía perderse o duplicarse); el resto de una pila recogida en parte se queda a los pies del jugador; en creativo
  ya no hay barra de vida ni destello azul de curación; el mapa ya no se queda con sus texturas en memoria cada vez que se
  abre; la ayuda en pantalla se para antes de los avisos de arriba a la derecha; en macOS, el botón Abrir carpeta del editor
  de kubes funciona (PR 223); los kubes del editor conservan su nombre después de un Kube misterioso (PR 180); los avisos de
  abajo ya no tapan los botones de los menús, los paneles ni el mapa (PR 216); los botones, los textos y los avisos se quedan
  dentro de sus paneles y de la ventana (pseudos largos, barra de inventario bajo los menús, fichas de recetas, ventana de
  contraseña; PR 219); el chat y los nombres de los jugadores ya no se ven por encima de las pantallas de menú (PR 217); un
  emoji ya no se corta en trozos al final de un mensaje y sale como un solo carácter; el chat y los pseudos quitan los
  caracteres invisibles, la inversión de derecha a izquierda y los acentos apilados; una palabra muy larga ya no se sale del
  chat ni de las burbujas; una lista de nombres, un historial o unos regalos demasiado largos ya no desconectan del servidor
  (PR 222); las opciones ya no se vuelven a guardar cuando nada ha cambiado (en el navegador, ya no sale "Guardando…" al
  salir de las opciones sin tocar nada; PR 227).
- Banco de pruebas y servidor (PR 177, 178, 189 y 219): el servidor multijugador también se compila para Node.js con
  PostgreSQL y se despliega con Katal (`port/eternaltwin/README.md`); la Base de datos ESCorp puede mostrar una descripción
  de cada bloque (todavía sin textos), con una herramienta de exportación e importación para quien los escriba; WsBots prueba
  un servidor por WebSocket y `port/dev/ui_fit.ps1` comprueba que nada se sale de su panel en los tres idiomas y siete
  tamaños de ventana.
## v1.0
- **Multijugador** (añadido del port, PR 156): botón Multijugador en el menú principal, entre Nueva partida y el Editor de
  kubes, con los servidores guardados y las partidas de la red local (estado, jugadores, ping, versión), añadir y modificar,
  contraseña y pseudo. "Crear una partida" parte de una partida guardada (o de una nueva), que sigue siendo la misma: la lista
  la marca "Multijugador", jugada sola y sin red conserva lo hecho en multijugador y se puede volver a hospedar. Se eligen el
  nombre del servidor, el puerto (55055 si no se cambia; el anfitrión lo cambia durante la partida), la contraseña, si se ve en
  la red local, UPnP (si el router no lo acepta, el juego dice qué puerto abrir a mano) y el equipo al suelo. Servidor dedicado
  sin ventana: `Galaxy55_Serveur.exe` (`.sh` en Linux y macOS; consola: `stop`, `list`, `kick`, `ban`, `op`, `say`, `port`…).
  Identidad secreta sin cuenta (`identite.g55`, en la carpeta de datos: cópiala para conservarla y no se la des a nadie),
  conexión cifrada y la misma versión obligatoria para todos. Juegan juntos jugadores de Windows, Linux y macOS.
- En multijugador (añadido del port, PR 156, 159 y 174) cada jugador tiene su galaxia. Sus planetas se abren a invitados
  exploradores (construyen, rompen y fabrican) o visitantes (solo visitan, con lo que se les deje: cantinas, bloques, recoger);
  un gestor puede abrir el suyo de visita a todo el servidor. Un planeta se cede (quien lo recibe necesita una licencia libre) o
  se abandona, y el sistema del anfitrión sale en el mapa del invitado, con los iconos de candado y de cámara de Kube. En un
  planeta compartido solo el propietario pilota su nave y todos aterrizan donde la deja. Los demás jugadores son conos con su
  nombre y su láser; chat de mundo, de planeta o privado (T; `/m pseudo texto`), lista de jugadores (Tab mantenido) y Pausa >
  Opciones multijugador, donde los gestores nombran gestores, expulsan, prohíben y cambian el nombre, la contraseña, la red local
  y el equipo al suelo. El modo creativo y las licencias sin límite son derechos aparte del papel de gestor (PR 174): el
  propietario los tiene todos, un gestor solo da o quita los que tiene, y en una partida de aventura compartida no los tiene
  nadie, ni el anfitrión (se guardan en `droits.txt`). El servidor decide todo lo que crea o destruye objetos (inventarios,
  sueltos, cantinas, muerte, nave, sintetizador, hangar, tienda, contratos, licencias, cometas de cada jugador, tutorial): sin
  duplicación, comprobado con una prueba de resistencia. Los kubes del editor los manda el servidor (los del anfitrión, o los de
  `serveur/kubes` en un servidor dedicado), sin escribir nada en el disco del jugador. En multijugador la pausa no para el mundo.
- **Mejoras de la ESCorp** (añadido del port, PR 164): la pantalla Mejoras ESCorp (ordenador de a bordo > Contactar con la
  ESCorp) tiene sus seis primeras mejoras, a cambio de hexalita: "Ampliación del almacén" (+2 casillas de bloques por nivel, 200
  x nivel, de 4 a 20 casillas en dos filas), "Depósitos del almacén" (+24 cargas de citronox, +12 de eterium y +2 rosas por nivel, 300
  cada uno, sin tope), "Licencia de exploración adicional" (+1 por nivel, 500 x nivel, de 3 a 10; no sale con licencias sin
  límite), "Salvaguarda del equipo: cometas" (250) y "Salvaguarda del equipo: planeta principal" (500; ligada a tu planeta
  principal de ahora, se pierde al cambiarlo), que se activan y desactivan gratis, y "Salvavidas" (50 cada uno: una muerte o un
  Mayús+K que dejaría el equipo en el suelo gasta uno y lo conservas todo; se cuentan a la derecha de la barra). Las
  salvaguardas y los salvavidas no salen si la partida o el servidor no dejan el equipo en el suelo. En multijugador cada
  jugador tiene las suyas y el servidor repite cada compra.
- **Árbol de Navidad** (añadido del port, PR 161 y 175): primer evento del calendario. Del 1 al 31 de diciembre, alrededor de 1
  de cada 5 planetas descubiertos esos días tiene un árbol de Navidad: tronco de 2x2 de Madera escarchada, tres pisos de Hojas de
  pino, dos guirnaldas en espiral, una corona de Hojas de Navidad (bloque nuevo, con lucecitas que alumbran), 6 Kubes de Navidad
  alrededor del tronco y un disco de Tierra glacial, todo nevado; mientras dura el evento, nieva sobre él en cualquier planeta.
  El árbol se queda en su planeta después de diciembre (lo construido encima no flota y lo roto no vuelve) y los planetas ya
  visitados no lo tienen nunca. La Base de datos ESCorp lo lista mientras dura el evento, una vez identificado o si un planeta de
  la partida lo tiene. El robot compra las Hojas de Navidad, pero no las vende. El día es el del PC (en multijugador, el del
  servidor).
- **Plantas en caja** (añadido del port, PR 169): "Dryadia urticante enjaulada" (Hierro abajo y Dryadia urticante encima), que
  hace daño como la planta, y 7 plantas en urna, un cubo de Vidrio con la planta dentro que ni cura ni hace daño (Vidrio abajo
  y la planta encima): Hierba alta, Sbeleleb púrpura, Sbeleleb azul, Dryadia urticante, Driadia subterránea, Caléndula salvaje
  (sigue alumbrando) y Colgantina. Se recuperan siempre al romperlas, los líquidos no las rompen y el robot las compra, pero no
  las vende. La Caléndula enjaulada y la Dryadia urticante enjaulada curan o hacen daño también al tocar uno de sus lados, no
  solo de pie encima (cambio del port).
- **Brasa solidificada** (añadido del port, PR 168): el gemelo caliente del Nitrógeno sólido. Al ponerla quita el agua de su
  esfera (la del congelador: radio 4, 251 celdas), el mar, el agua puesta y las cascadas, no la lava ni la arena movediza, y no
  la deja entrar mientras está: bajo el mar abre una burbuja seca y las cascadas pasan por encima. Al quitarla, el agua vuelve.
  El nivel del mar no baja por ella. En su esfera no se ponen agua ni fuentes de cascada (aviso en rojo, el bloque se queda en
  la mano). Recetas: 8 de Basalto (dos capas de 2x2), o Hierro abajo y Lava encima, 2 cada una. El robot la compra a 50, pero no
  la vende. Ya no nieva dentro de una burbuja bajo el mar.
- **Editor de kubes: línea y selección** (añadido del port, PR 167): herramienta Línea (L o 5), que se ve mientras se arrastra
  (clic derecho: goma; Mayús: horizontal, vertical o a 45°; con el espejo), y Selección (R o 6): arrastrar un rectángulo,
  moverlo (Ctrl: una copia), Ctrl+C, Ctrl+X, Ctrl+V, Supr y Ctrl+A, con los botones Copiar, Cortar, Pegar y Borrar bajo las
  herramientas. Lo pegado flota donde se copió, también en otra cara o en otro kube, hasta Intro o un clic fuera; Esc o Ctrl+Z
  lo anulan, y sus píxeles vacíos dejan ver lo de debajo. El portapapeles dura mientras el juego está abierto.
- **Hexalita** (cambio del port, PR 151 y 164: en el original no tenían nombre y el port los llamaba de bonus): los cristales
  verdes se llaman ahora Cristal de hexalita pequeño, Cristal de hexalita y Cristal de hexalita grande, lo que dan Hexalita, y
  sus anomalías, Cristales de hexalita y Cristales de hexalita subterráneos. Las partidas no cambian.
- **Manantiales y cascadas de lava** (añadido del port, PR 150): en la Base de datos ESCorp, la fuente de lava de las grutas y
  la cascada de lava son anomalías propias, Manantial de lava y Cascada de lava, con su aviso (antes se anunciaban como
  Manantial subterráneo y Cascada, de agua). Los planetas no cambian; una partida que ya identificó como Manantial subterráneo
  una fuente de lava lo conserva.
- **Generador de planetas, versiones 2 y 3** (cambio del port, PR 170 y 171): la lava y las cascadas generadas rompen las
  hierbas y plantas que encuentran, como en el juego, en vez de quedarse paradas encima o al lado (laderas de los volcanes de
  Marte, cascadas de las Cumbres nevadas: con la versión 1, 813 celdas paradas en 42 de 260 planetas de prueba; con la 2,
  ninguna), y las cascadas generadas corren desde su fuente (las de los techos de las grutas se quedaban colgadas en un bloque:
  23 de 240 planetas). **Solo en los planetas que se visitan por primera vez**: los ya visitados guardan su versión y no cambian.
- Liberar una licencia (añadido del port, PR 159): ordenador de a bordo > Licencias de exploración > "Liberar una licencia" lista
  los planetas con licencia, menos el principal y aquel en el que estás, con su bioma; liberar uno pide confirmación y es como
  Abandonar en el mapa de estrellas. En multijugador cada fila dice quién está en el planeta y tiene "Accesos"; un planeta con
  otros jugadores dentro no se puede liberar ni abandonar.
- La carga de eterium rompe ahora la Roca exótica y los fósiles (Roca fósil y Cactus fósil), y así también la Bomba exótica; la carga
  rosa solo rompe el Corazón negro, que tarda lo mismo en picarse (cambio del port, PR 173: en el original los rompía la carga
  rosa). El robot comerciante ya no compra ni vende la Roca exótica, los fósiles, la Bomba exótica, el Corazón negro ni la Luz
  negra (en la tienda salen en gris).
- La Caléndula enjaulada se recupera siempre al romperla y la Caléndula salvaje se suelta 1 vez de cada 10 (cambio del port,
  PR 152: en el original, 9 de cada 10 y 1 de cada 20). En la zona del sintetizador y en el hangar todo se recupera, como antes.
- Morir a bordo de la nave, encima de cualquier planeta o cometa, ya no deja el equipo en un contenedor: te lo quedas, en solo y
  en multijugador (cambio del port, PR 164). Los contenedores que ya había a bordo se siguen cargando y recogiendo.
- Cargas rosas: 10 como mucho en el inventario y 2 en el almacén de la nave (cambio del port, PR 164: antes 20 y 5; 20 en el
  inventario del original). Una partida que tiene más las conserva: solo pueden bajar. Los contadores del almacén dicen "/ 24",
  alineados a la derecha, y "/ ∞" para la hexalita.
- Avisos de cargas (añadido del port, PR 155): en el tutorial, una carga recogida late con un halo y "+3 cargas de citronox" sale
  3 s junto al contador. Picar un bloque sin la carga que necesita saca arriba a la derecha el aviso "Láser · Falta una carga",
  con el nombre y el icono de la carga (el original no decía nada): uno solo mientras sigues picando, que se va 2,5 s después.
  Nada en creativo ni en la zona del sintetizador.
- Tutorial (cambio del port, PR 154): en la zona del sintetizador solo se pueden poner Mineral de aluminio y Aluminio, lo que
  piden sus recetas; otro bloque no se pone ni se gasta, y la zona dice por qué en rojo un momento.
- En creativo, la línea de la tecla F (coordenadas y FPS) dice debajo "Anomalía: <nombre>" cuando estás dentro de una anomalía o
  encima de ella (añadido del port, PR 162).
- La ayuda de teclas de arriba a la izquierda viene quitada (PR 157): se vuelve a poner en Opciones > Interfaz > "Ayuda en
  pantalla". Se quita una vez para todos, también en las partidas de antes, y quien la vuelva a poner la conserva.
- Más imágenes por segundo (PR 163): ya no se dibujan los trozos del planeta que quedan fuera de la vista, sin cambiar lo que se
  ve. En el PC de pruebas, sin VSync: un planeta de tamaño 3 pasa de 71 a 138 FPS de pie y de 75 a 190 andando; uno de tamaño
  1, de 82 a 219 y de 105 a 288 (medianas).
- El agua vista a través de otra agua ya no cambia con el ángulo (PR 158): sin partes pálidas o saturadas en los montículos de
  agua ni cortes rectos en los bordes de los trozos, sin manchas en escalera sobre las hojas sumergidas de los bosques inundados
  de Otoño y sin el cubo oscuro del hielo sumergido visto desde un lado.
- Con el trackpad de un Mac, la Base de datos ESCorp ya no vuelve arriba al bajar y la tienda, la paleta y la barra ya no
  cambian solas de página o de casilla (PR 153). Un gesto muy lento no hace nada.
- Al picar el bloque de debajo de un Cristal de hexalita, su base marrón ya no se queda flotando, ni la planta de citronox de
  la Tierra glacial (PR 166, fallo del original).
- Menos trabajo tras usar el sintetizador (PR 172): las partículas de los bloques de su zona ya no crean 1,5-1,8 MB por
  fotograma (ahora unos 50 KB) y las mallas de la nave ya no crecen con cada receta. Un jugador con una Intel HD 4600 en Linux
  notaba el juego cada vez más lento al usarlo; aquí no se reproduce (por confirmar que se arregla).
- En Windows, el zip se abre con `Galaxy55.exe` (OpenGL), `Galaxy55_DX.exe` (DirectX) y `Galaxy55_Serveur.exe` (servidor
  dedicado, en su consola), en lugar de `jugar.bat`, `jugar_dx.bat` y `galaxy55-serveur.bat`, que se quedan en el repositorio
  para abrir lo que se compila (PR 156 y 176). Si el servidor no puede arrancar (puerto ocupado...), su consola se queda
  abierta con el error.
- Un kube misterioso (bloque desconocido) conserva su nombre al romperlo; una partida de un generador más nuevo avisa antes de
  abrirse (antes se generaba sin decir nada con el de esta versión); una nave que nunca se ha pilotado ya no cambia de sitio si
  cambia el terreno, porque su sitio se guarda en el primer aterrizaje (PR 175).
- Multijugador, respecto a las versiones de prueba (PR 160, 165 y 175): la puerta blindada girada y los cuadros girados se ponen
  en supervivencia; el límite de licencias se aplica y el mapa muestra todos los planetas compartidos; Menú principal, Salir o
  cerrar la ventana cierran la sesión después de guardar (una partida sola jugada después ya no se guardaba en su archivo); un
  emoji en el pseudo, el chat o un nombre ya no cierra el servidor ni el juego; ya no echan del servidor girar mucho rato hacia el
  mismo lado (con el mando), pilotar la nave ni un contenedor de muerte que no cabe en el inventario o recién aterrizado; el
  servidor ya no se para por un error en un mensaje, en su base de datos o en un archivo, y sus kubes del editor ya no cambian
  cuando el juego tiene bloques nuevos; "Sí" a la pregunta del tutorial lo empieza de verdad; el turbo minero funciona; al romper
  un bloque caen las lianas, las cortinas de hojas y las ventanas de encima y los líquidos corren, como en solo; una identidad
  que no se puede leer ya no se sustituye sin avisar.
- Paquetes (PR 156 y 175): el zip de Windows trae el servidor dedicado; Linux tiene su zip (`-linux`), con HashLink 1.16 y SDL3
  en su carpeta `hashlink` (nada que instalar en Linux de 64 bits con glibc 2.35 o más nuevo), y macOS el suyo (`-mac`), con el
  código C y `compilar.sh`, que hace una vez "Galaxy 55.app" en el Mac. Un workflow de GitHub Actions hace además una app de
  macOS autónoma (procesador Apple) en cada etiqueta `v*` y la añade a su release si ya existe.
- Banco de pruebas (PR 156-175): pruebas sin pantalla de la red (mundo, objetos, economía, nave, hangar, cometas, tutorial,
  kubes y resistencia) y del cifrado, `port/dev/multirun.ps1` para abrir varias partidas a la vez y guiones `port/dev/mp_*.txt`;
  `--date=AAAA-MM-DD` para los eventos del calendario; el comprobador de planetas cuenta los líquidos parados (`--liquidos`).

## v0.9 — pre-release
- PRs 130-139 acoplados: contrato especial el primero en Contratos (130), Contenedor ESCorp con arrastrar y soltar (131),
  almacén de la nave en el ordenador de a bordo (132), al morir lo que llevas queda en un contenedor y opción para quitarlo (133),
  los clics fuera de una ventana ya no llegan al menú de debajo (134), cristales verdes de bonus y demás bloques de carga en la
  paleta creativa (135, 136), rueda del ratón en bucle (137), la pila tirada de bloques de carga se puede recoger (138) y menú
  "Contactar con la ESCorp" con Comerciar, contratos y mejoras (139). Todo añadido o cambio del port.
- Ordenador de a bordo (cambio del port, al acoplar 132 y 139): Almacén queda como botón propio y Comerciar y Contratos pasan al
  submenú de la ESCorp.
- **Nuevo generador de planetas** (cambio del port, PR 143 y 146): sigue los pasos del original, pero cada paso, cada estructura
  y cada bonus tienen su propio azar, y las estructuras se ponen por regiones en un orden fijo; así, una estructura nueva solo
  cambiará el planeta dentro de su caja, y cada planeta recuerda la versión del generador con la que se visitó por primera vez.
  Los planetas ya no son idénticos a los de la versión Flash. **Las partidas de antes cambian**: sus planetas se generan con el
  generador nuevo, lo construido sigue ahí, pero el terreno de alrededor puede cambiar (agujeros, bloques que flotan o quedan
  enterrados); la lista las marca como "Partida antigua" y avisa al abrirlas.
- **Partidas en archivos `.g55`** (cambio del port, PR 146): cada partida es un solo archivo en `saves`, que guarda los bloques
  por su nombre. Una partida con bloques de una versión más nueva ya no pierde nada: se ven como kubes misteriosos y se guardan
  tal cual (antes se borraban, con una copia). Ocupa mucho menos (una partida de prueba pasa de 791 KB a 1,9 KB) y se guarda y
  se lee más deprisa; el archivo anterior solo se sustituye cuando el nuevo está entero (si el juego se cierra a mitad, queda el
  anterior). Las partidas `.json` de antes se convierten al jugarlas, y el `.json` y su miniatura pasan a `saves/backups`. Una
  partida que no se puede leer sale como "Partida ilegible".
- **Cuadros** (añadido del port, PR 141): los 16 cuadros de CroqueMotel (Motion Twin) están en la paleta creativa. Un cuadro es
  una placa fina pegada a la pared que se apunta, girada hacia el jugador; en el suelo o en el techo no se pone. Deja pasar la
  luz, el agua y la lava lo rompen y, si se quita su pared, cae con su bloque. El editor de kubes tiene una forma nueva,
  "Cuadro (en la pared)", con tres modelos.
- **Kubes del editor en tu mundo** (añadido del port, PR 129): en una partida creativa, los `.kube` de la carpeta `kubes` (hechos
  en el editor de kubes o dejados ahí) salen al final de la paleta, con una esquina cian, y se ponen y se rompen como los demás
  bloques, con todas las formas del editor (también la puerta que se abre y el plano que gira). Hasta 128 por partida. Un kube
  retocado se ve nuevo al volver a cargar la partida; uno borrado pasa a kube misterioso y vuelve con su archivo. Las partidas de aventura no los cargan y en el
  hangar no se pueden poner.
- **Versión de cada partida** (añadido del port, PR 127): la lista de partidas muestra, abajo a la derecha, la versión del juego
  que creó la partida y la que la guardó por última vez ("Versión 0.8.1", o "Versiones 0.7 a 0.8.1" si no coinciden; "?" para
  una partida de antes de este cambio).
- Andando se suben las planchas sin saltar (cambio del port, PR 140; en el original paraban como un muro): Plancha de madera,
  Plancha blindada, y una plancha y después un bloque entero en dos pasos. La vista sube con suavidad. Un bloque entero, o una
  plancha bajo un techo sin sitio para la cabeza, siguen parando.
- Carga más rápida (PR 146): el planeta se genera 2-3 veces más deprisa y en segundo plano, sin parones de 0,5-1 s en la pantalla
  de carga, y la malla de un planeta grande se sube en 0,2-0,8 s (antes 2,6-3,7 s).
- El mapa de estrellas se abre sin congelar el juego (PR 144): al despegar se paraba unos 9 s; ahora la pantalla de carga sigue
  respondiendo y su barra avanza mientras se dibujan los fondos (8-12 s en el PC de pruebas). Entrar en un sistema tarda
  también menos (unos 130 ms, antes 200).
- Con una Intel HD 4600 en Linux (Mesa), las cascadas y las gemas ya no son invisibles ni se ven negras, el vidrio ya no
  muestra solo su marco y el menú principal se dibuja (PR 126 y 128, comprobado en el PC afectado). Las estrellas tienen el
  mismo aspecto.
- El agua ácida vista de refilón ya no se cubre de rayas finas, como de lluvia (PR 148): de refilón, el agua toma el color medio
  de su textura; vista desde arriba no cambia. Las demás aguas pierden también su moaré a lo lejos.
- Editor de kubes: el `datagen.txt` ya no da precio a las variantes de una puerta (girada, abierta) ni de un plano (girado),
  que así no salen en la paleta creativa, como las puertas y ventanas del juego (PR 142).
- En francés, la opción "Equipo al suelo" se llama « Dépôt de l'équipement à la mort » (antes « Équipement à terre », PR 147).
- Banco de pruebas (PR 145 y 146): `port/dev/runall.ps1` pasa todos los guiones y compara dos compilaciones; los guiones buscan
  lo generado (`find`) en vez de usar coordenadas fijas; las pruebas ya no se paran en su primer fotograma.

## v0.8.1 — pre-release
- **Pantalla de inventario** (añadido del port, PR 125): en aventura, I (o R3) abre un panel con las 10 casillas de la barra:
  arrastrar, partir montones, tirar fuera del panel, como en Minecraft. En creativo, I sigue abriendo la paleta.
- **De creativo a supervivencia** (añadido del port, PR 121 y 125): una partida creada en creativo puede pasar a supervivencia y
  volver (botón en la paleta y en la pantalla de inventario). El modo se guarda con la partida.
- **Buscar en la paleta** (añadido del port, PR 122): un campo en la paleta creativa filtra bloques y kubes por su nombre.
- **Contrato especial de la ESCorp** (añadido del port, PR 123): una vez por partida, 16 de Tierra roja dan un Contenedor ESCorp,
  sin límite de tiempo. Nuevo paso "Contratos" en el tutorial.
- El visor del casco sigue el tamaño de la ventana al cambiarla con el ordenador de a bordo, la pausa o un panel abiertos (cambio
  del port, PR 120); antes quedaban bandas oscuras o los bordes fuera de la pantalla.
- La paleta creativa ya no muestra dos veces el Agua ácida (PR 124).
- **Teclas a tu gusto** (añadido del port, PR 118): Opciones > Controles > Personalizar teclas. 28 acciones, hasta 4 teclas o botones
  del ratón cada una; avisa en rojo si una tecla ya la usa otra acción y hay un botón para volver a las de siempre. Se guardan en
  `settings.json`. Las ayudas en pantalla y el tutorial muestran las teclas elegidas. Esc, las teclas de los menús, la rueda y el
  mando no cambian. La opción "A/D y flechas" pasa a llamarse "Izquierda y derecha".
- **Marco de selección** (añadido del port, PR 117): nueva opción en Opciones > Interfaz para quitar el marco naranja del bloque
  apuntado. Viene activada.
- **Más de 255 bloques distintos por mundo** (cambio del port, PR 116): cada celda guarda su bloque en dos bytes. Ya no hay bloques
  que no se puedan poner por falta de sitio. Las partidas guardadas no cambian. El mundo ocupa el doble de memoria.
- El kube invisible se ve translúcido cuando está tirado en el suelo y en la mano (cambio del port, PR 119); antes no se veía.
- Repositorio: se borró la rama `port-hashlink`, que era una copia de `main`. Todo el trabajo está en `main`.

## v0.8 — pre-release
- **Kubes de Kube** (añadido del port): los 77 bloques de Kube (Motion Twin, 2010) están en el juego como bloques enteros,
  con sus texturas, su luz y su transparencia, en la paleta creativa y en la Base de datos ESCorp. El agua y la lava de Kube
  corren por sus caras como en Kube, pero no fluyen ni hacen daño. Cada uno está también en `port/kubes` como archivo `.kube`
  para retocarlo en el editor de kubes. Un mundo solo guarda 255 bloques distintos: si uno nuevo ya no cabe, no se pone y no
  se gasta.
- **Anomalía invisible** (añadido del port): en 1 de cada 8 planetas normales, más o menos (no en los cometas), flota a 10-20
  bloques del suelo un cubo de 4x4x4: 8 Cofres de Kube rodeados de kubes Invisibles. El kube invisible se ve como el cielo de
  detrás y tapa lo que hay más lejos; a través del vidrio blindado oscuro o del hielo negro se ve como bajo una luz negra, con
  los bordes en azul. La Base de datos ESCorp la cuenta como anomalía (se identifica al pasar por debajo o al lado). Los
  planetas sin ella no cambian y las partidas siguen valiendo.
- **Gemas de Kube** (añadido del port): en el sintetizador, un Cofre de Kube da al azar un Rubí, un Zafiro, una Esmeralda o
  una Amatista (antes de fabricarlo se ve un Kube misterioso); 8 gemas iguales dan una Sombra y 8 Sombras un Teletransporte,
  que de momento no hace nada. En la Base de datos, la receta del cofre muestra sus cuatro resultados posibles.
- **Vidrio blindado de color** (añadido del port): un vidrio blindado con una gema encima da un vidrio blindado rojo (Rubí),
  azul (Zafiro), verde (Esmeralda) o rosa (Amatista). Son bloques de la nave, más claros que el vidrio blindado oscuro y, a
  diferencia de él, no dejan ver los kubes invisibles. El robot comerciante los compra a 100 y no los vende.
- **Tienda de la nave nodriza** (añadido del port): el puesto del robot comerciante está en el centro del hangar, entre las
  dos filas de bahías (antes en la proa, lejos de todo). Es un puesto abierto, hecho con bloques de la nave, con una pared
  que no se ve sobre el mostrador. Ya no hay ordenador: el robot se gira hacia ti y, al hacer clic en él, se habla con él en
  una ventana como la de los contratos: 1. comerciar (la tienda), 2. charlar (consejos, rumores y chistes de robot) y
  3. adiós, con las teclas de número, el ratón, las flechas o el mando. Durante el tutorial no se puede comerciar.
- Una partida guardada dentro de la nave nodriza se carga dentro, donde estabas (antes se abría en el mapa de estrellas).
- Sintetizador (cambio del port): las recetas dan más. La madera (también la de Grozarb y la escarchada) da 4 tablas (antes
  2), 4 tablas en cuadrado dan 4 planchas de madera (antes 1) y muchas recetas dan 2 en vez de 1 (vallas de madera, pilares,
  zócalo de piedra, cortina de hojas, vidrio, puerta y plancha blindadas, conglomerados...).
- Recetas y bloques nuevos (añadido del port): **pilar de piedra** (2 piedras una sobre otra) y **zócalos de volcanita, de
  roca ácida y de escarcha** (8 de su roca en dos capas de 2x2), 2 por receta. La **cantina de ESCorp** se fabrica con 8 de
  hierro en dos capas de 2x2 y sale en la paleta creativa (antes no había manera de tenerla). El tronco de lunimosa se hace con
  2 lunimosas muertas (antes 2 rocas lunares), que siempre se sueltan, así que la receta sirve en aventura.
- Robot comerciante (cambio del port): lo que se fabrica con lo que él vende ya no se revende por más de lo que cuestan sus
  ingredientes (tablas a 3, vidrio a 4, lux y linterna a 12, blindaje y vidrio blindado a 100...). Las cargas de citronox
  cuestan 20 (antes 120), el motor espacial 1000 y la cantina de ESCorp 400. Ya no vende, aunque los sigue comprando, los
  muros y zócalos, los pilares, las piezas de la nave (queda el aluminio para fabricarlas), los minerales y cristales que se
  encuentran, lo que solo dan las anomalías y otras cosas raras. Ni vende ni compra los kubes, los bloques especiales (salvo
  el motor espacial y la cantina), el citronox seco ni los fragmentos de cristal azul.
- **Contratos de la ESCorp por partes**: con solo parte de los bloques, "Dar" entrega los que lleves y el contrato queda en
  curso arriba del panel. Ya no caduca con el tablero, se completa cuando quieras y la recompensa entera se cobra con el
  último bloque. Ocupa una línea del tablero (con 3 en curso, está lleno). "Abandonar" pide confirmación: los bloques dados
  se pierden y no se cobra nada. Se guarda con la partida.
- Base de datos ESCorp: los kubes siguen un orden más cercano al original: primero los de los planetas, planeta por planeta
  (en el orden de la pestaña Espacio), luego los de los cometas y los de las anomalías, los fabricados en el orden de sus
  recetas, los especiales y los kubes. Las recetas van por material: madera, piedra, nave, vidrio y luz, conglomerados,
  hierro y aparatos, cargas.
- Editor de kubes: un botón junto a "Girar solo" muestra un bloque de 2x2x2 o de 3x3x3 del mismo kube, para ver cómo se
  juntan sus caras. La rueda del ratón acerca hacia el punto bajo el cursor (de 50 % a 600 %), y + y - del teclado numérico,
  hacia el centro. Al arrastrar la vista, el kube gira hacia donde va el ratón (antes al revés). El vidrio y el hielo se ven
  como en el mundo, solo con las caras de delante (antes las de detrás salían por encima).
- Los iconos de los bloques se ven lisos en toda la interfaz (barra del inventario, paleta, cofre, tienda, contratos, editor
  de kubes), como en la Base de datos: ya no saltan píxeles ni salen dentados en una ventana pequeña, y los translúcidos
  (vidrio, hielo, agua, arena movediza, pantalla blindada, campo de fuerza...) ya no se ven huecos ni oscuros.
- El fundido de pantalla de la bomba exótica ya no parpadea (cambio del port, por las personas con epilepsia): en una cadena
  o con varias bombas seguidas se alarga en vez de volver a empezar y sube otra vez como mucho una vez por segundo (antes,
  hasta 15-17 destellos rojos y blancos por segundo). El daño y el temblor no cambian.
- Cargar una partida guardada por una versión más nueva, con bloques que esta no conoce, ya no cierra el juego: pregunta
  antes y, si se acepta, guarda una copia en `saves/backups`, borra esos bloques y dice lo que ha borrado y dónde está la copia.
- La versión DirectX ya no se cierra al abrir la Base de datos ESCorp con algo nuevo dentro.
- Al llegar a un planeta, la escena ya no debería parpadear unos segundos en algunos PC (por confirmar en uno donde pasaba):
  los iconos de reserva de la Base de datos se terminan en la pantalla de carga. El juego escribe `gpu.txt` (tarjeta gráfica
  y controlador) en su carpeta de datos, para adjuntarlo al avisar de un fallo de dibujo.
- En francés, la cantina se llama "Conteneur ESCorp" (antes "EScorp").
- `jugar.bat` y `jugar_dx.bat` (al compilar) encuentran también `hl.exe` directamente en `tools-portable\hashlink`.

## v0.7 — pre-release
- **Base de datos ESCorp** (añadido del port), en el ordenador de a bordo, con tres pestañas: el **Kubindex**, con todos los
  kubes del juego por categorías (apuntar uno con el láser lo localiza; tenerlo en el inventario lo recupera, con las veces
  que se ha puesto, roto y fabricado, las recetas que lo dan y las que lo usan); **Espacio**, con los tipos de planeta y de
  cometa explorados y las anomalías cruzadas; y **Recetas**, que se descubren al recuperar uno de sus kubes. Un aviso arriba
  a la derecha dice lo nuevo y las fichas nuevas llevan una marca hasta mirarlas. Se abre al instante. En creativo se sabe
  todo; en el tutorial se abre después de fabricar el blindaje.
- **Cometas** (añadido del port): mundos pequeños que visitan los sistemas solares un tiempo (en cada franja de 2 horas, cada
  sistema tiene 1 posibilidad entre 6). Escanear uno es aterrizar, sin gastar licencia. El amarre está contado (de 1:30 a
  15:00 según la velocidad de la nave; el tiempo solo corre abajo) y, al acabarse, se vuelve a la nave. Al despegar se
  pierde. El cometa calcinado tiene roca de cráter de meteoritos, escombros calcinados, vetas de eterium con meteoritos de
  eterium y lava, sin agua.
- Sin parones al aparecer el menú de inicio, en las pantallas de carga, al llegar a un planeta ni al cargar la nave nodriza
  (antes, hasta casi un segundo, y unos 6 s la primera visita a la nodriza).
- Caer en la arena movediza: al tocarla se recibe el golpe de la caída, como en el suelo, y la arena para la caída (cambio
  del port: en el original el daño llegaba al final, el de toda la caída).
- Un bloque roto en la zona del sintetizador o en el hangar se suelta siempre, aunque en otro sitio solo se suelte con
  suerte; un suelto enterrado bajo bloques puestos sale por un lado en vez de acabar en el techo de la nave (cambios del port).
- Fuera del planeta principal, el ordenador de a bordo ya no ofrece "Pilotar la nave" (antes salía y avisaba al pulsarlo).
- Las felicitaciones del final del tutorial se van al despegar y duran 12 s (antes 16): ya no vuelven en el planeta
  siguiente, seguidas de "este es tu planeta principal".
- Editor de kubes: en francés, la ayuda vuelve a decir "enregistrer" para Ctrl+S.
- Con la base de datos ESCorp abierta ya no se ve la ayuda de las teclas detrás de sus pestañas.
- **Editor de kubes** (añadido del port): en el menú de inicio, debajo de Nueva partida. Se dibujan las caras de un bloque
  píxel a píxel en una de las formas que ya dibuja el juego (cubo, cubo de 6 caras, caja, puerta, planta, panel, columna...),
  se ve girar en 3D y se guarda como archivo `.kube` en la carpeta `kubes` de los datos del juego para enviárnoslo. Se puede
  partir de cualquier bloque del juego.
- El ordenador del sintetizador se usa también con un bloque en la mano y con el clic derecho (cambio del port).
- Dos clics rápidos ponen los dos bloques (cambio del port: el original no ponía el segundo si llegaba antes de 0,47 s).
- Durante el tutorial el sintetizador solo fabrica aluminio y blindaje: ya no se puede gastar el aluminio en otra receta y
  quedarse atascado.
- En el tutorial sale la flecha verde hacia el planeta del aterrizaje de emergencia.
- Al abrir el ordenador de a bordo o el menú de pausa, el puntero va al centro de la ventana.
- La ventana del juego se abre ya con su tamaño y su título (antes se veía un momento pequeña).
- La hierba roja alta ya no suelta trozos blancos al romperse.
- El suelo bajo bloques parciales juntos (p. ej. cuatro lingotes de hierro o aluminio en la nave) ya no se ve negro (cambio
del port: en el original esos bloques no dejan pasar la luz; paredes y techos siguen igual).
- Editor de kubes: un kube llamado como un nombre reservado de Windows (con, aux, nul...) ya se puede guardar.
- **Licencias de exploración de la ESCorp** (añadido del port; en el original las llevaba el servidor): en aventura, escanear
  un planeta gasta una licencia, 4 en total (1 principal y 3 de exploración); en creativo no hay límite. El primer planeta
  escaneado es el principal (con tutorial, el suyo). **Solo se pilota la nave sobre el planeta principal**: en los demás, el
  ordenador de a bordo no ofrece "Pilotar la nave". Allí, "Licencias de exploración" muestra las licencias y deja cambiar de
  planeta principal (gratis la primera vez, luego 1000 créditos y 24 horas reales entre cambios); en el mapa, "Abandonar"
  libera la licencia de un planeta. Las partidas anteriores dan licencia a los planetas visitados y el de salida es el principal.
- El volumen de Opciones ya se aplica a los sonidos (a 0 no suena nada).
- La cascada se ve detrás del cristal; la cámara ya no se mete en el bloque de arriba al subir por una cascada.
- Se pone un bloque sobre la hierba alta (se pisa) y la sombra de colocar solo sale donde se puede poner.
- Los bloques soltados ya no tiemblan en el suelo; las hierbas sueltan su propia hierba.
- La nieve solo cubre bloques en el planeta nevado y a cielo abierto.
- La niebla depende de la distancia y no cambia al girar la cámara.
- El ordenador de a bordo, la tienda, los contratos y las licencias ya no paran el juego (se sigue curando en la nave).
- El robot comerciante ya no salta con la nave al entrar en un sistema; el juego ya no se cierra al abrir el mapa en un PC lento.
- Botones del ordenador de a bordo sin las notas entre paréntesis.
- Los bloques parciales junto a un neón vuelven a verse iluminados; la nave se sigue viendo al cruzar el borde del mundo.

## v0.6 — pre-release
- Repositorio: se quitan de `main` los archivos que solo compilaban la versión Flash (`client*.hxml`, `build.bat`/`build.sh`,
  los SWF de `release/`, `libs/heaps` y `libs/format_old`). Siguen intactos en la rama `flash`. El juego no cambia.
- **Pilotar la nave** (añadido del port): en el ordenador de a bordo, "Pilotar la nave" la mueve sobre el planeta con WASD o la
  palanca izquierda (el ratón o la palanca derecha giran la cámara) y E, Esc, B o Start la dejan allí. Siempre a la misma
  altura y sin gasto; acelera y frena con suavidad, gira hacia donde va y se inclina en las curvas, y al dejarla frena, se
  endereza y aterriza sola. El haz de luz marca dónde quedará: a toda velocidad se desvanece y vuelve al ir
  despacio, al pararse y al aterrizar. Solo en los planetas jugables: no en la nave nodriza, el hangar ni
  durante el tutorial. El sitio se guarda por planeta, también a mitad del vuelo; las partidas anteriores no cambian.
- De **Cornor923** (¡gracias!, PR 60-63):
  - **Contratos de la ESCorp** (añadido del port; en el original los hacía el servidor y se perdieron): botón "Contratos
    (ESCorp)" del ordenador de a bordo con 3 contratos para entregar bloques a cambio de créditos (uno de base de los bloques
    triviales del original y dos encargos). El tablero es el mismo para todos y cambia cada 30 minutos de hora real; lo
    entregado se guarda con la partida. Se configura en `contracts.json` sin recompilar. Desactivado durante el tutorial. Los
    créditos de salida bajan de 500 a 200 y la ESCorp los envía al acabar el tutorial (0 mientras dura).
  - La lava hace explotar la bomba antigua (cambio del port: el original la rompía y la soltaba, como sigue haciendo el agua).
  - Con un bloque en la mano se pone delante de plantas, modelos y bloques parciales (antes no se podía), y las hierbas y
    estalactitas se pisan al poner, como en el original.
  - Desde dentro de la nave, el marco de una ventana ya no se pisa con un neón pegado por fuera (cara trasera oculta, como el original).
- Arreglos de fallos encontrados por **Sekhmet**: poner un bloque encima de la capa más alta ya no lo gasta sin ponerlo; con la
  cabeza dentro de una fuente de cascada o de arena movediza se puede apuntar y excavar lo de delante, como en el original; la
  arena movediza, el hielo y el cristal ya no se ven huecos junto a una cascada (cambio del port).

## v0.5 — pre-release
- Arreglos de Cornor923 (¡gracias!), integrados desde sus PR 17-30 (cambio del port): sin gasto de oxígeno bajo el agua en
  creativo; el hielo junto al agua ya no se corta en triángulos visto desde abajo; la ayuda de la paleta creativa cabe en su
  panel y no hay bloque marcado al abrirla; sin banda sin agua bajo un bloque en el mar con olas; tras morir te quedas en la
  nave (también al cargar una partida guardada con 0 de vida); sin daño en el hangar; los intercambios con el robot no se
  pierden al guardar en la nave nodriza y se cuenta el tiempo de juego allí; en el mapa, la nave tiene los mismos colores en
  todos los planetas, conserva su rumbo al pararse y se centra según la nave del hangar.
- Del original, traído por **Cornor923** (¡gracias!, PR 31-51):
  - la cámara y el HUD tiemblan al romper bloques y al aterrizar;
  - el turbo minero funciona (potencia 3 a menos de 15 bloques, con su icono en el HUD);
  - en tu nave recuperas vida poco a poco;
  - la bomba exótica explota al activarla (y hace estallar las bombas que alcanza);
  - Mayús+K funde a blanco unos 3 segundos y te deja en la nave con la vida y el oxígeno llenos;
  - la vista baja al morir, sube con Mayús+K y el teletransportador, y se agacha un poco al recibir un golpe;
  - bajo el agua el campo de visión se estrecha y el cielo toma el color del líquido, sin estrellas;
  - el nivel del mar baja un bloque cuando el agua que inunda huecos llena una capa del mar;
  - salen trozos del bloque en el punto donde da el láser;
  - el cielo estrellado del original en los planetas, que gira al andar;
  - texturas con mipmaps: el paisaje lejano ya no parpadea (cambio del port: las plantas no se borran de lejos);
  - marco de selección visible, bloques soltados del tamaño del original, iconos y barra de carga del planeta como el original;
  - F2 guarda una captura sin el HUD y F muestra u oculta las coordenadas y los FPS (ocultos al empezar);
  - el sonido de rotura suena una vez por cada bloque soltado, también en las cadenas;
  - la ventana de la cantina ya no para el juego y se cierra al alejarte;
  - el rayo de aterrizaje sigue el suelo bajo la nave (cavar o poner bloques debajo ya no lo deja flotando);
  - en el hangar: sin líquidos ni bomba, los soportes funcionan (una puerta o un neón sin apoyo se caen) y se excava más rápido
    y sin cargas (cambio del port).
- Más de **Cornor923** (¡gracias!, PR 52-59, cambio del port salvo lo marcado):
  - **menú de inicio nuevo**: Continuar abre la lista de partidas (jugar, renombrar, borrar); Nueva partida pide nombre,
    semilla y modo (Creativo: bioma y tamaño; Aventura: tutorial sí/no);
  - **tutorial guiado** (añadido del port) para las partidas de aventura nuevas, que empiezan en el espacio con el inventario
    vacío, como el original; se puede saltar desde la pausa o el ordenador de a bordo;
  - el ordenador de a bordo ya no tiene el atajo de prueba a la nave nodriza;
  - la flecha «<» de los selectores va a la opción anterior; la Ciudad muerta sale con su nombre y color en el mapa;
  - en creativo, una caída fuerte ya no hace temblar la pantalla como un golpe;
  - una puerta abierta de la nave ya no cuenta como agujero en el hangar y las puertas se guardan cerradas, como el original;
  - arreglos perdidos al integrar los PR 31-51 (icono del turbo con el temblor, ayuda de las órdenes de prueba, READMEs).

## v0.4 — pre-release
- **Vida y oxígeno**, como el original: las caídas fuertes, la lava, el agua ácida, el carbón ardiente y las hierbas ácidas
  hacen daño; bajo el agua se gasta el oxígeno y, sin él, te ahogas; las arenas movedizas también te ahogan; la planta y la
  caja de curación curan. Barras de vida y oxígeno abajo (solo se ven si no están llenas) y destello rojo o azul. Al morir
  vuelves a la nave con la vida llena, sin perder nada. En creativo no hay daño.
- Opciones separadas en secciones (General, Controles, Gráficos, Interfaz): todo junto ya no cabía.
- Plantas y demás modelos: se apuntan por lo que se ve (sus hojas, no toda la celda); con varias plantas juntas ya es fácil romper la que miras (cambio del port).
- **Olas del agua**, las del original; se pueden quitar en Opciones.
- Bloques parciales (placas, hierro, cofres…): luz por esquina como el original.
- Menú: un solo planeta de fondo pequeño; ya no da tirones mientras se genera.
- **Agua que fluye** (el `Process.hx` del original): el mar llena lo que cavas a su lado hasta su nivel; la cascada y la lava
  caen y se extienden y desaparecen sin fuente; la hierba se cubre y descubre; lo anclado y los detalles se rompen al quitar
  su apoyo. La cascada y el agua que pones bajan de altura en cada paso, con la superficie inclinada (añadido del port).
- **Robot comerciante en el mapa de estrellas:** viaja entre los sistemas del sector; al pulsarlo se para y te espera, y al
  acoplarte entras en su nave (la nave nodriza), con la tienda. Al salir vuelves al mapa. En el mapa, su nave tiene la forma
  de la nave nodriza vista desde arriba.
- **Despegar es salir del planeta**, como en el original: el planeta se descarga (sus cambios se guardan) y no queda nada
  dibujado detrás del mapa. Para volver, aterrizas. Si guardas o cierras el juego en el espacio (o dentro de la nave del robot),
  "Continuar" te devuelve al mapa donde estabas; la lista de partidas dice "En el espacio".
- Mapa de estrellas: Esc (o Start del mando) abre un menú de pausa (Reanudar, Opciones, Menú principal).
- **Flechas GPS** del original en el mapa: apuntan a los planetas que visitaste (y a sus sistemas) y al robot (en naranja).
- Opciones: sombra del bloque que vas a poner y nombre del bloque apuntado (pequeño, abajo a la derecha); los dos se pueden quitar.
- Modo creativo: las cuatro aguas (normal, oscura, ácida y de invierno) están en la paleta.
- Arreglos de **Cornor923** (¡gracias!): la roca madre (capa 0) se dibuja y se puede construir encima; el menú principal se
  pega a los bordes en ventanas anchas; el sintetizador gasta primero los bloques del inventario y deja la zona como plantilla
  (como el original); el juego se abre como `galaxy55.exe`, con su icono (Discord ya no dice "Half-Life"); el agua y el hielo
  se dibujan en el orden correcto; ya no se ponen bloques dentro de una fuente de cascada ni en arenas movedizas; los fondos
  de la tienda, el cofre, la paleta y el mapa tapan toda la ventana; textos centrados en los botones del mapa y sin pisar el
  botón Cerrar; nombres para muchos bloques que no lo tenían (variantes con nieve, cargas, plantas, cristales de bonus).
- El bloque en la mano ya no tiembla al andar.
- Arreglos reportados por Sekhmet (¡gracias!): atajos de teclado (Tab excava y 1-0 son las 10 casillas), se pueden poner
  bloques bajo el agua, no nieva bajo techo ni en cuevas, el hielo ya no suelta un bloque al romperlo, sombra del bloque que
  se va a poner, nombre del bloque apuntado y el congelador vuelve a congelar el agua y la lava cercanas.
- Linux: los zips usan `/` en las rutas (antes salían archivos con `\`); pasos de Linux de Sekhmet en el `LEEME` del zip.
## v0.3.1 — pre-release
- Opciones: sincronización vertical (VSync) y límite de FPS (30, 60, 120, 144, 240 o sin límite).
- Arreglos de **Cornor923** (¡gracias!): el velo del agua y los fondos de los menús cubren ventanas más anchas que 16:9,
  sin manchas oscuras a través del hielo, la cabeza ya no se mete en los bloques al caer o flotar, `jugar.bat` usa
  `hlw.exe` (sin consola) si está, y README en francés.

## v0.3 — pre-release
- Hangar: rehaz tu nave bloque a bloque, como en el original; se sale por el teletransportador para guardarla.
- Tienda: compra y vende bloques con créditos, al robot comerciante.
- Sonido: los 12 efectos del original (pasos, salto, aterrizaje, caída fuerte, jetpack, láser, romper y recoger bloques).
- Punto de mira fijo en el centro de la pantalla.
- Nombres de los bloques completos en español, inglés y francés (antes salían en español o mezclados).
- Cofres: un toque los abre y mantener el láser los rompe (lo que tenían cae al suelo). En tu nave, el ordenador y las
  puertas no se rompen.
- Creativo: paleta con mando (R3), copiar el bloque apuntado (L3 o clic central) y dos bloques nuevos, blindaje
  amarillo y negro, para franjas de peligro.
- Nave nodriza: cielo de espacio profundo (Vía Láctea, nebulosas, miles de estrellas y galaxias lejanas), plazas con
  borde de franjas de peligro y editor (`editar_nodriza.bat`).
- Menos tirones al romper o poner bloques, sobre todo en la nave nodriza.
- El rayo del teletransporte a la nave ya no desaparece con la niebla del invierno.
- Arreglos reportados por Sekhmet (¡gracias!): dentro de un líquido la pantalla y la niebla toman su color, como en el
  original (la arena movediza ya no parece transparente); no nieva bajo el agua; el agua tiene caras laterales; el hielo
  sumergido queda detrás del agua; textos del mapa de estrellas traducidos.
- Nombres originales de los biomas en francés (Terres Rouges, Rocaille sombre, Sables arides), encontrados por Sekhmet
  en la antigua Twinpedia.
- Versión DirectX opcional (`haxe port\game_dx.hxml`, `jugar_dx.bat`), además de la de OpenGL.
- Nave nodriza: indestructible, mejor iluminada, puertas cerradas, campos de fuerza láser en los hangares, 10 plazas
  marcadas, tu nave aparcada en la tuya (apareces dentro y su ordenador te devuelve), y una tienda con un robot
  comerciante animado en el túnel de entrada.
- Mando: cofres, tienda y cambio de casilla (LB/RB).
- El juego ya no se congela unos segundos al arrancar.
- `jugar.bat` funciona aunque el PATH tenga carpetas con paréntesis.

## v0.2 — pre-release
- Mapa de estrellas con las animaciones del original (entrar y salir de un sistema, hiperespacio, destellos, espera del
  servidor), fondo común con remolino; el sistema se genera en segundo plano y ya no se congela.
- Bloque elegido en la mano y partículas al romper, copiados del original.
- Ciudad muerta elegible en Nueva partida.
- Arreglos: borrar partida, quitar la fuente de cascada en la nave, giro de los sueltos, nieve dentro de la nave.
- Cambios respecto al original: el sintetizador gasta los bloques de su zona; hierbas y estalactitas rompibles; curvatura
  al 60 %; montículos de nieve con planta escondida como la nieve; acercamiento al planeta al entrar.

## v0.1 — pre-release
Primera versión nativa publicada: menús y partidas guardadas, planetas idénticos a los de Flash, excavar/colocar/jetpack,
modo creativo, nave (teletransportador, puertas, sintetizador con recetas originales, ordenador), mapa de estrellas
(sector, sistemas, escaneo y aterrizaje; el universo forma parte de la partida) y paquete portátil con `jugar.bat`.
Fallos conocidos: [`ERRORES.md`](ERRORES.md).

La versión Flash anterior tiene sus propias novedades en [`docs/flash/CHANGELOG_flash.md`](docs/flash/CHANGELOG_flash.md).
