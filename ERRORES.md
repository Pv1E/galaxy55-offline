# Errores conocidos (versión nativa)

[English: `BUGS.md`](BUGS.md) · [Français : `BUGS.fr.md`](BUGS.fr.md)

Si encuentras uno que no está aquí, abre un *issue* con lo que hacías y, si puedes, una captura.
Los que están **arreglados** se mueven al final. Los detalles técnicos están en [`port/RESUMEN.md`](port/RESUMEN.md).

## Abiertos

| # | Dónde | Qué pasa |
|---|---|---|
| 4 | Luz | **Por comprobar jugando:** los bloques parciales (placas, hierro, cofres…) ahora toman la luz de cada esquina de las celdas vecinas, como el original (`Builder.addCustomQuad`); antes toda la cara tenía una sola luz. Los modelos ya usaban la luz del original. |
| 8 | Invierno | Las **hojas del abeto** sueltan material; puede que en el original no. |
| 14 | Agua | **(¿Arreglar?)** Al abrir una cueva junto al mar, el agua entra y la llena de golpe a la misma altura que el mar, sin bajar mientras avanza. Ahora, como en el original (`net/Local.hx` y `SReduceWater`), el agua que entra cuenta y, cada vez que suma el volumen de una capa del mar (cientos o miles de bloques, según el planeta), la capa de arriba desaparece en todo el planeta: el mar baja un bloque. Una cueva pequeña no llega a tanto y se sigue llenando de golpe hasta el nivel del mar, como en el original. |

## Arreglados

- v1.0 (PR 150, 153, 156, 158, 160, 165, 166, 172 y 175): una fuente de lava de las grutas ya no se anuncia como Manantial subterráneo, de agua, en la Base de datos ESCorp; con el trackpad de un Mac, la Base de datos ya no vuelve arriba al bajar y la tienda, la paleta y la barra ya no cambian solas de página o de casilla; el agua vista a través de otra agua ya no cambia con el ángulo (partes pálidas o saturadas, cortes rectos en los bordes de los trozos, manchas en escalera en los bosques inundados); la base de un Cristal de hexalita y la planta de citronox de la Tierra glacial ya no se quedan flotando al picar el bloque de debajo (fallo del original); menos trabajo tras usar el sintetizador (partículas y mallas de la nave; la lentitud con una Intel HD 4600 en Linux, por confirmar); un kube misterioso conserva su nombre al romperlo; una partida de un generador más nuevo avisa antes de abrirse; una nave que nunca se ha pilotado ya no cambia de sitio si cambia el terreno; en multijugador, respecto a las versiones de prueba, la puerta y los cuadros girados se ponen en supervivencia, el límite de licencias se aplica, Menú principal cierra la sesión (la partida sola jugada después ya no se pierde), un emoji ya no cierra el servidor ni el juego y ya no echan del servidor girar mucho rato hacia el mismo lado ni pilotar la nave.
- v0.9 (arreglados por **Cornor923**, PR 126, 128, 134, 138, 142, 144, 147 y 148): con una Intel HD 4600 en Linux (Mesa), las cascadas, las gemas y el vidrio ya no son invisibles ni se ven negros y el menú principal se dibuja; un clic fuera de una ventana ya no llega al menú de debajo (detrás de Renombrar, un clic en otra partida la abría); una pila tirada de bloques de carga ya se puede recoger (antes se quedaba en el suelo hasta desaparecer); las variantes de puerta y de plano del editor de kubes ya no salen en la paleta creativa; el mapa de estrellas ya no congela el juego unos 9 s al abrirse; el agua ácida vista de refilón ya no se cubre de rayas finas; en francés, la opción "Equipo al suelo" dice cuándo se aplica.
- v0.8.1 (arreglados por **Cornor923**, PR 119, 120 y 124): el kube invisible se ve tirado en el suelo y en la mano; el visor del casco sigue el tamaño de la ventana con el ordenador de a bordo o un panel abiertos; el Agua ácida sale una sola vez en la paleta.
- v0.8 (arreglados por **Cornor923**, PR 96-112): los iconos de los bloques translúcidos ya no se ven huecos ni oscuros y ningún icono sale dentado en una ventana pequeña; el fundido de la bomba exótica ya no parpadea; la versión DirectX ya no se cierra al abrir la Base de datos ESCorp; una partida con bloques que esta versión no conoce ya no cierra el juego al cargarla; la escena ya no debería parpadear al llegar a un planeta (por confirmar); en la vista previa del editor de kubes, las caras de detrás del vidrio y del hielo ya no salen por encima y el kube gira hacia donde va el ratón; en francés, la cantina se escribe "ESCorp".
- v0.8: una partida guardada dentro de la nave nodriza ya no se abre en el mapa de estrellas.
- v0.7 (de **Sekhmet**, arreglados por **Cornor923**): el volumen a 0 ya no suena; la cascada se ve detrás del cristal.
- v0.7: el suelo bajo cuatro lingotes juntos en la nave ya no se ve negro (cambio del port).
- v0.7 (arreglados por **Cornor923**, PR 81-86): la hierba roja alta ya no suelta trozos blancos; el tutorial ya no se queda atascado si el aluminio se gasta en otra receta; sale la flecha verde del tutorial; la ventana ya no se ve pequeña al arrancar.
- v0.7 (arreglados por **Cornor923**, PR 87-94): caer en arena movediza ya no deja el daño de toda la caída para el final; un bloque que solo se suelta con suerte ya no se pierde al romperlo en la zona del sintetizador o en el hangar; un suelto enterrado en la zona del sintetizador ya no acaba en el techo de la nave; las felicitaciones del tutorial ya no se quedan en el mapa ni dicen "tu planeta principal" en otro planeta; sin parones al aparecer el menú, al cargar un planeta ni al cargar la nave nodriza; en francés, la ayuda del editor de kubes vuelve a decir "enregistrer".
- v0.6 (encontrados por **Sekhmet**, ¡gracias!): poner un bloque encima de la capa más alta ya no lo gasta sin ponerlo (no se apunta, como el original); con la cabeza dentro de una fuente de cascada o de arena movediza se apunta y se excava lo de delante (el original no cuenta la celda de la cámara); la arena movediza, el hielo y el cristal ya no se ven huecos junto a una cascada (cambio del port: su cara contra la cascada se dibuja, porque aquí la cascada baja de altura).
- v0.5 (#15, de **Sekhmet**): la nave ya no cambia de sitio al reabrir la partida. Hasta la v0.4 el sitio de aterrizaje se
  calculaba con los cambios del jugador: al cavar o construir donde aterriza, la nave salía en otro sitio y el jugador, guardado
  dentro, caía al suelo. Desde la v0.5 se calcula sobre el terreno original (comprobado con `port/dev/nave_sitio.txt`). Una
  partida de la v0.4 en la que la nave ya se había movido la ve volver una vez a su sitio de siempre al pasar a la v0.5.
- v0.5 (#10): los cristales sueltos (cargas) ya no se ven demasiado anchos: todo bloque suelto se dibuja a 0.3 de su tamaño, como el original (los modelos y los sprites iban a 0.6).
- v0.4: el menú usa un solo planeta de fondo, pequeño (antes tres grandes que cambiaban cada 22 s): ya no da tirones mientras se generan; queda uno de ~0,4 s al principio, cuando se dibuja el planeta por primera vez (#13). La cascada no se congela junto al hielo, solo con el congelador, como el original (#12, comprobado).
- v0.3 (encontrados y reportados por **Sekhmet**, ¡gracias!): la arena movediza y el agua ya no se ven transparentes desde dentro (velo y niebla del color del líquido, como el original); ya no nieva bajo el agua; el agua tiene caras laterales y de fondo; el hielo sumergido queda detrás del agua; los textos del mapa de estrellas salen en el idioma elegido.
- v0.4 (reportados por **Sekhmet**, ¡gracias!): el agua fluye (`WorldProcess.hx`, el `Process.hx` del original); se pueden poner bloques bajo el agua; ya no nieva bajo techo ni en cuevas; el hielo no suelta un bloque al romperlo (como el original); atajos de teclado (Tab excava y 1–0 son las 10 casillas; antes la última no tenía tecla).
- v0.4: el bloque en la mano ya no tiembla al andar; el resaltado de la paleta creativa ya no se queda pegado.
- v0.4 (arreglados por **Cornor923**, ¡gracias!, PR 17-30, cambio del port): sin gasto de oxígeno bajo el agua en creativo; el hielo junto al agua ya no se corta en triángulos visto desde abajo; la ayuda de la paleta creativa cabe en su panel y no hay bloque marcado al abrirla; sin banda sin agua bajo un bloque en el mar con olas; tras morir te quedas en la nave (también al cargar una partida guardada con 0 de vida); sin daño en el hangar; los intercambios con el robot no se pierden al guardar en la nave nodriza y se cuenta el tiempo de juego allí; en el mapa, la nave tiene los mismos colores en todos los planetas, conserva su rumbo al pararse y se centra según la nave del hangar.
- v0.4: el juego funciona también con DirectX (`port/game_dx.hxml`), útil donde no hay OpenGL 3.2 (p. ej. máquinas virtuales).
- v0.4: la capa 0 (roca madre) se dibuja, como en el original: el fondo de un hoyo excavado hasta ella ya no deja ver el vacío y el cielo bajo el planeta.
- v0.4: el sintetizador gasta primero los bloques del inventario, como el original: mientras el inventario los tenga todos, los puestos en su zona se quedan como plantilla y se puede fabricar la misma receta una y otra vez; si falta alguno, se gastan los puestos (se deshace el cambio de la v0.2).

- v0.2 (cambio respecto al original): los montículos de nieve con una planta escondida (`BWinterHidden`) se ven como la nieve, sin brillo propio.
- v0.2: borrar una partida desde el menú (botón Borrar y después elegir la partida; la confirmación ya no se abre dos veces).
- v0.2: ya no nieva dentro de la nave.
- v0.2: el mapa ya no se queda trabado al entrar en un sistema (se genera en segundo plano mientras viajas).
- v0.2 (cambio respecto al original): al entrar en un planeta la cámara se acerca a él en vez del fundido a negro, y el nombre sale una sola vez.
- v0.2: la fuente de cascada se puede quitar (se apunta igual que en el original).
- v0.2: partículas al romper un bloque; los bloques sueltos giran a la velocidad del original.
- v0.2: Ciudad muerta se puede elegir en Nueva partida (Shed todavía no).
- v0.2 (cambio respecto al original): la curvatura del planeta es el 60 % de la del original (se notaba demasiado, sobre todo en planetas pequeños).
- v0.2: se ve el bloque elegido en la mano.
- v0.2: mapa de estrellas con las animaciones del original: entrar y salir de un sistema (zoom, hiperespacio, destellos; la salida deja pasar el anillo y te saca al rato), escanear (fundido, nombre y barra) y aterrizar; fondo común con remolino.
- v0.2 (cambio respecto al original): el sintetizador gasta siempre los bloques puestos en su zona.
- v0.2 (cambio respecto al original): las hierbas del suelo y las estalactitas de hielo se rompen; dan hierba alta (33 %) o hielo (7 %), como las plantas y el hielo negro del original.

- Aparecía «en el cielo» al entrar en el sintetizador (no se ha vuelto a ver).
- Los bloques del sintetizador se duplicaban al colocarlos.
- Pantalla en negro al despegar hacia el mapa de estrellas.
- Volver de un planeta dejaba la nave fuera de su galaxia (ahora vuelve junto al planeta).
