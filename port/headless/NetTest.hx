import haxe.io.Bytes;
import Msg;
import NetClient.NetEvent;
import Transport;
import EscorpUpgrades;
import Common;
import DeathCause;
import Kubindex.KubOp;

/** Rejoindre: el sitio a pie que le llega al que va (SJoinSpot) */
typedef JoinSpotSeen = { x : Float, y : Float, z : Float, yaw : Float };
/** Rejoindre (NetTest.staffJoins): si ha llegado (SPlanetData) o no (SPlanetLost) y lo que ha llegado; early: el sitio antes que el terreno */
typedef StaffJoinResult = { ok : Null<Bool>, rights : Int, reason : String, spot : JoinSpotSeen, early : Bool };
/**
 * /join (NetTest.joinCmd): la linea que contesta el servidor (notice, "cmd.*", con sus valores args), o SJoinGo (go: a quien) o el
 * sitio a pie (spot, SJoinSpot); planet: tambien le ha llegado un terreno (SPlanetData)
 */
typedef JoinCmdResult = { notice : String, args : Array<String>, go : Int, spot : JoinSpotSeen, planet : Bool };

/**
 * Pruebas del multijugador sin ventana (anadido del port): mensajes (ida y vuelta de cada uno; mensajes rotos, cortos, al azar e
 * inflados que el lector rechaza sin reventar) y un servidor de verdad con varios clientes por TCP (127.0.0.1) y en memoria:
 * propietario, pseudos repetidos, chat (y su registro), ordenes de los gestionnaires, derechos aparte del papel (creativo,
 * licencias sin limite), contrasena, version distinta, clave del servidor cambiada (entera o huella corta de antes), misma
 * identidad dos veces, identite.g55 rota o ilegible (identityTest), trama alterada,
 * gestionnaires.txt y droits.txt editados a mano y descubrimiento en la red local; partida solo compartida (sharedWorldTest);
 * mundo, objetos, progresion, nave, hangar, cometas, mejoras de la ESCorp (upgradesTest), tutorial, kubes, tabla de nombres de
 * la base (dbNamesTest) y endurance.
 * mundo, objetos, progresion, nave, hangar, cometas, mejoras de la ESCorp (upgradesTest), tutorial, kubes, robustez del servidor
 * (robustnessTest) y endurance.
 * Sale con 1 si algo falla. hl port/out/net_test.hl [carpeta de datos temporal]
 */
class NetTest {

	static var fails = 0;
	static var server : GameServer;
	static var clients = new Array<TestClient>();

	static function check( name : String, ok : Bool, ?info : String ) {
		if( ok ) Sys.println("ok   " + name) else {
			fails++;
			Sys.println("MAL  " + name + (info == null ? "" : " (" + info + ")"));
		}
	}

	/** bombea servidor (sin el: uno de fuera, positionsRemoteTest) y clientes hasta que cond se cumpla (o pase el tiempo) */
	static function until( cond : Void -> Bool, secs = 5. ) : Bool {
		var t0 = haxe.Timer.stamp();
		while( haxe.Timer.stamp() - t0 < secs ) {
			if( server != null ) server.pump(0.01);
			for( c in clients ) c.pump();
			if( cond() ) return true;
			Sys.sleep(0.002);
		}
		return false;
	}

	static function secret( n : Int ) : Bytes {
		var b = Bytes.alloc(32);
		b.fill(0, 32, n);
		return b;
	}

	static function main() {
		// --triche: solo el anti-triche (ServerAnticheat)
		if( Sys.args().indexOf("--triche") >= 0 ) {
			// las reglas del port, como el servidor (ServerMain) y el juego: el radio del turbo minero, lo que sueltan los bloques
			PortRules.apply();
			ServerWorlds.fixedSeed = 4242;
			anticheatTest("port/out/net_test_triche");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo los anuncios de las anomalias muy raras (RareFind): hl port/out/net_test.hl --anomalias
		if( Sys.args().indexOf("--anomalias") >= 0 ) {
			ServerWorlds.fixedSeed = 4242;
			rareFindTextsTest();
			rareFindTest("port/out/net_test_anomalies");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo las cantinas de la nave (ShipChests): hl port/out/net_test.hl --cantinas
		if( Sys.args().indexOf("--cantinas") >= 0 ) {
			ServerWorlds.fixedSeed = 4242;
			shipChestsTest("port/out/net_test_cantinas");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo lo suelto a bordo y no recogido, que pasa al inventario al desconectarse: hl port/out/net_test.hl --sintetizador
		if( Sys.args().indexOf("--sintetizador") >= 0 ) {
			ServerWorlds.fixedSeed = 4242;
			shipLootTest("port/out/net_test_sintetizador");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo Rejoindre (y su sitio a pie): hl port/out/net_test.hl --rejoindre
		if( Sys.args().indexOf("--rejoindre") >= 0 ) {
			PortRules.apply();
			ServerWorlds.fixedSeed = 4242;
			messages();
			staffJoinTest("port/out/net_test_rejoindre");
			staffJoinSpotTest("port/out/net_test_rejoindre_sitio");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo el sitio en el planeta de otro jugador, que no pasa a la partida: hl port/out/net_test.hl --ajeno
		if( Sys.args().indexOf("--ajeno") >= 0 ) {
			ServerWorlds.fixedSeed = 4242;
			foreignPlaceTest("port/out/net_test_ajeno");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo la bajada del mar guardada por trozos en el servidor: hl port/out/net_test.hl --mar
		if( Sys.args().indexOf("--mar") >= 0 ) {
			seaDropSaveTest();
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo /join del chat de los administradores: hl port/out/net_test.hl --commandes
		if( Sys.args().indexOf("--commandes") >= 0 ) {
			PortRules.apply();
			ServerWorlds.fixedSeed = 4242;
			messages();
			joinCommandTest("port/out/net_test_commandes");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo las posiciones fuera del mundo (estado lejano, tirar y morir alli, filas guardadas fuera, un planeta que falla):
		// hl port/out/net_test.hl --posiciones
		// o contra un servidor de pruebas ya en marcha en este PC (el de Node: positionsRemoteTest):
		// hl port/out/net_test.hl --posiciones=127.0.0.1:PUERTO
		for( a in Sys.args() ) if( a == "--posiciones" || StringTools.startsWith(a, "--posiciones=") ) {
			PortRules.apply();
			if( a == "--posiciones" ) {
				ServerWorlds.fixedSeed = 4242;
				positionsTest("port/out/net_test_posiciones");
			} else {
				var hp = a.substr("--posiciones=".length), i = hp.lastIndexOf(":");
				positionsRemoteTest(i < 0 ? hp : hp.substr(0, i), i < 0 ? GameServer.DEFAULT_PORT : Std.parseInt(hp.substr(i + 1)));
			}
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo lo que manda quien dice estar fuera del planeta (hangar, nave nodriza: CWhere): hl port/out/net_test.hl --fuera
		if( Sys.args().indexOf("--fuera") >= 0 ) {
			PortRules.apply();
			ServerWorlds.fixedSeed = 4242;
			awayTest("port/out/net_test_fuera");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo la inactividad (ServerIdle, con un reloj falso): hl port/out/net_test.hl --inactividad
		if( Sys.args().indexOf("--inactividad") >= 0 ) {
			ServerWorlds.fixedSeed = 4242;
			messages();
			idleTest("port/out/net_test_inactividad");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo quien cambia las opciones del servidor (en el PC, el propietario; en Eternaltwin, como antes): --opciones
		if( Sys.args().indexOf("--opciones") >= 0 ) {
			serverOptionsTest("port/out/net_test_opciones");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo la sauvegarde d'equipement del planeta principal, que vale para los invitados: hl port/out/net_test.hl --sauvegarde
		if( Sys.args().indexOf("--sauvegarde") >= 0 ) {
			ServerWorlds.fixedSeed = 4242;
			sharedKeepTest("port/out/net_test_sauvegarde");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo las cesiones de planetas (una al dia por jugador que la recibe): hl port/out/net_test.hl --cesiones
		if( Sys.args().indexOf("--cesiones") >= 0 ) {
			PortRules.apply();
			ServerWorlds.fixedSeed = 4242;
			transferTest("port/out/net_test_cesiones");
			receivedAbandonTest("port/out/net_test_cesiones_abandono");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo lo que el servidor mira al romper, poner, tirar y en las cantinas: hl port/out/net_test.hl --acciones
		if( Sys.args().indexOf("--acciones") >= 0 ) {
			PortRules.apply();
			ServerWorlds.fixedSeed = 4242;
			actionsTest("port/out/net_test_acciones");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo la progresion (tienda del robot, tambien en la nave nodriza, y contratos): hl port/out/net_test.hl --eco
		if( Sys.args().indexOf("--eco") >= 0 ) {
			ServerWorlds.fixedSeed = 4242;
			econTest("port/out/net_test_eco");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo hospedar una partida guardada con el puerto ocupado (ServerFiles.hasPlayers): hl port/out/net_test.hl --hospedar
		if( Sys.args().indexOf("--hospedar") >= 0 ) {
			PortRules.apply();
			ServerWorlds.fixedSeed = 4242;
			hostPortTest("port/out/net_test_hospedar");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// lo que el servidor lleva el mismo de la partida (sin la que mandaba el juego): hl port/out/net_test.hl --partida
		if( Sys.args().indexOf("--partida") >= 0 ) {
			ServerWorlds.fixedSeed = 4242;
			serverRecordTest("port/out/net_test_partida_servidor");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// el mapa de estrellas en el servidor (CMap, ServerMap): hl port/out/net_test.hl --carte
		if( Sys.args().indexOf("--carte") >= 0 ) {
			ServerWorlds.fixedSeed = 4242;
			mapTest("port/out/net_test_carte");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// la vida en el servidor (CLife, ServerLife): hl port/out/net_test.hl --vie
		if( Sys.args().indexOf("--vie") >= 0 ) {
			ServerWorlds.fixedSeed = 4242;
			lifeTest("port/out/net_test_vie");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// el paso del tutorial (CTuto): hl port/out/net_test.hl --tuto
		if( Sys.args().indexOf("--tuto") >= 0 ) {
			tutoStepTest("port/out/net_test_tuto_paso");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// el sitio al volver, el ultimo que ha visto el servidor (ServerWorlds.keepPlace): hl port/out/net_test.hl --sitio
		if( Sys.args().indexOf("--sitio") >= 0 ) {
			placeTest("port/out/net_test_sitio");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// la Base de datos ESCorp en el servidor (ServerKub, CKub): hl port/out/net_test.hl --base
		if( Sys.args().indexOf("--base") >= 0 ) {
			PortRules.apply();
			ServerWorlds.fixedSeed = 4242;
			kubBaseTest("port/out/net_test_base");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// una partida entera sin la partida del juego, cortada y vuelta: hl port/out/net_test.hl --sans-sauvegarde
		if( Sys.args().indexOf("--sans-sauvegarde") >= 0 ) {
			PortRules.apply();
			ServerWorlds.fixedSeed = 4242;
			noSaveTest("port/out/net_test_sans_sauvegarde");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// lo fabricado en multijugador se queda en la partida (la Base la lleva el servidor, ServerKub): hl port/out/net_test.hl --crafts
		if( Sys.args().indexOf("--crafts") >= 0 ) {
			ServerWorlds.fixedSeed = 4242;
			craftsKeptTest("port/out/net_test_crafts");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo los campos de la partida que manda un servidor hostil (SPatch, SRecord): hl port/out/net_test.hl --parches
		if( Sys.args().indexOf("--parches") >= 0 ) {
			hostilePatchTest("port/out/net_test_parches");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo la contrasena del servidor (PBKDF2, la de antes que pasa a PBKDF2, una comprobacion por segundo): --contrasena
		if( Sys.args().indexOf("--contrasena") >= 0 ) {
			passwordTest("port/out/net_test_contrasena");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo los limites de una conexion (lo que se descifra, lo que espera por mandar, las conexiones a medias): --limites
		if( Sys.args().indexOf("--limites") >= 0 ) {
			limitsTest("port/out/net_test_limites");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo los registros del anfitrion (conexiones contadas, serveur.log y chat.log con .1 y .2): hl port/out/net_test.hl --registros
		if( Sys.args().indexOf("--registros") >= 0 ) {
			logsTest("port/out/net_test_registros");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo los archivos del jugador escritos sin perderlos si se corta a mitad (AtomicFile): hl port/out/net_test.hl --archivos
		if( Sys.args().indexOf("--archivos") >= 0 ) {
			atomicFileTest("port/out/net_test_archivos");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo la lectura de los .kube (KubeCore.fromKubeFile), para probar deprisa: hl port/out/net_test.hl --kubes
		if( Sys.args().indexOf("--kubes") >= 0 ) {
			kubeFormatTest();
			kubeBombTest();
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		// solo los textos y su seguridad, para probar deprisa: hl port/out/net_test.hl --textos
		// --panneaux: solo los panneaux en bois (ServerSigns)
		if( Sys.args().indexOf("--panneaux") >= 0 ) {
			ServerWorlds.fixedSeed = 4242;
			signTest("port/out/net_test_panneaux");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		if( Sys.args().indexOf("--textos") >= 0 ) {
			textTest("port/out/net_test_textes");
			accentsTest("port/out/net_test_acentos");
			chatSafetyTest("port/out/net_test_securite");
			Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
			Sys.exit(fails == 0 ? 0 : 1);
		}
		messages();
		deathTextsTest();
		rareFindTextsTest();
		identityTest(Sys.args().length > 0 ? Sys.args()[0] + "_identite" : "port/out/net_test_identite");
		// siempre el mismo terreno (si no, cada partida nueva tiene su semilla al azar y lo que se rompe cambia)
		ServerWorlds.fixedSeed = 4242;
		world(Sys.args().length > 0 ? Sys.args()[0] + "_monde" : "port/out/net_test_monde");
		itemsTest(Sys.args().length > 0 ? Sys.args()[0] + "_objets" : "port/out/net_test_objets");
		signTest(Sys.args().length > 0 ? Sys.args()[0] + "_panneaux" : "port/out/net_test_panneaux");
		actionsTest(Sys.args().length > 0 ? Sys.args()[0] + "_acciones" : "port/out/net_test_acciones");
		econTest(Sys.args().length > 0 ? Sys.args()[0] + "_eco" : "port/out/net_test_eco");
		anticheatTest(Sys.args().length > 0 ? Sys.args()[0] + "_triche" : "port/out/net_test_triche");
		shipTest(Sys.args().length > 0 ? Sys.args()[0] + "_nave" : "port/out/net_test_nave");
		shipLootTest(Sys.args().length > 0 ? Sys.args()[0] + "_sintetizador" : "port/out/net_test_sintetizador");
		hangarTest(Sys.args().length > 0 ? Sys.args()[0] + "_hangar" : "port/out/net_test_hangar");
		shipChestsTest(Sys.args().length > 0 ? Sys.args()[0] + "_cantinas" : "port/out/net_test_cantinas");
		cometTest(Sys.args().length > 0 ? Sys.args()[0] + "_comete" : "port/out/net_test_comete");
		upgradesTest(Sys.args().length > 0 ? Sys.args()[0] + "_ameliorations" : "port/out/net_test_ameliorations");
		sharedKeepTest(Sys.args().length > 0 ? Sys.args()[0] + "_sauvegarde" : "port/out/net_test_sauvegarde");
		tutoTest(Sys.args().length > 0 ? Sys.args()[0] + "_tuto" : "port/out/net_test_tuto");
		tutoStepTest(Sys.args().length > 0 ? Sys.args()[0] + "_tuto_paso" : "port/out/net_test_tuto_paso");
		serverRecordTest(Sys.args().length > 0 ? Sys.args()[0] + "_partida_servidor" : "port/out/net_test_partida_servidor");
		placeTest(Sys.args().length > 0 ? Sys.args()[0] + "_sitio" : "port/out/net_test_sitio");
		mapTest(Sys.args().length > 0 ? Sys.args()[0] + "_carte" : "port/out/net_test_carte");
		lifeTest(Sys.args().length > 0 ? Sys.args()[0] + "_vie" : "port/out/net_test_vie");
		craftsKeptTest(Sys.args().length > 0 ? Sys.args()[0] + "_crafts" : "port/out/net_test_crafts");
		noSaveTest(Sys.args().length > 0 ? Sys.args()[0] + "_sans_sauvegarde" : "port/out/net_test_sans_sauvegarde");
		kubBaseTest(Sys.args().length > 0 ? Sys.args()[0] + "_base" : "port/out/net_test_base");
		hostilePatchTest(Sys.args().length > 0 ? Sys.args()[0] + "_parches" : "port/out/net_test_parches");
		kubeTest(Sys.args().length > 0 ? Sys.args()[0] + "_kubes" : "port/out/net_test_kubes");
		kubeSlotsTest();
		kubeFormatTest();
		atomicFileTest(Sys.args().length > 0 ? Sys.args()[0] + "_archivos" : "port/out/net_test_archivos");
		logsTest(Sys.args().length > 0 ? Sys.args()[0] + "_registros" : "port/out/net_test_registros");
		kubeBombTest();
		textTest(Sys.args().length > 0 ? Sys.args()[0] + "_textes" : "port/out/net_test_textes");
		accentsTest(Sys.args().length > 0 ? Sys.args()[0] + "_acentos" : "port/out/net_test_acentos");
		chatSafetyTest(Sys.args().length > 0 ? Sys.args()[0] + "_securite" : "port/out/net_test_securite");
		dbNamesTest(Sys.args().length > 0 ? Sys.args()[0] + "_noms" : "port/out/net_test_noms");
		planetListTest(Sys.args().length > 0 ? Sys.args()[0] + "_planetes" : "port/out/net_test_planetes");
		placesTest(Sys.args().length > 0 ? Sys.args()[0] + "_lieux" : "port/out/net_test_lieux");
		staffJoinTest(Sys.args().length > 0 ? Sys.args()[0] + "_rejoindre" : "port/out/net_test_rejoindre");
		staffJoinSpotTest(Sys.args().length > 0 ? Sys.args()[0] + "_rejoindre_sitio" : "port/out/net_test_rejoindre_sitio");
		foreignPlaceTest(Sys.args().length > 0 ? Sys.args()[0] + "_ajeno" : "port/out/net_test_ajeno");
		seaDropSaveTest();
		joinCommandTest(Sys.args().length > 0 ? Sys.args()[0] + "_commandes" : "port/out/net_test_commandes");
		hiddenTest(Sys.args().length > 0 ? Sys.args()[0] + "_invisible" : "port/out/net_test_invisible");
		idleTest(Sys.args().length > 0 ? Sys.args()[0] + "_inactividad" : "port/out/net_test_inactividad");
		serverOptionsTest(Sys.args().length > 0 ? Sys.args()[0] + "_opciones" : "port/out/net_test_opciones");
		chatLogTest(Sys.args().length > 0 ? Sys.args()[0] + "_chat" : "port/out/net_test_chat");
		chatSaveTest(Sys.args().length > 0 ? Sys.args()[0] + "_chat_guardado" : "port/out/net_test_chat_guardado");
		planetLinesTest(Sys.args().length > 0 ? Sys.args()[0] + "_llegadas" : "port/out/net_test_llegadas");
		welcomeTest(Sys.args().length > 0 ? Sys.args()[0] + "_bienvenida" : "port/out/net_test_bienvenida");
		transferTest(Sys.args().length > 0 ? Sys.args()[0] + "_cesiones" : "port/out/net_test_cesiones");
		receivedAbandonTest(Sys.args().length > 0 ? Sys.args()[0] + "_cesiones_abandono" : "port/out/net_test_cesiones_abandono");
		rareFindTest(Sys.args().length > 0 ? Sys.args()[0] + "_anomalies" : "port/out/net_test_anomalies");
		giftsTest(Sys.args().length > 0 ? Sys.args()[0] + "_cadeaux" : "port/out/net_test_cadeaux");
		sharedWorldTest(Sys.args().length > 0 ? Sys.args()[0] + "_partage" : "port/out/net_test_partage");
		hostPortTest(Sys.args().length > 0 ? Sys.args()[0] + "_hospedar" : "port/out/net_test_hospedar");
		eventsTest(Sys.args().length > 0 ? Sys.args()[0] + "_evenements" : "port/out/net_test_evenements");
		robustnessTest(Sys.args().length > 0 ? Sys.args()[0] + "_robustesse" : "port/out/net_test_robustesse");
		limitsTest(Sys.args().length > 0 ? Sys.args()[0] + "_limites" : "port/out/net_test_limites");
		positionsTest(Sys.args().length > 0 ? Sys.args()[0] + "_posiciones" : "port/out/net_test_posiciones");
		awayTest(Sys.args().length > 0 ? Sys.args()[0] + "_fuera" : "port/out/net_test_fuera");
		// endurance: 30 s por defecto; --soak=S para mas (port/headless: net_test.hl DIR --soak=600)
		var soak = 30.;
		for( a in Sys.args() ) if( StringTools.startsWith(a, "--soak=") ) soak = Std.parseFloat(a.substr(7));
		soakTest(Sys.args().length > 0 ? Sys.args()[0] + "_endurance" : "port/out/net_test_endurance", soak, 6);
		var dir = Sys.args().length > 0 ? Sys.args()[0] : "port/out/net_test";
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55099);

		var alice = add(new TestClient("Alice", secret(1)));
		alice.tcp(55099);
		check("alice entra", until(() -> alice.welcome != null), alice.lastEvent());
		check("el primero es propietario", alice.role == Owner);
		check("el propietario empieza en creativo", alice.creative == true);
		check("primera vez", alice.firstTime == true);

		var bob = add(new TestClient("Bob", secret(2)));
		bob.tcp(55099);
		check("bob entra", until(() -> bob.welcome != null), bob.lastEvent());
		check("bob es jugador en supervivencia", bob.role == Player && !bob.creative);
		check("alice ve llegar a bob", until(() -> alice.has(m -> switch( m ) { case SUserJoin(p): p.name == "Bob"; default: false; })));

		var carol = add(new TestClient("Alice", secret(3)));
		carol.local(server.connectLocal());
		check("carol entra en memoria", until(() -> carol.welcome != null), carol.lastEvent());
		check("pseudo repetido lleva #2", carol.name == "Alice#2", carol.name);
		// la identidad del jugador en memoria (el anfitrion) entrando por la red desde otro juego: se rechaza la nueva y el
		// anfitrion sigue (antes le quitaba el sitio, y el anfitrion que sale para su servidor)
		var carolTwice = add(new TestClient("Alice", secret(3)));
		carolTwice.tcp(55099);
		check("la identidad del anfitrion otra vez: rechazada", until(() -> carolTwice.refused == RHostIdentity), carolTwice.lastEvent());
		until(() -> false, 0.2);
		check("el anfitrion sigue dentro", carol.kicked == null && carol.welcome != null);

		alice.client.send(CTalk(CWorld, 0, "hola a todos"));
		check("chat del mundo llega a bob y carol", until(() -> bob.heard("hola a todos") && carol.heard("hola a todos")));
		alice.client.send(CTalk(CPrivate, bob.id, "solo para bob"));
		check("privado llega a bob", until(() -> bob.heard("solo para bob")));
		until(() -> false, 0.2);
		check("privado no llega a carol", !carol.heard("solo para bob"));
		var log = sys.io.File.getContent(dir + "/chat.log");
		check("chat.log guarda el privado", log.indexOf("solo para bob") >= 0 && log.indexOf("[private Alice") >= 0);

		bob.client.send(CAdmin(AKick, carol.id, ""));
		check("un jugador no puede expulsar", until(() -> bob.notice("mp.admin.denied")));
		alice.client.send(CAdmin(APromote, bob.id, ""));
		check("alice nombra gestionnaire a bob", until(() -> sys.io.File.getContent(dir + "/gestionnaires.txt").indexOf("# Bob") >= 0));
		bob.client.send(CAdmin(AKick, alice.id, ""));
		check("nadie expulsa al propietario", until(() -> bob.notice("mp.admin.owner")));
		// el creativo es un derecho aparte del papel (Grant, droits.txt): lo da un administrador que lo tiene, nunca a otro
		// administrador; un moderador (gestionnaire) solo expulsa, prohibe y readmite
		bob.client.send(CSetMode(true));
		until(() -> false, 0.3);
		check("un gestionnaire sin el derecho no pasa a creativo", !bob.has(m -> m.match(SMode(true))));
		check("un moderador no da derechos", newNotice(bob, "mp.admin.adminonly", () -> bob.client.send(CAdmin(ACreative, carol.id, "1"))));
		alice.client.send(CAdmin(ACreative, bob.id, "1"));
		check("el propietario da el creativo a bob", until(() -> seenGrants(bob) == (GCreative : Int))
			&& sys.io.File.getContent(dir + "/droits.txt").indexOf(" creative # Bob") >= 0);
		check("los derechos de bob los ve alice (gestionnaire), no carol (jugadora)", until(() -> seenGrantsOf(alice, bob.id) == (GCreative : Int))
			&& seenGrantsOf(carol, bob.id) == 0 && seenGrantsOf(carol, alice.id) == 0, seenGrantsOf(carol, bob.id) + " " + seenGrantsOf(carol, alice.id));
		bob.client.send(CSetMode(true));
		check("un gestionnaire con el derecho pasa a creativo", until(() -> bob.has(m -> m.match(SMode(true)))));
		check("un moderador con el derecho tampoco lo da", newNotice(bob, "mp.admin.adminonly", () -> bob.client.send(CAdmin(ACreative, carol.id, "1"))));
		alice.client.send(CAdmin(ACreative, carol.id, "1"));
		check("alice da el creativo a carol (jugadora)", until(() -> seenGrants(carol) == (GCreative : Int)));
		carol.client.send(CSetMode(true));
		check("una jugadora con el derecho pasa a creativo", until(() -> carol.has(m -> m.match(SMode(true)))));
		check("bob no da las licencias sin limite (moderador)", newNotice(bob, "mp.admin.adminonly", () -> bob.client.send(CAdmin(ALicenses, carol.id, "1"))));
		check("un moderador no toca los derechos del propietario", newNotice(bob, "mp.admin.adminonly", () -> bob.client.send(CAdmin(ACreative, alice.id, "0"))));
		check("licencias de mas: sin partida en el servidor no se dan", newNotice(alice, "mp.bonus.nogame", () -> alice.client.send(CAdmin(ALicenseBonus, carol.id, "2"))));
		alice.client.send(CAdmin(ACreative, bob.id, "0"));
		check("sin el derecho bob vuelve a supervivencia", until(() -> bob.has(m -> m.match(SMode(false))) && seenGrants(bob) == 0));

		alice.client.send(CAdmin(AKick, carol.id, ""));
		check("carol expulsada", until(() -> carol.kicked == RKicked));
		var carol2 = add(new TestClient("Alice", secret(3)));
		carol2.local(server.connectLocal());
		check("carol vuelve tras la expulsion", until(() -> carol2.welcome != null) && carol2.name == "Alice#2", carol2.name);
		alice.client.send(CAdmin(ABan, carol2.id, ""));
		check("carol prohibida", until(() -> carol2.kicked == RBanned));
		var carol3 = add(new TestClient("Otra", secret(3)));
		carol3.tcp(55099);
		check("carol no puede volver (bannis.txt)", until(() -> carol3.refused == RBanned), carol3.lastEvent());

		alice.client.send(CAdmin(APassword, 0, "secreto"));
		until(() -> alice.notice("mp.admin.done"));
		var dan = add(new TestClient("Dan", secret(4)));
		dan.tcp(55099);
		check("sin contrasena no entra", until(() -> dan.refused == RPassword), dan.lastEvent());
		var dan2 = add(new TestClient("Dan", secret(4), "secreto"));
		dan2.tcp(55099);
		check("con contrasena entra", until(() -> dan2.welcome != null), dan2.lastEvent());

		// lo que se recuerda es la clave entera (Handshake.pin); la huella corta que guardaban las versiones de antes sigue valiendo
		var fp = Handshake.pin(server.publicKey());
		var eve = add(new TestClient("Eve", secret(5), "secreto", "0000000000000000"));
		eve.tcp(55099);
		check("huella cambiada: se corta", until(() -> eve.keyChanged == fp), eve.lastEvent());
		var eve2 = add(new TestClient("Eve", secret(5), "secreto", server.fingerprint));
		eve2.tcp(55099);
		check("huella corta de antes: entra y da la clave entera", until(() -> eve2.welcome != null) && eve2.client.fingerprint == fp, eve2.lastEvent());
		var eve3 = add(new TestClient("Eve", secret(5), "secreto", fp.substr(0, 63) + (fp.charAt(63) == "0" ? "1" : "0")));
		eve3.tcp(55099);
		check("clave entera distinta: se corta", until(() -> eve3.keyChanged == fp), eve3.lastEvent());
		var gus = add(new TestClient("Gus", secret(6), "secreto", fp));
		gus.tcp(55099);
		check("clave entera recordada: entra", until(() -> gus.welcome != null), gus.lastEvent());
		check("pinMatches: clave entera o huella corta, nada mas", fp.length == 64 && Handshake.pinMatches(fp, server.publicKey())
			&& Handshake.pinMatches(server.fingerprint, server.publicKey()) && !Handshake.pinMatches("", server.publicKey())
			&& !Handshake.pinMatches(fp.substr(0, 32), server.publicKey()));
		eve2.client.close();
		gus.client.close();

		var dan3 = add(new TestClient("Dan", secret(4), "secreto"));
		dan3.tcp(55099);
		check("misma identidad dos veces: la vieja sale", until(() -> dan2.kicked == RReplaced && dan3.welcome != null));

		var raw = new sys.net.Socket();
		raw.connect(new sys.net.Host("127.0.0.1"), 55099);
		var w = new NetWriter();
		var hello = Msg.encodeClient(CHello(Msg.PROTOCOL, "0.0.1", GameVersion.contentHash(), Bytes.alloc(32)));
		w.uint(hello.length);
		w.raw(hello);
		raw.output.write(w.getBytes());
		var rt = new Transport.TcpTransport(raw);
		var rc = new Channel(rt);
		var gotVersion = false;
		until(() -> {
			var b = rc.receive();
			if( b != null ) switch( Msg.decodeServer(b) ) { case SRefuse(r, _): gotVersion = r == RVersion; default: }
			gotVersion;
		});
		check("version distinta: rechazada", gotVersion);

		var bobT = bob.transport;
		bobT.send(Bytes.ofString("\x10basura que no es una trama cifrada"));
		bobT.flush();
		check("trama alterada: el servidor corta a bob", until(() -> alice.has(m -> switch( m ) { case SUserLeave(id): id == bob.id; default: false; })));

		var g = sys.io.File.getContent(dir + "/gestionnaires.txt");
		var owner = server.files.ownerUid;
		var danUid = server.db.findIdentity("ed25519", Identity.fromSecret(secret(4)).keysFor(server.publicKey()).pk.toHex());
		sys.io.File.saveContent(dir + "/gestionnaires.txt", g + danUid + " # Dan, a mano\n");
		var t0 = haxe.Timer.stamp();
		check("gestionnaires.txt editado a mano: dan es gestionnaire", until(() -> { dan3.has(m -> switch( m ) { case SUserJoin(p): p.name == "Dan" && p.role == (Manager : Int); default: false; }) || alice.has(m -> switch( m ) { case SUserJoin(p): p.name == "Dan" && p.role == (Manager : Int); default: false; }); }));
		sys.io.File.saveContent(dir + "/droits.txt", danUid + " licenses # Dan, a mano\n");
		check("droits.txt editado a mano: dan tiene las licencias sin limite", until(() -> seenGrants(dan3) == (GLicenses : Int)));
		check("consola: creative le da tambien el creativo", server.consoleAdmin("creative", "Dan") == "done" && until(() -> seenGrants(dan3) == Grant.ALL));
		check("consola: nolicenses le quita las licencias", server.consoleAdmin("nolicenses", "dan") == "done" && until(() -> seenGrants(dan3) == (GCreative : Int))
			&& StringTools.trim(sys.io.File.getContent(dir + "/droits.txt").split("
").filter(l -> l.indexOf(danUid) == 0)[0]) == danUid + " creative # Dan");

		var u = new sys.net.UdpSocket();
		u.setBlocking(false);
		var a = new sys.net.Address();
		a.host = new sys.net.Host("127.0.0.1").ip;
		a.port = 55099;
		u.sendTo(Bytes.ofString("G55?"), 0, 4, a);
		var rb = Bytes.alloc(512), from = new sys.net.Address(), reply : String = null;
		until(() -> {
			try { var n = u.readFrom(rb, 0, 512, from); if( n > 4 ) reply = rb.getString(0, n); } catch( e : Dynamic ) {}
			reply != null;
		});
		check("descubrimiento en la red local", reply != null && StringTools.startsWith(reply, "G55!") && reply.indexOf("\"password\":true") >= 0, reply);

		// puerto cambiado con la partida en marcha (GameServer.setPort, Pausa > Opciones del anfitrion, orden "port"): los
		// conectados siguen, se entra por el nuevo, el anterior ya no contesta y la sonda en el puerto de siempre da el nuevo
		var newPort = 55089;
		check("puerto: el servidor pasa a " + newPort, server.setPort(newPort) == null && server.port == newPort
			&& haxe.Json.parse(sys.io.File.getContent(dir + "/serveur.json")).port == newPort);
		alice.client.send(CTalk(CWorld, 0, "sigo aqui"));
		check("puerto: los conectados siguen", until(() -> dan3.heard("sigo aqui")));
		var fred = add(new TestClient("Fred", secret(7), "secreto"));
		fred.tcp(newPort);
		check("puerto: se entra por el nuevo", until(() -> fred.welcome != null), fred.lastEvent());
		var old = add(new TestClient("Olaf", secret(8), "secreto"));
		old.tcp(55099);
		check("puerto: el anterior ya no contesta", until(() -> old.closed, 8) && old.welcome == null, old.lastEvent());
		if( @:privateAccess server.udps.length == 2 ) {
			a.port = GameServer.DEFAULT_PORT;
			reply = null;
			u.sendTo(Bytes.ofString("G55?"), 0, 4, a);
			until(() -> {
				try { var n = u.readFrom(rb, 0, 512, from); if( n > 4 ) reply = rb.getString(0, n); } catch( e : Dynamic ) {}
				reply != null;
			});
			check("puerto: la sonda en el puerto de siempre da el nuevo", reply != null && reply.indexOf("\"port\":" + newPort) >= 0, reply);
		} else Sys.println("(sin sonda en " + GameServer.DEFAULT_PORT + ": otro programa lo usa en este PC)");
		check("puerto: no se cambia a uno invalido", server.setPort(70000) != null && server.port == newPort);

		// cancelar mientras se conecta (Cancelar, tiempo agotado: NetClient.finish): el socket que el hilo de conexion abre despues
		// se cierra. Antes se quedaba abierto y el servidor tenia una sesion fantasma hasta su TIMEOUT (30 s)
		until(() -> false, 0.3);
		var sessions0 = @:privateAccess server.sessions.length;
		for( i in 0...3 ) {
			var gone = new NetClient(Identity.fromSecret(secret(20 + i)), "Gus", "secreto", 0, null);
			gone.connectTcp("127.0.0.1", newPort);
			gone.close();
			check("cancelar al conectar: EClosed", gone.isDone() && gone.events.length == 1 && gone.events[0].match(EClosed(_)));
		}
		until(() -> false, 1.5);
		check("cancelar al conectar: sin sesion fantasma en el servidor", @:privateAccess server.sessions.length <= sessions0,
			(@:privateAccess server.sessions.length) + " sesiones, " + sessions0 + " antes");

		server.stop();
		check("al parar el servidor los jugadores lo saben", until(() -> alice.kicked == RServerStop || alice.closed));
		Sys.println(fails == 0 ? "FIN OK" : "FALLOS: " + fails);
		Sys.exit(fails == 0 ? 0 : 1);
	}

	/**
	 * Mundo compartido: partida nueva, aterrizar en su planeta (mismo terreno que el que genera el cliente), romper y poner con
	 * sus comprobaciones (bloque esperado, distancia), cambios que manda el servidor (y el proceso del mundo: liquidos), guardado
	 * en la base de datos y partida al volver a entrar.
	 */
	static function world( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		PortRules.apply();
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55098);
		clients = [];
		var w = add(new TestClient("Wanda", secret(9)));
		w.tcp(55098);
		check("mundo: entra, partida por empezar", until(() -> w.welcome != null) && w.firstTime == true, w.lastEvent());
		w.client.send(CNewGame(false));
		var rec : Dynamic = null;
		until(() -> {
			for( m in w.msgs ) switch( m ) { case SRecord(d): rec = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: }
			rec != null;
		});
		check("mundo: partida nueva en el espacio", rec != null && rec.uni.space == true && rec.credits == Market.START_CREDITS);
		// lo que el cliente comprueba de un servidor (NetSanitize) deja igual lo que manda uno de verdad
		var recInfo = rec == null ? null : SaveData.parse(rec, "multijoueur");
		var recInv = recInfo == null ? "" : haxe.Json.stringify(recInfo.inv);
		check("mundo: la partida del servidor pasa tal cual por el cliente (NetSanitize)", recInfo != null && NetSanitize.sanitizeRecord(recInfo)
			&& haxe.Json.stringify(recInfo.inv) == recInv);
		var pid = TutoSetup.PLANET;
		w.client.send(CLand("", pid));
		var pd = null;
		until(() -> {
			for( m in w.msgs ) switch( m ) { case SPlanetData(k, seed, biome, size, gv, ev, _, edits, owner, _): pd = { k : k, seed : seed, biome : biome, size : size, gv : gv, events : ev, owner : owner }; default: }
			pd != null;
		});
		var exp = ExpData.ExpOffline.planet(ExpData.ExpOffline.make(rec.uni.seed, rec.uni.start), pid).p;
		check("mundo: datos del planeta", pd != null && pd.seed == exp.seed && pd.biome == exp.biome && pd.size == exp.size && pd.owner == "Wanda", Std.string(pd));
		var inst : PlanetInstance = null;
		check("mundo: el servidor genera el planeta", until(() -> {
			for( i in @:privateAccess server.worlds.instances ) inst = i;
			inst != null && inst.ready();
		}, 30));
		check("mundo: SPlanetData lleva los eventos del calendario del planeta (los de su fila)", pd.events == server.db.getPlanet(pd.k).events, pd.events);
		var events = CalendarEvents.decode(pd.events);
		var local = new WorldData(pd.seed, pd.biome, pd.size, null, null, pd.gv, events);
		while( !local.genStep(haxe.Timer.stamp(), 1000) ) {}
		check("mundo: mismo terreno en el cliente y el servidor", local.cellHash() == inst.world.cellHash());
		heatGridTest(local);
		check("braises: la prueba no cambia el mundo", local.cellHash() == inst.world.cellHash());
		calendarCheck();
		// el anfitrion: su servidor toma el planeta que su juego acaba de generar en vez de generarlo otra vez en los mismos
		// fotogramas (WorldData.adoptGenerated); tiene que quedar igual que generado aqui
		var src = new WorldData(pd.seed, pd.biome, pd.size, null, null, pd.gv, events);
		var taker = new PlanetInstance.ServerWorld(pd.seed, pd.biome, pd.size, inst.world.editsFlat(), null, pd.gv, events);
		var took = false;
		WorldData.onGenerated = function( g ) if( g == src ) took = taker.adoptGenerated(g);
		while( !src.genStep(haxe.Timer.stamp(), 1000) ) {}
		WorldData.onGenerated = null;
		var other = new WorldData(pd.seed + 1, pd.biome, pd.size, null, null, pd.gv, events);
		// otros eventos del calendario: otro terreno (el Sapin de Noel), no se toma
		var otherEvents = new WorldData(pd.seed, pd.biome, pd.size, null, null, pd.gv, events.length == 0 ? ["christmas"] : []);
		check("mundo: el servidor del anfitrion toma el terreno de su juego (igual que generarlo)", took && taker.isGenerated()
			&& taker.cellHash() == inst.world.cellHash() && taker.waterLevel() == inst.world.waterLevel()
			&& taker.anomalies().length == inst.world.anomalies().length
			&& taker.localId(Block.get(BChest)) == inst.world.localId(Block.get(BChest)) && !other.adoptGenerated(src) && !otherEvents.adoptGenerated(src));
		var sp = local.spawnPoint();
		var bx = Std.int(sp.x), by = Std.int(sp.y), bz = Std.int(sp.z) - 1;
		var b = local.block(bx, by, bz);
		var key = ((bx + by * local.size) << WorldData.ZBITS) | bz;
		var st = { id : 0, x : sp.x, y : sp.y, z : sp.z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. };
		w.client.send(CState(st));
		w.client.send(CBreak(1, (bx + 40) % local.size, by, bz, b.index));
		check("mundo: romper lejos: no", until(() -> w.has(m -> m.match(SSetResult(1, false, _)))));
		w.client.send(CBreak(2, bx, by, bz, b.index));
		check("mundo: romper el bloque de debajo", until(() -> w.has(m -> m.match(SSetResult(2, true, _)))));
		check("mundo: el cambio llega", until(() -> w.has(m -> switch( m ) { case SChanges(l): Lambda.exists(l, c -> c.key == key && c.v == 0); default: false; })));
		w.client.send(CBreak(3, bx, by, bz, b.index));
		check("mundo: romper dos veces: no", until(() -> w.has(m -> m.match(SSetResult(3, false, 0)))));
		adminWorldChecks(w, inst, st);
		var rock = Block.get(BRock);
		w.client.send(CPlace(4, bx, by, bz, rock.index, 0, 1));
		check("mundo: poner roca", until(() -> w.has(m -> m.match(SSetResult(4, true, _))) && inst.world.block(bx, by, bz) == rock));
		var src = Block.get(BCascadeSource);
		w.client.send(CPlace(5, bx, by, bz + 2, src.index, 0, 1));
		check("mundo: la cascada corre en el servidor", until(() -> w.has(m -> switch( m ) { case SChanges(l): Lambda.exists(l, c -> c.key != key && (c.v & 0xFFFF) != 0 && (c.v & 0xFFFF) != src.index && (c.v & 0xFFFF) != rock.index); default: false; }), 8));
		// braise solidificada encima de la fuente (WorldProcess.addHeater): la cascada de su esfera se va y no se vuelve a poner agua
		// en ella (ServerWorlds: no se gasta); quitada, se puede
		var heat = Block.get(BHeater);
		w.client.send(CPlace(6, bx, by, bz + 3, heat.index, 0, 1));
		check("mundo: braise: la cascada de su esfera se va", until(() -> w.has(m -> m.match(SSetResult(6, true, _)))
			&& inst.world.block(bx, by, bz + 3) == heat && inst.world.block(bx, by, bz + 2) == null && inst.world.block(bx, by, bz + 1) == null));
		w.client.send(CPlace(7, bx, by, bz + 2, src.index, 0, 1));
		check("mundo: braise: no se pone agua en su esfera", until(() -> w.has(m -> m.match(SSetResult(7, false, _)))) && inst.world.block(bx, by, bz + 2) == null);
		w.client.send(CBreak(8, bx, by, bz + 3, heat.index));
		check("mundo: braise quitada", until(() -> w.has(m -> m.match(SSetResult(8, true, _)))) && inst.world.block(bx, by, bz + 3) == null);
		w.client.send(CPlace(9, bx, by, bz + 2, src.index, 0, 1));
		check("mundo: braise quitada: el agua se vuelve a poner", until(() -> w.has(m -> m.match(SSetResult(9, true, _)))) && inst.world.block(bx, by, bz + 2) == src);
		// lo que cuelga cae entero, como en solo (PlanetInstance: lo que rompe el proceso pasa tambien por onSet): una liana de tres
		// celdas colgada de una hoja; antes solo caia la primera
		var leaf = Block.get(BGreenLeaves), vine = Block.get(BVines), vx = (bx + 3) % local.size;
		inst.world.setBlock(vx, by, bz + 7, leaf);
		for( dz in 4...7 ) inst.world.setBlock(vx, by, bz + dz, vine);
		w.client.send(CBreak(10, vx, by, bz + 7, leaf.index));
		var vines = () -> [for( dz in 4...7 ) inst.world.block(vx, by, bz + dz) == null ? "-" : "" + inst.world.block(vx, by, bz + dz).k].join(",");
		check("mundo: romper la hoja: cae toda la liana", until(() -> w.has(m -> m.match(SSetResult(10, true, _)))) && vines() == "-,-,-", vines());
		server.worlds.commit();
		var saved = server.db.loadEdits(inst.key);
		var found = false;
		var i = 0;
		while( i + 1 < saved.length ) { if( saved[i] == key && saved[i + 1] == rock.index ) found = true; i += 2; }
		check("mundo: guardado en la base de datos", found);
		access(w, inst, pid, sp, bx, by, bz);
		w.client.send(CTakeoff);
		until(() -> false, 0.3);
		w.client.close();
		until(() -> false, 0.3);
		var w2 = add(new TestClient("Wanda", secret(9)));
		w2.tcp(55098);
		var rec2 : Dynamic = null;
		until(() -> {
			for( m in w2.msgs ) switch( m ) { case SRecord(d): rec2 = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: }
			rec2 != null;
		});
		check("mundo: al volver, su partida", w2.firstTime == false && rec2 != null && rec2.uni.seed == rec.uni.seed && rec2.uni.space == true);
		server.stop();
		clients = [];
	}

	/**
	 * Accesos: otro jugador no entra sin invitacion; invitado, lo ve en su mapa (SForeign) y el propietario en su lista, entra, los
	 * dos se ven (SStates) y lo que rompe el invitado le llega al propietario; de visita (visita de todo el servidor), no rompe; sin
	 * la visita, sale; solo un gestionnaire la pone; accesos guardados antes (abierto, papeles); cesion (el que cede se
	 * queda de explorador), abandono (no con otro jugador dentro: quitarle el acceso lo expulsa) y liberar una licencia de su
	 * galaxia (el principal no).
	 */
	static function access( w : TestClient, inst : PlanetInstance, pid : Int, sp : { x : Float, y : Float, z : Float }, bx : Int, by : Int, bz : Int ) {
		var x = add(new TestClient("Xavier", secret(10)));
		x.tcp(55098);
		check("acceso: llega otro jugador", until(() -> x.welcome != null), x.lastEvent());
		x.client.send(CNewGame(false));
		var xrec : Dynamic = null;
		until(() -> { for( m in x.msgs ) switch( m ) { case SRecord(d): xrec = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: } xrec != null; });
		var wuid = server.db.findIdentity("ed25519", Identity.fromSecret(secret(9)).keysFor(server.publicKey()).pk.toHex());
		var wpub = server.db.pubOf(wuid);
		x.client.send(CLand(wpub, pid));
		check("acceso: sin invitacion, no entra", until(() -> x.has(m -> m.match(SPlanetLost("mp.land.denied")))));
		w.client.send(CInvite(pid, x.id));
		check("acceso: invitado (aviso)", until(() -> x.notice("mp.invited")));
		check("acceso: el propietario lo ve en su lista, conectado (SAccess)", until(() -> w.has(m -> switch( m ) {
			case SAccess(p, false, g): p == pid && Lambda.exists(g, q -> q.name == "Xavier" && q.id == x.id);
			default: false;
		})));
		check("acceso: el planeta sale en su mapa", until(() -> x.has(m -> switch( m ) {
			case SForeign(l): Lambda.exists(l, f -> f.pub == wpub && f.owner == "Wanda" && Lambda.exists(f.planets, p -> p.pid == pid && p.status == Type.enumIndex(ExpData.ExpPlanetStatus.PInvited)));
			default: false;
		})));
		// la lista de un servidor de verdad pasa entera por lo que hace el cliente al recibirla (MultiSession)
		var foreign = null;
		for( m in x.msgs ) switch( m ) { case SForeign(l): foreign = l; default: }
		check("acceso: su mapa de otros jugadores pasa entero por NetSanitize.foreign",
			foreign != null && foreign.length > 0 && haxe.Json.stringify(NetSanitize.foreign(foreign)) == haxe.Json.stringify(foreign));
		x.msgs = [];
		x.client.send(CLand(wpub, pid));
		var rights = -1;
		until(() -> { for( m in x.msgs ) switch( m ) { case SPlanetData(_, _, _, _, _, _, _, _, owner, r): rights = r; default: } rights >= 0; });
		check("acceso: entra como explorador", rights == Rights.EXPLORER, "" + rights);
		var st = { id : 0, x : sp.x, y : sp.y, z : sp.z, yaw : 0., pitch : 0., flags : 1, charge : -1, hx : 1., hy : 2., hz : 3. };
		w.client.send(CState(st));
		x.client.send(CState({ id : 0, x : sp.x + 1, y : sp.y, z : sp.z, yaw : 1., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		check("acceso: los dos se ven", until(() -> w.has(m -> switch( m ) { case SStates(l): Lambda.exists(l, s -> s.id == x.id); default: false; })
			&& x.has(m -> switch( m ) { case SStates(l): Lambda.exists(l, s -> s.id == w.id && s.flags & 1 != 0); default: false; })));
		var tx = bx + 1, ty = by, tz = inst.world.topCollide(bx + 1, by) - 1;
		var tb = inst.world.block(tx, ty, tz);
		var tkey = ((tx + ty * inst.world.size) << WorldData.ZBITS) | tz;
		w.msgs = [];
		// juste encima de lo que rompe: el relieve cambia en cada partida nueva (semilla al azar)
		x.client.send(CState({ id : 0, x : tx + 0.5, y : ty + 0.5, z : tz + 1, yaw : 1., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		until(() -> false, 0.2);
		x.client.send(CBreak(50, tx, ty, tz, tb.index));
		check("acceso: lo que rompe el invitado llega al propietario", until(() -> x.has(m -> m.match(SSetResult(50, true, _)))
			&& w.has(m -> switch( m ) { case SChanges(l): Lambda.exists(l, c -> c.key == tkey && c.v & 0xFFFF != tb.index); default: false; })));
		var xpub = server.db.pubOf(server.db.findIdentity("ed25519", Identity.fromSecret(secret(10)).keysFor(server.publicKey()).pk.toHex()));
		// la visita de todo el servidor solo la pone un gestionnaire
		var wsess0 = @:privateAccess server.sessionById(w.id);
		var role0 = wsess0.role;
		wsess0.role = Player;
		w.msgs = [];
		w.client.send(CAccess(pid, true));
		check("acceso: la visita del servidor, solo un gestionnaire", until(() -> w.has(m -> m.match(SAccess(_, false, _))))
			&& !@:privateAccess ServerWorlds.readAccess(server.db.getPlanet(wuid + ":" + pid).access).serverVisit);
		// sin invitacion y con la visita del servidor: de visita, solo mira (no rompe, ni cantinas, ni recoger); sin la visita, sale
		wsess0.role = Manager;
		w.client.send(CAccess(pid, true));
		w.client.send(CRemoveGuest(pid, xpub));
		check("acceso: quitado, de visita con la visita del servidor", until(() -> x.has(m -> switch( m ) {
			case SRights(r): r == (REnter : Int) | (RVisitor : Int);
			default: false;
		})));
		var under = inst.world.block(tx, ty, tz - 1);
		if( under != null ) {
			x.client.send(CBreak(51, tx, ty, tz - 1, under.index));
			check("acceso: un visitante no rompe", until(() -> x.has(m -> m.match(SSetResult(51, false, _)))));
		}
		w.client.send(CAccess(pid, false));
		check("acceso: sin la visita del servidor, el visitante sale", until(() -> x.has(m -> m.match(SPlanetLost("mp.planet.removed")))));
		wsess0.role = role0;
		w.client.send(CInvite(pid, x.id));
		leaveAccessTest(w, x, pid, wuid, wpub, xpub);
		// accesos guardados antes (abierto, papeles, lo que podian los visitantes): nadie tiene mas que antes
		var row0 : ServerDb.PlanetRow = Reflect.copy(server.db.getPlanet(wuid + ":" + pid));
		var worlds = @:privateAccess server.worlds;
		function rightsWith( access : Dynamic, uid : String ) {
			row0.access = haxe.Json.stringify(access);
			return worlds.rightsFor(uid, row0);
		}
		var oldGuests = [{ uid : "a", role : 0 }, { uid : "b", role : 1 }];
		check("accesos de antes: cerrado, nadie entra", rightsWith({ open : false, guests : oldGuests, serverVisit : true }, "a") == 0
			&& rightsWith({ open : false, guests : oldGuests, serverVisit : true }, "c") == 0);
		check("accesos de antes: el explorador sigue invitado, el visitante ya no", rightsWith({ open : true, guests : oldGuests }, "a") == Rights.EXPLORER
			&& rightsWith({ open : true, guests : oldGuests }, "b") == 0);
		check("accesos de antes: con todos de visita, ninguno sigue invitado", rightsWith({ open : true, allVisitors : true, guests : oldGuests }, "a") == 0);
		check("accesos de antes: la visita del servidor solo mira", rightsWith({ open : true, serverVisit : true, vr : 28 }, "c") == (REnter : Int) | (RVisitor : Int));
		check("accesos: los de ahora", rightsWith({ v : 2, serverVisit : false, guests : ["a"] }, "a") == Rights.EXPLORER
			&& rightsWith({ v : 2, serverVisit : false, guests : ["a"] }, "b") == 0);
		// el principal no se cede: su principal seria un planeta que ya no es suyo (y que el otro podria abandonar)
		var ws = @:privateAccess server.sessionById(w.id);
		check("acceso: el principal no se cede", Licenses.isMain(ws.record.uni, pid) && newNotice(w, "mp.transfer.main", () -> w.client.send(CTransfer(pid, x.id)))
			&& server.db.getPlanet(wuid + ":" + pid).owner == wuid && !x.notice("mp.transfer.got"));
		// para seguir, otro principal (como tras cambiarlo, Licenses.setMain): uno de su galaxia con licencia, aun sin pisar
		var other = -1;
		for( sy in ExpData.ExpOffline.make(ws.record.uni.seed, ws.record.uni.start).systems ) for( p in sy.planets ) if( other < 0 && p.id != pid ) other = p.id;
		ws.record.uni.main = null;
		Licenses.claim(ws.record, other);
		w.client.send(CTransfer(pid, x.id));
		check("acceso: cesion", until(() -> x.notice("mp.transfer.got")) && server.db.getPlanet(wuid + ":" + pid).owner != wuid);
		x.msgs = [];
		x.client.send(CLand(wpub, pid));
		until(() -> x.has(m -> m.match(SPlanetData(_, _, _, _, _, _, _, _, _, _))));
		w.client.send(CLand("", pid));
		until(() -> w.has(m -> m.match(SPlanetData(_, _, _, _, _, _, _, _, "Xavier", _))));
		check("acceso: el que cede sigue entrando (explorador)", w.has(m -> switch( m ) { case SPlanetData(_, _, _, _, _, _, _, _, "Xavier", r): r == Rights.EXPLORER; default: false; }));
		// con Wanda dentro no se abandona (el aviso dice quien esta); quitarle el acceso la expulsa, y entonces si
		until(() -> w.has(m -> m.match(SPlanetData(_, _, _, _, _, _, _, _, "Xavier", _))));
		check("acceso: el que cede sigue entrando (explorador)", w.has(m -> switch( m ) { case SPlanetData(_, _, _, _, _, _, _, _, "Xavier", r): r == Rights.EXPLORER; default: false; }));
		check("acceso: el que cede entra sin recuperar la licencia", !Licenses.has(ws.record.uni, pid));
		// el planeta en el que se esta no se abandona (como en solo: desde el mapa, en el espacio); nada cambia
		var xs = @:privateAccess server.sessionById(x.id);
		check("acceso: no se abandona el planeta en el que se esta", newNotice(x, "license.keephere", () -> x.client.send(CAbandon(pid)))
			&& server.db.getPlanet(wuid + ":" + pid) != null && xs.instance != null && xs.instance.key == wuid + ":" + pid && !Licenses.isAbandoned(ws.record.uni, pid));
		// desde el espacio (el mapa), aunque CAbandon solo lleve su numero (ServerWorlds.ownedPlanet): con Wanda dentro no (el aviso
		// dice quien esta); quitarle el acceso la expulsa, y entonces si
		x.client.send(CTakeoff);
		until(() -> xs.instance == null);
		var wd = null;
		for( m in w.msgs ) switch( m ) {
			case SPlanetData(_, _, biome, size, _, _, _, ed, "Xavier", _): wd = { e : NetZip.unpackInts(ed, Msg.EDITS_MAX >> 2), side : NetSanitize.worldCells(size, biome) };
			default:
		}
		check("acceso: los cambios del planeta (SPlanetData) pasan tal cual por el cliente (NetSanitize)", wd != null && wd.e.length > 0
			&& NetSanitize.netEdits(wd.e, wd.side).join(",") == wd.e.join(","), wd == null ? "sin SPlanetData" : wd.e.length + " valores");
		// con Wanda dentro no se abandona (el aviso dice quien esta); quitarle el acceso la expulsa, y entonces si
		x.client.send(CAbandon(pid));
		check("acceso: no se abandona con otro jugador dentro", until(() -> x.has(m -> m.match(SNotice("mp.abandon.occupied", ["Wanda"]))))
			&& server.db.getPlanet(wuid + ":" + pid) != null);
		x.client.send(CRemoveGuest(pid, wpub));
		check("acceso: quitarle el acceso la expulsa", until(() -> w.has(m -> m.match(SPlanetLost("mp.planet.removed")))));
		check("acceso: desde el espacio, el cedido se abandona", newNotice(x, "abandon.freed", () -> x.client.send(CAbandon(pid)))
			&& server.db.getPlanet(wuid + ":" + pid) == null);
		// cedido y abandonado por el otro: queda abandonado tambien en la galaxia de Wanda, que ya no lo vuelve a escanear nuevo
		check("acceso: cedido y abandonado, abandonado tambien para el dueno de la galaxia", Licenses.isAbandoned(ws.record.uni, pid)
			&& until(() -> w.has(m -> switch( m ) {
				case SPatch("licenses", j):
					var v : Dynamic = haxe.Json.parse(j);
					v.abandoned != null && (v.abandoned : Array<Int>).indexOf(pid) >= 0;
				default: false;
			})));
		var wlost = Lambda.count(w.msgs, m -> m.match(SPlanetLost("mp.land.denied")));
		w.client.send(CLand("", pid));
		check("acceso: el dueno de la galaxia no vuelve al planeta cedido y abandonado", until(() -> Lambda.count(w.msgs, m -> m.match(SPlanetLost("mp.land.denied"))) > wlost)
			&& server.db.getPlanet(wuid + ":" + pid) == null && ws.instance == null);
		var wsess = @:privateAccess server.sessionById(w.id);
		check("acceso: expulsada, su partida queda en el espacio (sin esperar a que guarde)", wsess.record.uni.space == true && wsess.instance == null);
		x.client.send(CAbandon(pid));
		check("acceso: ya sin nadie, se abandona", until(() -> server.db.getPlanet(wuid + ":" + pid) == null));
		// su galaxia: el primer planeta es el principal y no se libera; otro si, desde el principal (SPatch con el abandonado)
		var xuid = server.db.findIdentity("ed25519", Identity.fromSecret(secret(10)).keysFor(server.publicKey()).pk.toHex());
		var own = [for( sy in ExpData.ExpOffline.make(xrec.uni.seed, xrec.uni.start).systems ) for( p in sy.planets ) p.id];
		var a = own[0], b = own[1];
		for( q in [a, b, a] ) {
			x.msgs = [];
			x.client.send(CLand("", q));
			until(() -> x.has(m -> m.match(SPlanetData(_, _, _, _, _, _, _, _, _, _))));
		}
		x.client.send(CAbandon(a));
		x.client.send(CAbandon(b));
		check("liberar: otro planeta de su galaxia", until(() -> x.has(m -> switch( m ) {
			case SPatch("licenses", j):
				var v : Dynamic = haxe.Json.parse(j);
				v.abandoned != null && (v.abandoned : Array<Int>).indexOf(b) >= 0 && (v.licenses : Array<Int>).indexOf(b) < 0;
			default: false;
		})) && server.db.getPlanet(xuid + ":" + b) == null);
		check("liberar: el principal no", server.db.getPlanet(xuid + ":" + a) != null);
		// a un planeta abandonado no se vuelve (Space.canLand): antes CLand lo daba de alta otra vez, nuevo (menas otra vez) y con
		// su licencia
		var lost = Lambda.count(x.msgs, m -> m.match(SPlanetLost(_)));
		x.client.send(CLand("", b));
		check("liberar: a un planeta abandonado no se vuelve", until(() -> Lambda.count(x.msgs, m -> m.match(SPlanetLost(_))) > lost)
			&& server.db.getPlanet(xuid + ":" + b) == null && !Licenses.has(xs.record.uni, b) && xs.instance != null && xs.instance.row.pid == a);
		// uno suyo, estando en el (un juego trucado: el mapa solo lo ofrece en el espacio): no, y nada cambia; despegado, si
		var c = own[2];
		x.client.send(CLand("", c));
		until(() -> xs.instance != null && xs.instance.row.pid == c);
		check("liberar: uno suyo, estando en el: no", newNotice(x, "license.keephere", () -> x.client.send(CAbandon(c)))
			&& xs.instance != null && xs.instance.row.pid == c && Licenses.has(xs.record.uni, c) && !Licenses.isAbandoned(xs.record.uni, c)
			&& server.db.getPlanet(xuid + ":" + c) != null);
		x.client.send(CTakeoff);
		until(() -> xs.instance == null && xs.record.uni.space == true);
		x.client.send(CAbandon(c));
		check("liberar: el planeta del que se ha despegado se abandona desde el espacio", until(() -> server.db.getPlanet(xuid + ":" + c) == null)
			&& Licenses.isAbandoned(xs.record.uni, c) && !Licenses.has(xs.record.uni, c));
		x.client.close();
	}

	/** el planeta pid de la galaxia pub en el ultimo mapa de otros jugadores (SForeign) que ha llegado a c, o null */
	static function foreignPlanet( c : TestClient, pub : String, pid : Int ) : NetForeignPlanet {
		var out : NetForeignPlanet = null;
		for( m in c.msgs ) switch( m ) {
			case SForeign(l):
				out = null;
				for( f in l ) if( f.pub == pub ) for( p in f.planets ) if( p.pid == pid ) out = p;
			default:
		}
		return out;
	}

	/**
	 * Renunciar al planeta de otro (CLeaveAccess): el invitado deja de serlo; si esta en el, vuelve al espacio con su aviso (no el
	 * de cuando el propietario quita el acceso), el planeta ya no esta en su mapa ni aterriza y el propietario ve la lista sin el.
	 * Desde el mapa, el aviso. Sin ser invitado, nada. Con la visita de todo el servidor sigue en su mapa de visita, sin poder
	 * renunciar otra vez. Acaba con x invitado y en el espacio
	 */
	static function leaveAccessTest( w : TestClient, x : TestClient, pid : Int, wuid : String, wpub : String, xpub : String ) {
		var xs = @:privateAccess server.sessionById(x.id);
		var ws = @:privateAccess server.sessionById(w.id);
		function guests() return @:privateAccess ServerWorlds.readAccess(server.db.getPlanet(wuid + ":" + pid).access).guests;
		function seen( guest : Bool, status : ExpData.ExpPlanetStatus ) {
			var p = foreignPlanet(x, wpub, pid);
			return p != null && p.guest == guest && p.status == Type.enumIndex(status);
		}
		check("renunciar: en su mapa, invitado", until(() -> seen(true, PInvited)));
		x.msgs = [];
		x.client.send(CLand(wpub, pid));
		check("renunciar: entra", until(() -> xs.instance != null && xs.instance.row.gkey == wuid + ":" + pid));
		w.msgs = [];
		x.client.send(CLeaveAccess(wpub, pid));
		check("renunciar: desde el planeta, vuelve al espacio con su aviso", until(() -> x.has(m -> m.match(SPlanetLost("mp.giveup.done"))))
			&& !x.has(m -> m.match(SPlanetLost("mp.planet.removed"))) && xs.instance == null && xs.record.uni.space == true);
		check("renunciar: ya no es invitado", guests().indexOf(xs.uid) < 0);
		check("renunciar: su mapa sin el planeta", x.has(m -> m.match(SForeign(_))) && foreignPlanet(x, wpub, pid) == null);
		check("renunciar: el propietario ve la lista sin el", until(() -> w.has(m -> switch( m ) {
			case SAccess(p, _, g): p == pid && !Lambda.exists(g, q -> q.pub == xpub);
			default: false;
		})));
		var denied = Lambda.count(x.msgs, m -> m.match(SPlanetLost("mp.land.denied")));
		x.client.send(CLand(wpub, pid));
		check("renunciar: ya no aterriza", until(() -> Lambda.count(x.msgs, m -> m.match(SPlanetLost("mp.land.denied"))) > denied) && xs.instance == null);
		// sin ser invitado (ni el propietario en el suyo) no cambia nada, ni aviso
		var n = noticeCount(x, "mp.giveup.done");
		x.client.send(CLeaveAccess(wpub, pid));
		w.client.send(CLeaveAccess(wpub, pid));
		until(() -> false, 0.3);
		check("renunciar: sin ser invitado, nada", noticeCount(x, "mp.giveup.done") == n && noticeCount(w, "mp.giveup.done") == 0
			&& server.db.getPlanet(wuid + ":" + pid).owner == wuid);
		// desde el mapa (en el espacio): el aviso, sin SPlanetLost
		w.client.send(CInvite(pid, x.id));
		check("renunciar: invitado otra vez", until(() -> seen(true, PInvited)));
		x.msgs = [];
		x.client.send(CLeaveAccess(wpub, pid));
		check("renunciar: desde el mapa, con su aviso", until(() -> x.notice("mp.giveup.done")) && !x.has(m -> m.match(SPlanetLost(_)))
			&& guests().indexOf(xs.uid) < 0 && foreignPlanet(x, wpub, pid) == null);
		// con la visita de todo el servidor (la pone un gestionnaire): renunciar lo deja de visita, en su mapa sin el boton
		var role = ws.role;
		ws.role = Manager;
		w.client.send(CAccess(pid, true));
		w.client.send(CInvite(pid, x.id));
		check("renunciar: invitado, con la visita del servidor", until(() -> seen(true, PInvited)));
		x.msgs = [];
		x.client.send(CLeaveAccess(wpub, pid));
		check("renunciar: con la visita del servidor, sigue en su mapa de visita, sin poder renunciar", until(() -> x.notice("mp.giveup.done") && seen(false, PVisit))
			&& guests().indexOf(xs.uid) < 0);
		// igual si el propietario le quita el acceso
		w.client.send(CInvite(pid, x.id));
		until(() -> seen(true, PInvited));
		w.client.send(CRemoveGuest(pid, xpub));
		check("renunciar: quitado con la visita del servidor, de visita y sin Renunciar", until(() -> seen(false, PVisit)) && guests().indexOf(xs.uid) < 0);
		w.client.send(CAccess(pid, false));
		w.client.send(CInvite(pid, x.id));
		until(() -> seen(true, PInvited));
		ws.role = role;
	}

	/** inventario que el servidor ha mandado por ultima vez a c (SInventory) */
	/**
	 * El punto de aparicion o, si hay agua o lava cerca, el sitio mas cercano (en espiral) de suelo lleno que suelta algo, sin
	 * liquidos a 14 bloques o menos: lo que se hace alli (hasta 4 bloques al lado, la bomba con radio 8) no lo toca el agua
	 */
	static function dryPoint( w : WorldData ) : { x : Float, y : Float, z : Float } {
		var sp = w.spawnPoint();
		var cx = Std.int(sp.x), cy = Std.int(sp.y);
		for( r in 0...80 )
			for( dy in -r...r + 1 )
				for( dx in -r...r + 1 ) {
					if( Math.abs(dx) != r && Math.abs(dy) != r ) continue;
					var x = (cx + dx + w.size) % w.size, y = (cy + dy + w.size) % w.size;
					var top = w.topCollide(x, y);
					var b = w.block(x, y, top - 1);
					if( b == null || b.type != BTFull || b.getDrop() == null || b.hasFlag(BFIsLava) ) continue;
					if( dryAround(w, x, y, top, 14) ) return { x : x + 0.5, y : y + 0.5, z : top + 0.01 };
				}
		return sp;
	}

	/**
	 * WorldProcess.heated, que solo mira las braises de las casillas de alrededor (heaterGrid), da lo mismo que mirarlas todas: en
	 * los bordes del planeta (dando la vuelta, tambien con x o y fuera de el, como en flood), en los de las casillas y despues de
	 * quitar algunas. Un proceso aparte sobre un mundo generado, sin flujo ni transformaciones: no cambia ningun bloque
	 */
	static function heatGridTest( w : WorldData ) {
		var p = new WorldProcess(w, function( _, _, _, _ ) {});
		p.allowFlow = false;
		p.allowTransforms = false;
		var s = w.size;
		var spots = [[0, 0, 40], [s - 1, 5, 40], [3, s - 2, 41], [s - 4, s - 4, 39], [7, 8, 40], [8, 7, 44], [s >> 1, (s >> 1) + 3, 40], [20, 23, 60]];
		var placed = [for( c in spots ) c];
		for( c in placed ) @:privateAccess p.addHeater(c[0], c[1], c[2]);
		function near( x : Int, y : Int, z : Int ) {
			for( c in placed ) {
				var dx = ((x - c[0]) % s + s) % s, dy = ((y - c[1]) % s + s) % s, dz = z - c[2];
				if( dx > s >> 1 ) dx -= s;
				if( dy > s >> 1 ) dy -= s;
				if( dx * dx + dy * dy + dz * dz < WorldProcess.HEAT_RADIUS * WorldProcess.HEAT_RADIUS ) return true;
			}
			return false;
		}
		function compare( what : String ) {
			var bad = 0, hot = 0, n = 0;
			for( c in spots )
				for( dx in -6...7 )
					for( dy in -6...7 )
						for( dz in -5...6 ) {
							// x, y como las pasa flood: hasta unas celdas fuera del planeta (heated les da la vuelta)
							var x = c[0] + dx, y = c[1] + dy, z = c[2] + dz;
							var got = p.heated(x, y, z), want = near(x, y, z);
							n++;
							if( got != want ) bad++;
							if( want ) hot++;
						}
			check("braises: heated por casillas = todas las braises (" + what + ")", bad == 0 && hot > 0 && @:privateAccess p.heaterGrid != null,
				bad + " distintas de " + n + ", " + hot + " en una esfera");
		}
		compare(placed.length + " braises, bordes del planeta");
		for( i in [1, 4, 6] ) @:privateAccess p.removeHeater(spots[i][0], spots[i][1], spots[i][2]);
		placed = [for( i in 0...spots.length ) if( i != 1 && i != 4 && i != 6 ) spots[i]];
		compare("quitadas 3");
	}

	/** CalendarEvents.isActive (sin la lista de active) y today (un dia por minuto) dan lo mismo que antes, todo el ano */
	static function calendarCheck() {
		var bad = [];
		for( m in 1...13 )
			for( d in 1...32 ) {
				var day = m * 100 + d;
				for( e in CalendarEvents.ALL )
					if( CalendarEvents.isActive(e.id, day) != (CalendarEvents.active(day).indexOf(e.id) >= 0) ) bad.push(e.id + "@" + day);
				if( CalendarEvents.isActive("nada", day) ) bad.push("nada@" + day);
			}
		var today = CalendarEvents.today();
		check("calendario: isActive = active().indexOf, today = dayOf(Clock.now)", bad.length == 0 && CalendarEvents.forcedDay == null
			&& today == CalendarEvents.dayOf(Clock.now()) && CalendarEvents.today() == today
			&& CalendarEvents.isActive("christmas") == (CalendarEvents.active().indexOf("christmas") >= 0), bad.join(" ") + " hoy " + today);
	}

	/** ningun liquido (agua, lava) a r bloques o menos de x, y, z */
	static function dryAround( w : WorldData, x : Int, y : Int, z : Int, r : Int ) : Bool {
		for( dx in -r...r + 1 )
			for( dy in -r...r + 1 )
				for( dz in -r...r + 1 ) {
					var b = z + dz < 1 ? null : w.block(x + dx, y + dy, z + dz);
					if( b != null && b.hasProp(PLiquid) ) return false;
				}
		return true;
	}

	static function lastInv( c : TestClient ) : NetInv {
		var r : NetInv = null;
		for( m in c.msgs ) switch( m ) { case SInventory(_, i): r = i; default: }
		return r;
	}

	static function count( i : NetInv, gi : Int ) : Int {
		var n = 0;
		if( i != null ) for( s in i.t ) if( s != null && s.k == gi ) n += s.n;
		return n;
	}

	static function loots( c : TestClient ) : Map<Int, NetLoot> {
		var m = new Map<Int, NetLoot>();
		for( x in c.msgs ) switch( x ) {
			case SAddLoot(l): m.set(l.id, l);
			case SDeleteLoot(id): m.remove(id);
			default:
		}
		return m;
	}

	/**
	 * Objetos (el servidor es el unico que los crea): romper suelta, recoger es de uno solo (dos a la vez: uno gana), no se pone lo
	 * que no se tiene, tirar, ordenar el inventario sin inventar nada, morir deja un contenedor que otro puede recoger, cantinas
	 * (una persona a la vez, nada se crea al mover), bomba, y todo sigue igual tras parar y volver a arrancar el servidor.
	 */
	static function itemsTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55097);
		clients = [];
		var p = add(new TestClient("Pia", secret(20)));
		p.tcp(55097);
		until(() -> p.welcome != null);
		// el primero es el propietario y empieza en creativo (sin sueltos): a supervivencia
		p.client.send(CSetMode(false));
		p.client.send(CNewGame(false));
		until(() -> p.has(m -> m.match(SRecord(_))));
		check("objetos: inventario del servidor al entrar", until(() -> lastInv(p) != null));
		var pid = TutoSetup.PLANET;
		p.client.send(CLand("", pid));
		until(() -> p.has(m -> m.match(SPlanetData(_, _, _, _, _, _, _, _, _, _))));
		var inst : PlanetInstance = null;
		until(() -> { for( i in @:privateAccess server.worlds.instances ) inst = i; inst != null && inst.ready(); }, 30);
		var w = inst.world;
		// en tierra seca: junto al mar, el agua que entra por lo que se rompe rompe la cantina y la bomba (WorldProcess.canPropagate)
		// cuando le toca, y con la version 1 del generador el punto de aparicion de este planeta esta en la costa
		var sp = dryPoint(w);
		var st = { id : 0, x : sp.x, y : sp.y, z : sp.z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. };
		p.client.send(CState(st));
		var bx = Std.int(sp.x), by = Std.int(sp.y), bz = Std.int(sp.z) - 1;
		var b = w.block(bx, by, bz);
		var drop = b.getDrop().b;
		p.client.send(CBreak(1, bx, by, bz, b.index));

		check("objetos: romper suelta un objeto del servidor", until(() -> Lambda.count(loots(p)) > 0));
		var id = -1, lg = -1;
		for( l in loots(p) ) { id = l.id; lg = l.gi; }
		check("objetos: es lo que suelta el bloque", lg == drop.index);
		p.client.send(CPick(2, id));
		check("objetos: recogido, al inventario", until(() -> count(lastInv(p), drop.index) == 1 && !loots(p).exists(id)));
		p.client.send(CPick(3, id));
		until(() -> p.has(m -> m.match(SInventory(3, _))));
		check("objetos: recoger dos veces no da dos", count(lastInv(p), drop.index) == 1);
		var q = add(new TestClient("Quim", secret(21)));
		q.tcp(55097);
		until(() -> q.welcome != null);
		q.client.send(CNewGame(false));
		until(() -> q.has(m -> m.match(SRecord(_))));
		p.client.send(CInvite(pid, q.id));
		until(() -> q.has(m -> m.match(SForeign(_))) && q.notice("mp.invited"));
		var ppub = server.db.pubOf(@:privateAccess server.sessionById(p.id).uid);
		q.client.send(CLand(ppub, pid));
		until(() -> q.has(m -> m.match(SPlanetData(_, _, _, _, _, _, _, _, _, _))));
		q.client.send(CState({ id : 0, x : sp.x + 0.5, y : sp.y, z : sp.z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		var ux = bx + 1, uz = w.topCollide(bx + 1, by) - 1;
		var under = w.block(ux, by, uz);
		for( c in [p, q] ) c.client.send(CState({ id : 0, x : ux + 0.5, y : by + 0.5, z : uz + 1, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		until(() -> false, 0.2);
		p.client.send(CBreak(4, ux, by, uz, under.index));
		var id2 = -1;
		until(() -> { for( l in loots(q) ) if( l.id != id ) id2 = l.id; id2 >= 0; });
		var dropUnder = under.getDrop() == null ? null : under.getDrop().b;
		p.client.send(CPick(5, id2));
		q.client.send(CPick(1, id2));
		until(() -> p.has(m -> m.match(SInventory(5, _))) && q.has(m -> m.match(SInventory(1, _))));
		var gp = dropUnder == null ? 0 : count(lastInv(p), dropUnder.index) - (dropUnder.index == drop.index ? 1 : 0);
		var gq = dropUnder == null ? 0 : count(lastInv(q), dropUnder.index);
		check("objetos: dos a la vez, solo uno lo coge", dropUnder == null || gp + gq == 1, gp + "+" + gq);
		var rock = Block.get(BRock);
		p.client.send(CState(st));
		until(() -> false, 0.2);
		p.client.send(CPlace(6, bx, by, bz, rock.index, 0, 1));
		check("objetos: no se pone lo que no se tiene", until(() -> p.has(m -> m.match(SSetResult(6, false, _)))) && inst.world.block(bx, by, bz) != rock);
		var slot = -1;
		var pi = lastInv(p);
		for( i in 0...pi.t.length ) if( pi.t[i] != null && pi.t[i].k == drop.index ) slot = i + 1;
		p.client.send(CPlace(7, bx, by, bz, drop.index, 0, slot));
		check("objetos: poner gasta el bloque", until(() -> p.has(m -> m.match(SSetResult(7, true, _)))) && until(() -> count(lastInv(p), drop.index) == 0 || p.has(m -> m.match(SInventory(_, _)))));
		var ps = @:privateAccess server.sessionById(p.id);
		ps.record.inv.t[0] = { k : rock.index, n : 10 };
		ps.record.inv.t[1] = { k : Block.get(BChest).index, n : 1 };
		ps.record.inv.t[2] = { k : Block.get(BArtiBomb).index, n : 1 };
		server.worlds.items.sendInv(ps);
		until(() -> count(lastInv(p), rock.index) == 10);
		p.client.send(CThrow(8, 1, 4));
		check("objetos: tirar 4 rocas", until(() -> count(lastInv(p), rock.index) == 6 && Lambda.exists([for( l in loots(p) ) l], l -> l.gi == rock.index && l.n == 4)));
		var fake = lastInv(p);
		fake.t[3] = { k : rock.index, n : 50 };
		p.client.send(CInvLayout(9, fake));
		until(() -> p.has(m -> m.match(SInventory(9, _))));
		check("objetos: ordenar inventando rocas: no", count(lastInv(p), rock.index) == 6);
		var swap = lastInv(p);
		var tmp = swap.t[0];
		swap.t[0] = swap.t[4];
		swap.t[4] = tmp;
		p.client.send(CInvLayout(10, swap));
		until(() -> p.has(m -> m.match(SInventory(10, _))));
		check("objetos: ordenar sin inventar: si", lastInv(p).t[4] != null && lastInv(p).t[4].k == rock.index && lastInv(p).t[0] == null);
		var cx = bx + 2, cy = by, cz = w.topCollide(bx + 2, by);
		p.client.send(CPlace(11, cx, cy, cz, Block.get(BChest).index, 0, 2));
		until(() -> p.has(m -> m.match(SSetResult(11, true, _))));
		p.client.send(CChestOpen(cx, cy, cz));
		var opened = false;
		until(() -> { for( m in p.msgs ) switch( m ) { case SChest(_, _, _, 0, t, ""): opened = t.length > 0; default: } opened; });
		check("objetos: abrir la cantina", opened);
		q.client.send(CChestOpen(cx, cy, cz));
		check("objetos: la cantina abierta por otro esta ocupada", until(() -> q.has(m -> m.match(SChest(_, _, _, -1, _, "Pia")))));
		var inv0 = lastInv(p);
		var cheat = inv0.t.copy();
		p.client.send(CChestMove(cx, cy, cz, 0, [{ k : rock.index, n : 30 }, null, null, null], { t : cheat, charges : inv0.charges }));
		until(() -> p.has(m -> m.match(SChest(_, _, _, 0, _, ""))) && p.msgs.filter(m -> m.match(SChest(_, _, _, _, _, _))).length >= 2);
		check("objetos: meter en la cantina lo que no se tiene: no", Lambda.count(server.worlds.items != null ? inst.items.chests.get(cx + "," + cy + "," + cz).filter(s -> s != null) : []) == 0);
		var moved = inv0.t.copy();
		var rs = moved[4];
		moved[4] = null;
		p.client.send(CChestMove(cx, cy, cz, 0, [rs, null, null, null], { t : moved, charges : inv0.charges }));
		check("objetos: meter rocas en la cantina", until(() -> p.has(m -> m.match(SChest(_, _, _, 1, _, "")))) && count(lastInv(p), rock.index) == 0);
		chestCheats(p, ps, inst, cx, cy, cz);
		p.client.send(CChestClose);
		p.client.send(CBreak(12, cx, cy, cz, Block.get(BChest).index));
		check("objetos: romper la cantina suelta lo que tenia", until(() -> Lambda.exists([for( l in loots(p) ) l], l -> l.gi == rock.index && l.n == 6)));
		variantsTest(p, ps, w, bx, by, bz);
		laserTest(p, ps, inst, st, bx, by, bz);
		bedrockTest(p, q, ps, inst, st, bx, by, bz);
		licenseBonusTest(p, q);
		deathNotices(p, q);
		var qinv0 = count(lastInv(q), rock.index);
		ps.record.inv.t[0] = { k : rock.index, n : 5 };
		server.worlds.items.sendInv(ps);
		until(() -> count(lastInv(p), rock.index) == 5);
		p.client.send(CDeath(false));
		check("objetos: al morir, el inventario va a un contenedor", until(() -> count(lastInv(p), rock.index) == 0 && Lambda.exists([for( l in loots(q) ) l], l -> l.container)));
		var cont = Lambda.find([for( l in loots(q) ) l], l -> l.container);
		// el contenedor cae hasta el suelo: Quim va a donde se ha parado
		var sd : ServerItems.ServerDrop = null;
		until(() -> { sd = inst.items.drops.get(cont.id); sd != null && sd.rested; });
		q.client.send(CState({ id : 0, x : sd.x, y : sd.y, z : sd.z - 0.5, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		until(() -> false, 0.3);
		q.client.send(CPick(2, cont.id));
		check("objetos: otro jugador recoge el contenedor", until(() -> count(lastInv(q), rock.index) >= qinv0 + 5));
		deathContainerFit(p, ps, q, inst, cont.id);
		turnAndFly(p, q, inst);
		var bombGi = Block.get(BArtiBomb).index;
		ps.record.inv.t[2] = { k : bombGi, n : 1 };
		server.worlds.items.sendInv(ps);
		until(() -> count(lastInv(p), bombGi) == 1);
		var ox = bx + 4, oy = by, oz = w.topCollide(bx + 4, by);
		p.client.send(CPlace(13, ox, oy, oz, bombGi, 0, 3));
		until(() -> p.has(m -> m.match(SSetResult(13, true, _))));
		p.client.send(CState({ id : 0, x : ox + 2.5, y : oy + 0.5, z : oz, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		until(() -> false, 0.2);
		p.client.send(CActivate(ox, oy, oz));
		check("objetos: la bomba explota (efecto y dano)", until(() -> p.has(m -> m.match(SBomb(_, _, _))) && p.has(m -> m.match(SHit(_)))) && inst.world.block(ox, oy, oz) == null);
		server.worlds.commit();
		var keep = count(lastInv(q), rock.index);
		server.stop();
		clients = [];
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55097);
		var q2 = add(new TestClient("Quim", secret(21)));
		q2.tcp(55097);
		check("objetos: tras volver a arrancar, el inventario sigue", until(() -> lastInv(q2) != null) && count(lastInv(q2), rock.index) == keep);
		server.stop();
		clients = [];
	}

	/**
	 * Panneaux en bois (ServerSigns): el texto lo manda una sola vez quien lo acaba de poner; el servidor lo limpia (3 lineas de 15
	 * como mucho), lo guarda (planet_signs), lo apunta en el registro del chat y lo manda a los del planeta y a los que llegan despues
	 * (SSigns); romperlo lo borra. El segundo texto, el de otro, una linea larga, sin derecho de construir, con el planeta lleno o
	 * demasiado deprisa: nada. Con la cometa acabada: cometTest.
	 */
	static function signTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55210);
		clients = [];
		var p = add(new TestClient("Pia", secret(90)));
		p.tcp(55210);
		until(() -> p.welcome != null);
		p.client.send(CSetMode(false));
		p.client.send(CNewGame(false));
		until(() -> p.has(m -> m.match(SRecord(_))) && lastInv(p) != null);
		var pid = TutoSetup.PLANET;
		p.client.send(CLand("", pid));
		until(() -> p.has(m -> m.match(SPlanetData(_, _, _, _, _, _, _, _, _, _))));
		var inst : PlanetInstance = null;
		until(() -> { for( i in @:privateAccess server.worlds.instances ) inst = i; inst != null && inst.ready(); }, 30);
		var w = inst.world, sp = dryPoint(w);
		function stand( c : TestClient ) {
			c.client.send(CState({ id : 0, x : sp.x, y : sp.y, z : sp.z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		}
		stand(p);
		function invite( name : String, n : Int ) : TestClient {
			var c = add(new TestClient(name, secret(n)));
			c.tcp(55210);
			until(() -> c.welcome != null);
			c.client.send(CNewGame(false));
			until(() -> c.has(m -> m.match(SRecord(_))));
			p.client.send(CInvite(pid, c.id));
			until(() -> c.has(m -> m.match(SForeign(_))) && c.notice("mp.invited"));
			c.client.send(CLand(server.db.pubOf(@:privateAccess server.sessionById(p.id).uid), pid));
			until(() -> c.has(m -> m.match(SPlanetData(_, _, _, _, _, _, _, _, _, _))));
			stand(c);
			return c;
		}
		var q = invite("Quim", 91);
		var sign = Block.get(BWoodSign), post = Block.get(BWoodSignPost);
		var ps = @:privateAccess server.sessionById(p.id), qs = @:privateAccess server.sessionById(q.id);
		for( s in [ps, qs] ) {
			s.record.inv.t[0] = { k : sign.index, n : 20 };
			server.worlds.items.sendInv(s);
		}
		until(() -> count(lastInv(p), sign.index) == 20 && count(lastInv(q), sign.index) == 20);
		until(() -> false, 0.2);
		// las celdas, en fila junto al punto de aparicion (dentro del alcance), cada una sobre el suelo
		var bx = Std.int(sp.x), by = Std.int(sp.y), seq = 100;
		function cell( i : Int ) {
			var x = (bx + 2 + (i % 5)) % w.size, y = (by + 1 + Std.int(i / 5)) % w.size;
			return { x : x, y : y, z : w.topCollide(x, y) };
		}
		// panneau sobre un poste (gi: el del inventario es el de la pared, el servidor acepta sus variantes: Block.getMain)
		function place( c : TestClient, at : { x : Int, y : Int, z : Int } ) : Bool {
			var n = ++seq;
			c.client.send(CPlace(n, at.x, at.y, at.z, post.index, 0, 1));
			return until(() -> result(c, n) != null) && result(c, n) == true;
		}
		function write( c : TestClient, at : { x : Int, y : Int, z : Int }, l : Array<String> ) {
			c.client.send(CSignSet(at.x, at.y, at.z, l[0], l[1], l[2]));
			until(() -> false, 0.2);
		}
		function text( at : { x : Int, y : Int, z : Int } ) : String {
			var l = server.worlds.signs.textAt(inst, at.x, at.y, at.z);
			return l == null ? null : l.join("|");
		}
		// lo ultimo que le ha llegado a c de cada celda (SSigns)
		function seen( c : TestClient ) : Map<String, String> {
			var r = new Map<String, String>();
			for( m in c.msgs ) switch( m ) {
				case SSigns(l): for( n in l ) r.set(n.x + "," + n.y + "," + n.z, n.l.join("|"));
				default:
			}
			return r;
		}
		inline function k( at : { x : Int, y : Int, z : Int } ) return at.x + "," + at.y + "," + at.z;
		var a = cell(0);
		check("panneaux: se pone (variante del poste desde el del inventario)", place(p, a) && Sign.isSign(w.block(a.x, a.y, a.z)));
		write(p, a, ["Bienvenue", "  chez\tPia\u0007 ", "Été"]);
		var want = [for( l in ["Bienvenue", "  chez\tPia\u0007 ", "Été"] ) SafeText.clean(l, Msg.SIGN_LINE_READ)].join("|");
		check("panneaux: el texto, limpio, en el servidor", text(a) == want && want.indexOf("\t") < 0 && want.indexOf("\u0007") < 0, text(a));
		check("panneaux: le llega a los del planeta", until(() -> seen(q).get(k(a)) == want && seen(p).get(k(a)) == want), seen(q).get(k(a)));
		var log = try sys.io.File.getContent(server.files.dir + "/chat.log") catch( e : Dynamic ) "";
		check("panneaux: en el registro del chat (quien, donde, que)", log.indexOf("[sign " + inst.key + " " + k(a) + "] Pia") >= 0 && log.indexOf("Bienvenue") >= 0);
		write(p, a, ["Autre", "", ""]);
		check("panneaux: un segundo texto: no", text(a) == want);
		write(q, a, ["Quim", "", ""]);
		check("panneaux: el de otro: no", text(a) == want && seen(p).get(k(a)) == want);
		var b = cell(1);
		place(q, b);
		write(q, b, ["1234567890123456", "", ""]);
		check("panneaux: una linea de 16 caracteres: no", text(b) == null);
		write(q, b, ["Court", "", ""]);
		check("panneaux: y ya no se escribe (una sola vez)", text(b) == null);
		var c = cell(2);
		place(q, c);
		var rights = qs.rights;
		qs.rights &= ~(RBuild : Int);
		write(q, c, ["Sans droit", "", ""]);
		qs.rights = rights;
		check("panneaux: sin derecho de construir: no", text(c) == null);
		// lleno: PER_PLANET con texto (falsos, en celdas sin panneau: no se mandan)
		var fake = [for( i in 0...ServerSigns.PER_PLANET - 1 ) "1," + i + ",1"];
		for( f in fake ) inst.items.signs.set(f, ["x", "", ""]);
		var d = cell(3);
		place(p, d);
		write(p, d, ["Plein", "", ""]);
		check("panneaux: con el planeta lleno: no, y se avisa", text(d) == null && until(() -> p.notice("mp.sign.full")));
		for( f in fake ) inst.items.signs.remove(f);
		// deprisa: el ritmo (Session.signRate) para alguno
		var fast = 0;
		for( i in 4...10 ) {
			var e = cell(i);
			if( !place(p, e) ) continue;
			p.client.send(CSignSet(e.x, e.y, e.z, "Vite " + i, "", ""));
			if( text(e) == null ) until(() -> text(e) != null, 0.05);
			if( text(e) != null ) fast++;
		}
		check("panneaux: demasiado deprisa: se para y se avisa", until(() -> p.notice("mp.sign.slow")) && fast < 6, "" + fast);
		var r = invite("Rita", 92);
		until(() -> seen(r).get(k(a)) == want);
		var got = seen(r);
		check("panneaux: al llegar, los que hay (solo los escritos)", got.get(k(a)) == want && !got.exists(k(b)) && !got.exists(k(c)) && !got.exists(k(d))
			&& Lambda.count(got) == 1 + fast, [for( key => v in got ) key + "=" + v].join(" "));
		// tras volver a arrancar, siguen (planet_signs)
		server.worlds.commit();
		server.stop();
		clients = [];
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55210);
		p = add(new TestClient("Pia", secret(90)));
		p.tcp(55210);
		until(() -> p.welcome != null && p.has(m -> m.match(SRecord(_))));
		p.client.send(CLand("", pid));
		check("panneaux: tras volver a arrancar, siguen", until(() -> seen(p).get(k(a)) == want, 30));
		inst = null;
		until(() -> { for( i in @:privateAccess server.worlds.instances ) inst = i; inst != null && inst.ready(); }, 30);
		w = inst.world;
		stand(p);
		until(() -> false, 0.2);
		var blk = w.block(a.x, a.y, a.z);
		p.client.send(CBreak(++seq, a.x, a.y, a.z, blk.index));
		check("panneaux: romperlo borra el texto", until(() -> result(p, seq) != null) && result(p, seq) == true && text(a) == null);
		var s2 = invite("Sam", 93);
		until(() -> false, 0.3);
		check("panneaux: roto, ya no se manda al llegar", !seen(s2).exists(k(a)));
		server.stop();
		clients = [];
	}

	/** el ok de la respuesta del servidor (SSetResult) a la orden seq de c; null si aun no ha llegado */
	static function result( c : TestClient, seq : Int ) : Null<Bool> {
		var r : Null<Bool> = null;
		for( m in c.msgs ) switch( m ) { case SSetResult(s, ok, _) if( s == seq ): r = ok; default: }
		return r;
	}

	/**
	 * Lo que el servidor mira al romper, poner, tirar y en las cantinas (anadido del port). El agua puesta lleva el nivel del juego
	 * (con el del mensaje, 0 era agua del mar, que inunda sin fin); solo se rompe lo que el laser apunta (no el agua) o la hierba
	 * alta que se pisa al poner; una pose o una rotura rechazadas devuelven la celda y el inventario (quedaba un kube de menos, y
	 * sin derecho a construir la celda volvia vacia); un visitante no tira nada al planeta; lo tirado a bordo con un estado muy alto
	 * no corta la conexion; una cantina abierta deja de ser de quien se aleja o no mueve nada en ella, y de lejos no se usa.
	 */
	static function actionsTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		// sin el anti-triche (el de PC, por defecto): los estados valen tal cual
		server.cheat.enabled = false;
		server.listen("127.0.0.1", 55126);
		clients = [];
		// Olga, la primera: propietaria del servidor, en creativo
		var own = add(new TestClient("Olga", secret(200)));
		own.tcp(55126);
		until(() -> own.welcome != null);
		var pia = add(new TestClient("Pia", secret(201)));
		var quim = add(new TestClient("Quim", secret(202)));
		var vic = add(new TestClient("Vic", secret(203)));
		var all = [pia, quim, vic];
		for( c in all ) c.tcp(55126);
		until(() -> Lambda.foreach(all, c -> c.welcome != null));
		for( c in all ) c.client.send(CNewGame(false));
		until(() -> Lambda.foreach(all, c -> c.has(m -> m.match(SRecord(_)))));
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		var ps = sess(pia), qs = sess(quim), vs = sess(vic);
		var pid = TutoSetup.PLANET;
		pia.client.send(CLand("", pid));
		check("acciones: el planeta de Pia listo", until(() -> ps.instance != null && ps.instance.ready(), 90));
		// Quim y Vic, invitados; Vic pasa a visitante (como con la visita de todo el servidor: solo mira)
		for( c in [quim, vic] ) pia.client.send(CInvite(pid, c.id));
		until(() -> quim.notice("mp.invited") && vic.notice("mp.invited"));
		var ppub = server.db.pubOf(ps.uid);
		for( c in [quim, vic] ) c.client.send(CLand(ppub, pid));
		check("acciones: Quim y Vic en el planeta de Pia", until(() -> qs.instance == ps.instance && vs.instance == ps.instance, 30),
			quim.lastEvent() + " " + vic.lastEvent());
		vs.rights = (REnter : Int) | (RVisitor : Int);
		var inst = ps.instance, w = inst.world, size = w.size, sp = dryPoint(w);
		var bx = Std.int(sp.x), by = Std.int(sp.y);
		function st( x : Float, y : Float, z : Float ) : NetState
			return { id : 0, x : x, y : y, z : z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. };
		function at( s : GameServer.Session, x : Float, y : Float, z : Float ) : Bool
			return s.pos != null && Math.abs(s.pos.x - x) < 0.001 && Math.abs(s.pos.y - y) < 0.001 && Math.abs(s.pos.z - z) < 0.001;
		function goTo( c : TestClient, s : GameServer.Session, x : Float, y : Float, z : Float ) {
			c.client.send(CState(st(x, y, z)));
			return until(() -> at(s, x, y, z));
		}
		var rock = Block.get(BRock), water = Block.get(BWater), chest = Block.get(BChest), herb = Block.get(BHighHerb1);
		function give( c : TestClient, s : GameServer.Session ) {
			for( i in 0...s.record.inv.t.length ) s.record.inv.t[i] = null;
			s.record.inv.t[0] = { k : rock.index, n : 10 };
			s.record.inv.t[1] = { k : water.index, n : 2 };
			s.record.inv.t[2] = { k : chest.index, n : 1 };
			server.worlds.items.sendInv(s);
			until(() -> count(lastInv(c), rock.index) == 10);
		}
		for( c in all ) {
			give(c, sess(c));
			goTo(c, sess(c), sp.x, sp.y, sp.z);
		}
		var seq = 100;
		function answer( c : TestClient, q : Int ) : Null<Bool> {
			until(() -> result(c, q) != null, 2);
			return result(c, q);
		}
		// la celda que manda el servidor con su respuesta a la orden q
		function answerValue( c : TestClient, q : Int ) : Null<Int> {
			var v : Null<Int> = null;
			until(() -> { for( m in c.msgs ) switch( m ) { case SSetResult(s, _, cur) if( s == q ): v = cur; default: } v != null; }, 2);
			return v;
		}
		function invAck( c : TestClient, q : Int ) return until(() -> c.has(m -> switch( m ) { case SInventory(a, _): a >= q; default: false; }), 2);
		function top( x : Int ) return w.topCollide(x % size, by);

		// 1) solo se rompe lo que el laser apunta (el agua no: al final, que corre); si la hierba alta que se pisa al poner, y la tierra
		var hx = (bx + 5) % size, hz = top(hx);
		w.setBlock(hx, by, hz, herb);
		var q = ++seq;
		pia.client.send(CBreak(q, hx, by, hz, herb.index));
		var q2 = ++seq;
		pia.client.send(CPlace(q2, hx, by, hz, rock.index, 0, 1));
		check("acciones: la hierba alta se rompe para poner encima, como en el juego", answer(pia, q) == true && answer(pia, q2) == true && w.block(hx, by, hz) == rock);
		var gx = (bx + 1) % size, gz = top(gx) - 1, ground = w.block(gx, by, gz);
		q = ++seq;
		pia.client.send(CBreak(q, gx, by, gz, ground.index));
		check("acciones: la tierra se rompe", answer(pia, q) == true && w.block(gx, by, gz) == null);

		// 2) una pose rechazada (lejos) devuelve el inventario hasta esa orden; sin derecho a construir, la celda es la del servidor
		var rocks = count(lastInv(pia), rock.index);
		var fx = (bx + 25) % size, fz = top(fx);
		q = ++seq;
		pia.client.send(CPlace(q, fx, by, fz, rock.index, 0, 1));
		check("acciones: pose rechazada, el inventario vuelve hasta esa orden", answer(pia, q) == false && invAck(pia, q)
			&& count(lastInv(pia), rock.index) == rocks);
		var vx = (bx + 2) % size, vz = top(vx) - 1, vb = w.block(vx, by, vz);
		q = ++seq;
		vic.client.send(CBreak(q, vx, by, vz, vb.index));
		var v = answerValue(vic, q);
		check("acciones: un visitante no rompe, y la celda vuelve a ser la del servidor", result(vic, q) == false && v != null
			&& v == w.valueAt(((vx + by * size) << WorldData.ZBITS) | vz) && v != 0, "" + v);
		q = ++seq;
		vic.client.send(CPlace(q, vx, by, vz + 1, rock.index, 0, 1));
		check("acciones: un visitante no pone, y su inventario vuelve", answer(vic, q) == false && invAck(vic, q) && count(lastInv(vic), rock.index) == 10);

		// 3) tirar al planeta: un visitante no; un invitado si
		var drops = Lambda.count(inst.items.drops);
		q = ++seq;
		vic.client.send(CThrow(q, 1, 1));
		check("acciones: un visitante no tira nada al planeta", invAck(vic, q) && count(lastInv(vic), rock.index) == 10
			&& Lambda.count(inst.items.drops) == drops);
		q = ++seq;
		quim.client.send(CThrow(q, 1, 1));
		check("acciones: un invitado tira", invAck(quim, q) && count(lastInv(quim), rock.index) == 9 && Lambda.count(inst.items.drops) == drops + 1);

		// 4) la cantina abierta por Pia: ocupada para Quim mientras la usa; de Quim si Pia se aleja o no mueve nada en ella
		var cx = (bx + 2) % size, cy = (by + 2) % size, cz = w.topCollide(cx, cy);
		q = ++seq;
		pia.client.send(CPlace(q, cx, cy, cz, chest.index, 0, 3));
		answer(pia, q);
		var key = cx + "," + cy + "," + cz;
		function opened( c : TestClient, from : Int ) : Bool {
			for( i in from...c.msgs.length ) switch( c.msgs[i] ) { case SChest(x, y, z, ver, _, ""): if( x == cx && y == cy && z == cz && ver >= 0 ) return true; default: }
			return false;
		}
		function busy( c : TestClient, from : Int ) : Bool {
			for( i in from...c.msgs.length ) switch( c.msgs[i] ) { case SChest(x, y, z, -1, _, b): if( x == cx && y == cy && z == cz && b != "" ) return true; default: }
			return false;
		}
		function closed( c : TestClient, from : Int ) : Bool {
			for( i in from...c.msgs.length ) switch( c.msgs[i] ) { case SChest(x, y, z, -1, _, ""): if( x == cx && y == cy && z == cz ) return true; default: }
			return false;
		}
		function ask( c : TestClient ) : Int {
			var from = c.msgs.length;
			c.client.send(CChestOpen(cx, cy, cz));
			until(() -> opened(c, from) || busy(c, from), 2);
			return from;
		}
		var pf = ask(pia);
		var qf = ask(quim);
		check("acciones: abierta por Pia, ocupada para Quim", opened(pia, pf) && busy(quim, qf));
		pf = pia.msgs.length;
		goTo(pia, ps, (sp.x + 20) % size, sp.y, sp.z);
		qf = ask(quim);
		check("acciones: Pia se aleja sin cerrarla: Quim la abre y a Pia se le cierra", opened(quim, qf) && until(() -> closed(pia, pf), 1));
		goTo(pia, ps, sp.x, sp.y, sp.z);
		pf = ask(pia);
		check("acciones: abierta hace poco por Quim, ocupada para Pia", busy(pia, pf) && inst.items.leases.get(key) == qs);
		ServerItems.LEASE_IDLE = 0.5;
		until(() -> false, 0.7);
		qf = quim.msgs.length;
		pf = ask(pia);
		ServerItems.LEASE_IDLE = 120;
		check("acciones: sin mover nada en ella un rato, Pia la abre y a Quim se le cierra", opened(pia, pf) && until(() -> closed(quim, qf), 1));
		var inv0 = lastInv(pia), moved = inv0.t.copy();
		moved[0] = null;
		goTo(pia, ps, (sp.x + 20) % size, sp.y, sp.z);
		pf = pia.msgs.length;
		pia.client.send(CChestMove(cx, cy, cz, inst.items.chestVer.exists(key) ? inst.items.chestVer.get(key) : 0, [inv0.t[0], null, null, null],
			{ t : moved, charges : inv0.charges }));
		until(() -> closed(pia, pf), 1);
		check("acciones: de lejos no se mete nada en ella y se le cierra", closed(pia, pf) && inst.items.chests.get(key).filter(s -> s != null).length == 0
			&& ps.record.inv.t[0] != null && ps.record.inv.t[0].k == rock.index);

		// 5) el agua puesta: el nivel lo pone el servidor, el del juego (WorldProcess.PLACED), no el del mensaje (0: agua del mar, que
		// inunda sin fin); y no se rompe. Lo ultimo: el agua puesta corre y rompe las cantinas que alcanza
		goTo(pia, ps, sp.x, sp.y, sp.z);
		var wx = (bx + 3) % size, wz = top(wx);
		q = ++seq;
		pia.client.send(CPlace(q, wx, by, wz, water.index, 0, 2));
		check("acciones: el agua puesta con nivel 0 no es agua del mar", answer(pia, q) == true && w.block(wx, by, wz) == water
			&& w.waterLevelAt(wx, by, wz) == WorldProcess.PLACED, "nivel " + w.waterLevelAt(wx, by, wz));
		q = ++seq;
		pia.client.send(CBreak(q, wx, by, wz, water.index));
		check("acciones: el agua no se rompe", answer(pia, q) == false && w.block(wx, by, wz) == water);

		// 6) a bordo con un estado muy alto (Msg.readState deja hasta 10000): lo tirado queda en la nave y no corta la conexion
		give(pia, ps);
		goTo(pia, ps, sp.x, sp.y, 9999.5);
		var from = pia.msgs.length;
		q = ++seq;
		pia.client.send(CThrow(q, 1, 1));
		var shipLoot : NetLoot = null;
		until(() -> { for( i in from...pia.msgs.length ) switch( pia.msgs[i] ) { case SAddLoot(l): shipLoot = l; default: } shipLoot != null || pia.closed; }, 2);
		check("acciones: lo tirado a bordo muy alto queda en la nave y Pia sigue conectada", !pia.closed && shipLoot != null
			&& shipLoot.z <= WorldData.SHIP_Z + WorldData.HEIGHT + 2, shipLoot == null ? pia.lastEvent() : "z " + shipLoot.z);
		check("acciones: todos siguen conectados", Lambda.foreach([own, pia, quim, vic], c -> !c.closed && c.kicked == null));
		server.stop();
		clients = [];
	}

	/**
	 * Contenedor del equipo que no cabe entero (ServerItems.pick): con el inventario lleno el servidor dice que no (SAddLoot: el
	 * suelto vuelve a verse) y no echa a nadie; a medias, el que lo pide lo vuelve a ver (antes se quedaba escondido para el hasta
	 * cambiar de planeta) y dentro queda lo que no cabia; con sitio se lleva el resto. Que el juego no lo vuelva a pedir sin parar
	 * es de Drops.update (refused), que aqui no corre.
	 */
	/**
	 * Un juego de antes que ha girado mucho rato hacia el mismo lado (yaw sin limite) no se echa: los demas lo ven con el yaw en
	 * -PI..PI. La nave pilotada mucho rato en linea recta (desplazamiento mas alla de COORD_MAX) tampoco: queda en 0..size-1.
	 */
	static function turnAndFly( p : TestClient, q : TestClient, inst : PlanetInstance ) {
		var qs = @:privateAccess server.sessionById(q.id);
		if( qs == null || qs.pos == null ) {
			check("yaw de 5000: el jugador sigue dentro", false, q.lastEvent());
			return;
		}
		var at = qs.pos;
		q.client.send(CState({ id : 0, x : at.x, y : at.y, z : at.z, yaw : 5000.25, pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		var size = inst.world.size;
		q.client.send(CShipOffset(size * 30 + 7, -size * 20 - 5));
		var yaw : Null<Float> = null;
		until(() -> {
			for( m in p.msgs ) switch( m ) {
				case SStates(l): for( st in l ) if( st.id == q.id && st.yaw != 0 ) yaw = st.yaw;
				default:
			}
			yaw != null && qs.shipDX == 7;
		});
		check("yaw de 5000: no se echa y los demas lo ven en -PI..PI", q.kicked == null && !q.closed && yaw != null && Math.abs(yaw) <= Math.PI
			&& Math.abs(Math.cos(yaw) - Math.cos(5000.25)) < 1e-3, "" + yaw);
		check("desplazamiento de la nave lejano: no se echa y queda en el planeta", q.kicked == null && qs.shipDX == 7 && qs.shipDY == size - 5,
			qs.shipDX + "," + qs.shipDY);
		q.client.send(CState({ id : 0, x : at.x, y : at.y, z : at.z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
	}

	static function deathContainerFit( p : TestClient, ps : GameServer.Session, q : TestClient, inst : PlanetInstance, oldId : Int ) {
		var rock = Block.get(BRock), wood = Block.get(BWood), iron = Block.get(BIron);
		var pi = ps.record.inv;
		for( k in 0...pi.t.length ) pi.t[k] = null;
		pi.charges.splice(0, pi.charges.length);
		pi.t[0] = { k : rock.index, n : 5 };
		pi.t[1] = { k : wood.index, n : 3 };
		server.worlds.items.sendInv(ps);
		until(() -> count(lastInv(p), wood.index) == 3);
		p.client.send(CDeath(false));
		var cont : NetLoot = null;
		check("objetos: segundo contenedor", until(() -> { cont = Lambda.find([for( l in loots(q) ) l], l -> l.container && l.id != oldId); cont != null; }));
		if( cont == null ) return;
		var sd : ServerItems.ServerDrop = null;
		until(() -> { sd = inst.items.drops.get(cont.id); sd != null && sd.rested; });
		q.client.send(CState({ id : 0, x : sd.x, y : sd.y, z : sd.z - 0.5, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		until(() -> false, 0.3);
		var qs = @:privateAccess server.sessionById(q.id);
		if( qs == null ) {
			check("objetos: el que recoge sigue dentro", false, q.lastEvent());
			return;
		}
		var qi = qs.record.inv;
		for( k in 0...qi.t.length ) qi.t[k] = { k : iron.index, n : iron.getMax(qi.maxWeight) };
		qi.charges.splice(0, qi.charges.length);
		server.worlds.items.sendInv(qs);
		function seen() return q.msgs.filter(m -> switch( m ) { case SAddLoot(l): l.id == cont.id; default: false; }).length;
		function inside( b : Block ) {
			var d = inst.items.drops.get(cont.id), n = 0;
			if( d != null && d.loot != null ) for( s in d.loot.t ) if( s != null && s.k == b.index ) n += s.n;
			return n;
		}
		var seen0 = seen();
		q.client.send(CPick(20, cont.id));
		check("objetos: contenedor lleno: vuelve a verse, sigue entero y no se echa",
			until(() -> q.has(m -> m.match(SInventory(20, _)))) && seen() == seen0 + 1 && inside(rock) == 5 && inside(wood) == 3 && q.kicked == null && !q.closed);
		qi.t[0] = null;
		server.worlds.items.sendInv(qs);
		q.client.send(CPick(21, cont.id));
		until(() -> q.has(m -> m.match(SInventory(21, _))));
		check("objetos: contenedor a medias: vuelve a verse con lo que no cabia", seen() == seen0 + 2 && loots(q).exists(cont.id)
			&& count(lastInv(q), rock.index) == 5 && inside(rock) == 0 && inside(wood) == 3, seen() - seen0 + " " + count(lastInv(q), rock.index) + " " + inside(wood));
		qi.t[1] = null;
		server.worlds.items.sendInv(qs);
		q.client.send(CPick(22, cont.id));
		check("objetos: con sitio se lleva el resto y el contenedor desaparece",
			until(() -> count(lastInv(q), wood.index) == 3 && !loots(q).exists(cont.id)) && !inst.items.drops.exists(cont.id) && q.kicked == null);
	}

	/**
	 * Variantes giradas (la puerta blindada en Y por BFFlip, un tableau en sus giros por BFOnWall): el inventario tiene el bloque
	 * principal (getMain, el que se recoge) y el cliente manda la variante que pone (GameView.placedBlock). Se pone gastando el
	 * principal; la variante de otro bloque no; romperla suelta el principal.
	 */
	static function variantsTest( p : TestClient, ps : GameServer.Session, w : WorldData, bx : Int, by : Int, bz : Int ) {
		var door = Block.get(BShipDoor), doorY = Block.get(BShipDoorY), rock = Block.get(BRock);
		var paint = Block.get(BKubePaintingYellowFlowers), other = Block.get(BKubePaintingSculptureTurn1);
		ps.record.inv.t[5] = { k : door.index, n : 1 };
		ps.record.inv.t[6] = { k : paint.index, n : 3 };
		ps.record.inv.t[7] = { k : rock.index, n : 1 };
		server.worlds.items.sendInv(ps);
		until(() -> count(lastInv(p), door.index) == 1 && count(lastInv(p), paint.index) == 3);
		// a la altura de sus pies (no en lo alto de la columna: un arbol la deja fuera de su alcance)
		function cell( x : Int, y : Int ) : Int {
			var z = bz + 1;
			while( w.block(x, y, z) != null && !w.block(x, y, z).canOverride() ) z++;
			return z;
		}
		function place( seq : Int, x : Int, y : Int, z : Int, b : Block, slot : Int ) : Null<Bool> {
			p.client.send(CPlace(seq, x, y, z, b.index, 0, slot));
			until(() -> result(p, seq) != null);
			return result(p, seq);
		}
		var vx = bx - 2, z0 = cell(vx, by);
		check("variantes: la puerta en Y no sale de una casilla de rocas", place(20, vx, by, z0, doorY, 8) == false
			&& w.block(vx, by, z0) != doorY && count(lastInv(p), rock.index) == 1);
		check("variantes: el giro de otro tableau no sale de este", place(21, vx, by, z0, other, 7) == false
			&& w.block(vx, by, z0) != other && count(lastInv(p), paint.index) == 3);
		check("variantes: la puerta en Y sale de la casilla de la puerta", place(22, vx, by, z0, doorY, 6) == true
			&& w.block(vx, by, z0) == doorY && until(() -> count(lastInv(p), door.index) == 0));
		for( t in 1...4 ) {
			var turned = Block.all[paint.index + t], z = cell(vx - t, by);
			check("variantes: el tableau girado " + t + " sale de la casilla del tableau", turned.getMain() == paint
				&& place(22 + t, vx - t, by, z, turned, 7) == true && w.block(vx - t, by, z) == turned);
		}
		check("variantes: los 3 giros gastan los 3 tableaux", until(() -> count(lastInv(p), paint.index) == 0));
		p.client.send(CBreak(26, vx, by, z0, doorY.index));
		check("variantes: romper la puerta en Y suelta la puerta", until(() -> Lambda.exists([for( l in loots(p) ) l], l -> l.gi == door.index)));
		ps.record.inv.t[7] = null;
		server.worlds.items.sendInv(ps);
		until(() -> count(lastInv(p), rock.index) == 0);
	}

	/**
	 * Cantina con un juego trucado (la de itemsTest, abierta, con unas rocas): una pila por encima del maximo del juego (Chest: el
	 * del inventario) no entra aunque las cuentas cuadren; una carga repetida con un contador a 0 delante se junta (si no, lo
	 * recogido iba a ese contador y pasaba del maximo); la misma cantina con x + size (block da la vuelta) no se abre como otra.
	 */
	static function chestCheats( p : TestClient, ps : GameServer.Session, inst : PlanetInstance, cx : Int, cy : Int, cz : Int ) {
		var rock = Block.get(BRock), max = rock.getMax(ps.record.inv.maxWeight);
		var key = cx + "," + cy + "," + cz;
		var had = inst.items.chests.get(key)[0].n;
		ps.record.inv.t[0] = { k : rock.index, n : max };
		ps.record.inv.t[1] = { k : rock.index, n : max };
		server.worlds.items.sendInv(ps);
		until(() -> count(lastInv(p), rock.index) == 2 * max);
		var c = lastChest(p), inv = lastInv(p);
		var t = [for( s in inv.t ) s == null ? null : { k : s.k, n : s.n }];
		t[0] = t[1] = null;
		var replies = Lambda.count(p.msgs, m -> m.match(SChest(_, _, _, _, _, _)));
		p.client.send(CChestMove(cx, cy, cz, c.ver, [{ k : rock.index, n : had + max }, { k : rock.index, n : max }, null, null], { t : t, charges : inv.charges }));
		check("cantina: una pila por encima del maximo del juego: no", until(() -> Lambda.count(p.msgs, m -> m.match(SChest(_, _, _, _, _, _))) > replies)
			&& inst.items.chests.get(key)[0].n == had && inst.items.chests.get(key)[1] == null && count(lastInv(p), rock.index) == 2 * max);
		ps.record.inv.t[0] = ps.record.inv.t[1] = null;
		// 30 amarillas y otra entrada amarilla a 0 delante: recoger 99 deja el maximo (99), no 129
		var yellow = Type.enumIndex(Common.ChargeKind.CYellow), ymax = StorageData.invChargeMax()[yellow];
		function yellows() return Lambda.fold(ps.record.inv.charges, (x, n) -> x.c == yellow ? n + x.n : n, 0);
		for( x in ps.record.inv.charges.copy() ) if( x.c == yellow ) ps.record.inv.charges.remove(x);
		ps.record.inv.charges.push({ c : yellow, n : 30 });
		server.worlds.items.sendInv(ps);
		until(() -> count(lastInv(p), rock.index) == 0);
		c = lastChest(p);
		inv = lastInv(p);
		p.client.send(CChestMove(cx, cy, cz, c.ver, c.t, { t : inv.t, charges : [{ c : yellow, n : 0 }].concat([for( x in inv.charges ) { c : x.c, n : x.n }]) }));
		until(() -> lastChest(p).ver == c.ver + 1);
		server.worlds.items.devGive(ps, Block.get(BYellowCharge), 99);
		check("cantina: una carga repetida a 0 se junta (recoger no pasa del maximo)", lastChest(p).ver == c.ver + 1
			&& Lambda.count(ps.record.inv.charges, x -> x.c == yellow) == 1 && yellows() == ymax, "amarillas " + yellows() + " en " + ps.record.inv.charges);
		p.client.send(CChestClose);
		var size = inst.world.size;
		p.client.send(CChestOpen(cx + size, cy, cz));
		until(() -> false, 0.3);
		check("cantina: la misma con x + size no se abre como otra", !p.has(m -> switch( m ) { case SChest(x, _, _, _, _, _): x == cx + size; default: false; })
			&& !inst.items.chests.exists((cx + size) + "," + cy + "," + cz) && !inst.items.leases.exists((cx + size) + "," + cy + "," + cz));
	}

	/**
	 * Las reglas del laser en el servidor (ServerItems.mineCharge), con un juego trucado que no manda CCharge: la roca madre no se
	 * rompe; el coeur noir (hielo negro claro, PRequireCharge) sin carga rosa tampoco; con ella se rompe y se gasta una sola,
	 * aunque el juego mande tambien CCharge (ya no gasta nada).
	 */
	static function laserTest( p : TestClient, ps : GameServer.Session, inst : PlanetInstance, st : NetState, bx : Int, by : Int, bz : Int ) {
		var w = inst.world;
		var x = (bx + 1) % w.size, y = (by + 1) % w.size, z = bz + 2;
		var bed = Block.get(BBedrock), ice = Block.get(BBlackIceLight);
		var pink = Type.enumIndex(Common.ChargeKind.CPink);
		function pinks() return Lambda.fold(ps.record.inv.charges, (c, n) -> c.c == pink ? n + c.n : n, 0);
		for( c in ps.record.inv.charges.copy() ) if( c.c == pink ) ps.record.inv.charges.remove(c);
		p.client.send(CState(st));
		until(() -> false, 0.2);
		w.setBlock(x, y, z, bed);
		p.client.send(CBreak(30, x, y, z, bed.index));
		check("laser: la roca madre no se rompe", until(() -> result(p, 30) != null) && result(p, 30) == false && w.block(x, y, z) == bed);
		w.setBlock(x, y, z, ice);
		p.client.send(CBreak(31, x, y, z, ice.index));
		check("laser: sin carga rosa el coeur noir no se rompe", until(() -> result(p, 31) != null) && result(p, 31) == false && w.block(x, y, z) == ice);
		server.worlds.items.devGive(ps, Block.get(BPinkCharge), 2);
		p.client.send(CCharge(pink));
		p.client.send(CBreak(32, x, y, z, ice.index));
		check("laser: con una carga rosa se rompe y se gasta una sola", until(() -> result(p, 32) != null) && result(p, 32) == true
			&& w.block(x, y, z) == null && pinks() == 1, "rosas " + pinks());
	}

	/**
	 * Roca madre puesta por un jugador (PortRules.operatorBreaks, cambio del port): la rompe un operador en creativo (propietario o
	 * gestionnaire) y no suelta nada; no la rompe nadie en supervivencia ni un jugador con solo el derecho al creativo. La capa 0,
	 * nadie. Al acabar, todos como antes (Pia en supervivencia, Quim jugador sin derechos).
	 */
	static function bedrockTest( p : TestClient, q : TestClient, ps : GameServer.Session, inst : PlanetInstance, st : NetState, bx : Int, by : Int, bz : Int ) {
		var w = inst.world;
		var x = (bx + 1) % w.size, y = (by + 1) % w.size, z = bz + 2;
		var bed = Block.get(BBedrock);
		var qs = @:privateAccess server.sessionById(q.id);
		function breaks( c : TestClient, seq : Int, z : Int ) : Bool {
			c.client.send(CBreak(seq, x, y, z, bed.index));
			return until(() -> result(c, seq) != null) && result(c, seq) == true;
		}
		function bedLoot() return Lambda.exists([for( l in loots(p) ) l], l -> l.gi == bed.index);
		p.client.send(CState(st));
		q.client.send(CState(st));
		until(() -> false, 0.2);
		w.setBlock(x, y, z, bed);
		check("roca madre puesta: el propietario en supervivencia no la rompe", !breaks(p, 40, z) && w.block(x, y, z) == bed);
		p.client.send(CSetMode(true));
		until(() -> ps.creative);
		// junto a la capa 0, para que no la salve la distancia (ServerWorlds.near)
		var low : NetState = Reflect.copy(st);
		low.z = 1;
		p.client.send(CState(low));
		until(() -> false, 0.2);
		check("roca madre: la capa 0 no la rompe ni el propietario en creativo", w.block(x, y, 0) == bed && !breaks(p, 41, 0) && w.block(x, y, 0) == bed);
		p.client.send(CState(st));
		until(() -> false, 0.2);
		check("roca madre puesta: el propietario en creativo la rompe, sin soltar nada", breaks(p, 42, z) && w.block(x, y, z) == null && !bedLoot());
		w.setBlock(x, y, z, bed);
		p.client.send(CAdmin(ACreative, q.id, "1"));
		until(() -> qs.has(GCreative));
		q.client.send(CSetMode(true));
		until(() -> qs.creative);
		check("roca madre puesta: un jugador en creativo (solo el derecho) no la rompe", qs.role == Player && !breaks(q, 50, z) && w.block(x, y, z) == bed);
		p.client.send(CAdmin(APromote, q.id, ""));
		until(() -> qs.role == Manager);
		check("roca madre puesta: un gestionnaire en creativo la rompe", breaks(q, 51, z) && w.block(x, y, z) == null && !bedLoot());
		w.setBlock(x, y, z, bed);
		q.client.send(CSetMode(false));
		until(() -> !qs.creative);
		check("roca madre puesta: un gestionnaire en supervivencia no la rompe", !breaks(q, 52, z) && w.block(x, y, z) == bed);
		w.setBlock(x, y, z, null);
		p.client.send(CAdmin(ADemote, q.id, ""));
		p.client.send(CAdmin(ACreative, q.id, "0"));
		p.client.send(CSetMode(false));
		until(() -> !ps.creative && qs.role == Player && !qs.has(GCreative));
	}

	/**
	 * Licencias de mas (ALicenseBonus): las pone un gestionnaire a otro jugador conectado con partida, las que quiera hasta
	 * Licenses.BONUS_MAX, en su partida del servidor (Licenses.max las cuenta); le llegan (SPatch) con un solo aviso por cambio (dar o
	 * quitar; ninguno si no cambia) y se ven en la lista. Un jugador no las da, nadie se las da a si mismo ni toca al propietario, y
	 * quitarlas vuelve a 0, nunca por debajo.
	 */
	static function licenseBonusTest( p : TestClient, q : TestClient ) {
		var qs = @:privateAccess server.sessionById(q.id);
		function bonus() return Licenses.bonus(qs.record.uni);
		function seenBonus( c : TestClient ) : Int {
			var b = -1;
			for( m in c.msgs ) switch( m ) {
				case SPlayers(l): for( x in l ) if( x.id == q.id ) b = x.bonus;
				case SUserJoin(x) if( x.id == q.id ): b = x.bonus;
				default:
			}
			return b;
		}
		var base = Licenses.max(qs.record);
		check("licencias de mas: Quim empieza sin", bonus() == 0 && seenBonus(p) == 0, "" + bonus());
		check("un jugador no ve los derechos del propietario", seenGrantsOf(q, p.id) == 0 && seenGrantsOf(p, p.id) == Grant.ALL);
		check("licencias de mas: un jugador no las da", newNotice(q, "mp.admin.denied", () -> q.client.send(CAdmin(ALicenseBonus, p.id, "3"))));
		check("licencias de mas: nadie se las da a si mismo", newNotice(p, "mp.bonus.self", () -> p.client.send(CAdmin(ALicenseBonus, p.id, "3"))));
		p.client.send(CAdmin(ALicenseBonus, q.id, "3"));
		check("licencias de mas: el propietario da 3 a Quim", until(() -> bonus() == 3) && Licenses.max(qs.record) == base + 3
			&& until(() -> patched(q, "licenseBonus") == 3) && until(() -> q.notice("mp.bonus.got")) && until(() -> seenBonus(p) == 3 && seenBonus(q) == 3));
		until(() -> false, 0.3);
		check("licencias de mas: un solo aviso por cambio", noticeCount(q, "mp.bonus.got") == 1, "" + noticeCount(q, "mp.bonus.got"));
		p.client.send(CAdmin(ALicenseBonus, q.id, "3"));
		until(() -> false, 0.3);
		check("licencias de mas: el mismo numero no avisa otra vez", noticeCount(q, "mp.bonus.got") == 1 && patchCount(q, "licenseBonus") == 1);
		p.client.send(CAdmin(ALicenseBonus, q.id, "100"));
		check("licencias de mas: 100 de una vez", until(() -> bonus() == 100) && Licenses.max(qs.record) == base + 100 && until(() -> noticeCount(q, "mp.bonus.got") == 2));
		p.client.send(CAdmin(ALicenseBonus, q.id, "100000"));
		check("licencias de mas: como mucho BONUS_MAX", until(() -> bonus() == Licenses.BONUS_MAX) && until(() -> patched(q, "licenseBonus") == Licenses.BONUS_MAX));
		p.client.send(CAdmin(ALicenseBonus, q.id, "2"));
		check("licencias de mas: quitar unas avisa de lo que queda", until(() -> bonus() == 2) && until(() -> q.notice("mp.bonus.lost")));
		p.client.send(CAdmin(ALicenseBonus, q.id, "-4"));
		check("licencias de mas: quitarlas vuelve a 0, sin malus", until(() -> bonus() == 0) && qs.record.uni.licenseBonus == null
			&& Licenses.max(qs.record) == base && until(() -> patched(q, "licenseBonus") == 0) && until(() -> seenBonus(p) == 0));
		p.client.send(CAdmin(APromote, q.id, ""));
		until(() -> qs.role == Manager);
		check("nombrado gestionnaire, ve los derechos de los demas", until(() -> seenGrantsOf(q, p.id) == Grant.ALL));
		check("licencias de mas: un moderador no las da", newNotice(q, "mp.admin.adminonly", () -> q.client.send(CAdmin(ALicenseBonus, p.id, "2"))));
		p.client.send(CAdmin(ADemote, q.id, ""));
		until(() -> qs.role == Player);
		check("destituido, deja de verlos", until(() -> seenGrantsOf(q, p.id) == 0));
	}

	static function patched( c : TestClient, key : String ) : Dynamic {
		var r : Dynamic = null;
		for( m in c.msgs ) switch( m ) { case SPatch(k, j) if( k == key ): r = haxe.Json.parse(j); default: }
		return r;
	}

	/**
	 * Progresion en el servidor: comprar y vender con el robot (creditos e inventario de verdad, sin pasar de lo que se puede
	 * pagar ni vender lo que no se tiene), un contrato sin bloques no paga, y en la nave nodriza la tienda va igual al servidor.
	 */
	static function econTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55096);
		clients = [];
		var e = add(new TestClient("Eva", secret(30)));
		e.tcp(55096);
		until(() -> e.welcome != null);
		e.client.send(CSetMode(false));
		e.client.send(CNewGame(false));
		until(() -> e.has(m -> m.match(SRecord(_))) && lastInv(e) != null);
		var es = @:privateAccess server.sessionById(e.id);
		var w : Market.Ware = null;
		for( x in Market.wares ) if( w == null && x.onSale && x.charge == null && x.base > 0 ) w = x;
		var start = es.record.credits == null ? Market.START_CREDITS : es.record.credits;
		e.client.send(CEcon(1, EBuy, w.key, 3));
		until(() -> e.has(m -> m.match(SInventory(1, _))));
		var c1 : Int = patched(e, "credits");
		check("progresion: comprar da los bloques y cobra", count(lastInv(e), w.block.index) == 3 && c1 < start && es.record.credits == c1, start + " -> " + c1);
		e.client.send(CEcon(2, ESell, w.key, 50));
		until(() -> e.has(m -> m.match(SInventory(2, _))));
		var c2 : Int = patched(e, "credits");
		check("progresion: vender solo lo que se tiene", count(lastInv(e), w.block.index) == 0 && c2 > c1 && c2 < start, c1 + " -> " + c2);
		e.client.send(CEcon(3, EBuy, w.key, 1 << 19));
		until(() -> e.has(m -> m.match(SInventory(3, _))));
		var c3 : Int = patched(e, "credits");
		check("progresion: no se compra mas de lo que se puede pagar", c3 >= 0 && c3 < c2 && es.record.credits == c3, "" + c3);
		// sin ningun bloque: el tablero cambia con la hora y su contrato 0 puede pedir justo el bloque que se acaba de comprar
		for( i in 0...es.record.inv.t.length ) es.record.inv.t[i] = null;
		Contracts.state(es.record);
		var before = haxe.Json.stringify(es.record.contracts);
		e.client.send(CEcon(4, EDeliver, "", 0));
		until(() -> e.has(m -> m.match(SInventory(4, _))));
		check("progresion: un contrato sin sus bloques no paga", es.record.credits == c3 && haxe.Json.stringify(es.record.contracts) == before);
		// en la nave nodriza (CWhere WMother; el cliente juega alli sin NetGame) la tienda va igual al servidor: vender quita los bloques
		// y da los creditos. Al volver (CWhere WNone) no vuelve nada de lo vendido y los creditos se quedan
		es.record.inv.t[0] = { k : w.block.index, n : 10 };
		e.client.send(CWhere(WMother));
		until(() -> es.clientPlace == WMother);
		e.client.send(CEcon(0, ESell, w.key, 10));
		until(() -> es.record.credits != c3);
		var c4 = es.record.credits;
		check("nodriza: vender alli quita los bloques y da los creditos", count(ServerItems.netInv(es.record.inv), w.block.index) == 0 && c4 > c3, c3 + " -> " + c4);
		e.client.send(CWhere(WNone));
		until(() -> es.clientPlace == WNone);
		e.client.send(CEcon(6, EDeliver, "", 0));
		until(() -> e.has(m -> m.match(SInventory(6, _))));
		check("nodriza: al volver no vuelve lo vendido ni se van los creditos", es.record.credits == c4
			&& count(lastInv(e), w.block.index) == 0 && count(ServerItems.netInv(es.record.inv), w.block.index) == 0);
		server.stop();
	}

	/** en el aire (sin paredes), un tick de 1/32 s en 10 pasos, con la fisica del juego (HeroStats.airStep, como GameView.doMove) */
	static function airTick( a : { gravity : Float, jetpack : Float, z : Float }, thrust : Bool ) {
		var h = HeroStats.of(null);
		for( _ in 0...10 ) {
			a.z -= a.gravity * 0.1;
			h.airStep(a, 0.1, thrust, false);
			if( a.jetpack > 1 ) a.jetpack = 1;
		}
	}

	/**
	 * Anti-triche (ServerAnticheat, el servidor de Eternaltwin). Primero con la fisica del juego (HeroStats: gravedad, salto,
	 * jetpack, inversor de gravedad) y la hora de la prueba (minutos de juego en un momento): andar y saltar, el jetpack de todas
	 * las maneras, caer de muy alto y morir, nadar y salir a respirar, pilotar la nave, morir lejos de ella, el lag, volver a donde
	 * estaba: nada cuenta ni se corrige. Los limites siguen al cuerpo (un jetpack que dura mas, mas vida, oxigeno, velocidad). Luego
	 * lo imposible, una cosa cada vez, y su correccion (nada se bloquea): vuelve a donde estaba bien (teletransporte, velocidad,
	 * volar, atravesar bloques, aparecer en otro sitio), muere (caida, aire), la nave no salta, el laser no rompe de mas. Lo que no
	 * aplica la correccion no cuenta y se le vuelve a mandar. Por ultimo por la red, con la hora de verdad: el laser, la correccion
	 * y "Accion prohibida", la partida con un sitio inventado, nadie expulsado, los moderadores avisados, y el registro de la
	 * Administracion (filtros, orden, guardado).
	 */
	static function anticheatTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.cheat.enabled = true;
		server.listen("127.0.0.1", 55108);
		clients = [];
		// Sam, el primero: propietario (moderador), sin planeta
		var sam = add(new TestClient("Sam", secret(180)));
		sam.tcp(55108);
		until(() -> sam.welcome != null);
		sam.client.send(CSetMode(false));
		var leo = add(new TestClient("Leo", secret(181)));
		var ana = add(new TestClient("Ana", secret(182)));
		var tom = add(new TestClient("Tom", secret(183)));
		for( c in [leo, ana, tom] ) c.tcp(55108);
		until(() -> leo.welcome != null && ana.welcome != null && tom.welcome != null);
		for( c in [leo, ana, tom] ) {
			c.client.send(CNewGame(false));
			c.client.send(CLand("", TutoSetup.PLANET));
		}
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		check("anticheat: planetas listos", until(() -> Lambda.foreach([leo, ana, tom], c -> {
			var s = sess(c);
			s != null && s.record != null && s.instance != null && s.instance.ready();
		}), 60));
		var cheat = server.cheat;
		var now = 1000.;
		ServerAnticheat.clock = () -> now;
		function counted( k : String ) return cheat.counts.exists(k) ? cheat.counts.get(k) : 0;
		function total() return Lambda.fold([for( v in cheat.counts ) v], (v, n) -> v + n, 0);
		function countsText() return [for( k => v in cheat.counts ) k + " " + v].join(", ");
		function st( x : Float, y : Float, z : Float ) : NetState
			return { id : 0, x : x, y : y, z : z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. };
		// un estado cada 0.05 s (lo que manda el juego), con su tick del servidor: el que vale (null: no cuenta)
		function step( s : GameServer.Session, x : Float, y : Float, z : Float, dt = 0.05 ) : NetState {
			now += dt;
			var r = cheat.onState(s, st(x, y, z));
			if( r != null ) s.pos = r;
			cheat.tick();
			return r;
		}
		function wait( secs : Float ) {
			var t = 0.;
			while( t < secs ) {
				now += 0.05;
				t += 0.05;
				cheat.tick();
			}
		}
		// llega al planeta (en su nave) y baja por el teletransportador a (x, y, z)
		function place( s : GameServer.Session, x : Float, y : Float, z : Float ) {
			cheat.onPlanet(s);
			step(s, x, y, WorldData.SHIP_Z + 2);
			step(s, x, y, z);
		}
		// el juego aplica la correccion: vuelve alli
		function obey( s : GameServer.Session ) : NetState return step(s, s.cheat.x, s.cheat.y, s.cheat.z);

		var ls = sess(leo), as = sess(ana), ts = sess(tom);
		// cada uno en su planeta (el mismo terreno: la misma semilla); lo que se pone para Ana, en el suyo
		var aw = as.instance.world;
		var w = ls.instance.world, size = w.size;
		inline function ground( x : Float, y : Float ) return w.topCollide(Math.floor(x), Math.floor(y)) + 0.01;
		/**
		 * anda a (x, y) por el suelo como en el juego: a un escalon mas alto, subiendo en el sitio antes de avanzar (saltando, con el
		 * inversor y el jetpack: 0.9 bloques por estado; mas de 20, poniendo bloques debajo); a uno mas bajo, avanzando y cayendo
		 * despues, con el dano de verdad (sin vida, muere y sigue alli). send: play o step
		 */
		var walkLife = HeroStats.of(null).lifeMax;
		function walkTo( s : GameServer.Session, send : (Float, Float, Float, Float) -> Void, x : Float, y : Float, dt : Float ) {
			var h = HeroStats.of(null);
			var p = s.pos, to = ground(x, y);
			var z = p.z;
			var pillar = to - z > 20;
			while( to > z + 0.01 ) {
				if( pillar ) {
					var cell = Std.int(z);
					s.instance.world.setBlock(Math.floor(p.x), Math.floor(p.y), cell, Block.get(BRock));
					z = cell + 1.01;
				} else
					z = Math.min(to, z + 0.9);
				send(p.x, p.y, z, dt);
			}
			send(x, y, z, dt);
			if( to < z - 0.01 ) {
				var a = { gravity : 0., jetpack : 1., z : z };
				var acc = 0.;
				while( a.z > to ) {
					airTick(a, false);
					acc += 1 / 32;
					if( acc >= 0.05 ) {
						send(x, y, Math.max(to, a.z), acc);
						acc = 0;
					}
				}
				send(x, y, to, acc);
				if( h.fallPower(a.gravity) > 0 ) walkLife -= h.fallDamage(a.gravity);
				if( walkLife <= 0 ) {
					cheat.onDeath(s);
					walkLife = h.lifeMax;
				}
			}
		}
		// una columna con suelo seco y llano y el cielo libre encima (3 x 3), no muy alta: para volar y caer desde arriba
		function open( x : Int, y : Int ) : Bool {
			var top = w.topCollide(x, y);
			if( top < 4 || top > 64 ) return false;
			for( dx in -1...3 ) for( dy in -1...2 ) {
				var b = w.block(x + dx, y + dy, top - 1);
				if( b == null || b.hasFlag(BFLiquid) || b.hasFlag(BFSlippy) || w.topCollide(x + dx, y + dy) != top ) return false;
				for( z in top...WorldData.HEIGHT ) if( w.block(x + dx, y + dy, z) != null ) return false;
			}
			return true;
		}
		function find( ok : (Int, Int) -> Bool ) : { x : Int, y : Int } {
			var sp = dryPoint(w);
			var cx = Std.int(sp.x), cy = Std.int(sp.y);
			for( r in 0...200 )
				for( dy in -r...r + 1 )
					for( dx in -r...r + 1 ) {
						if( Math.abs(dx) != r && Math.abs(dy) != r ) continue;
						var x = (cx + dx + size) % size, y = (cy + dy + size) % size;
						if( ok(x, y) ) return { x : x, y : y };
					}
			return null;
		}
		var col = find(open);
		// agua con al menos 3 de fondo (los ojos, a 1.5, bajo el agua) y sin nada que cure alrededor
		var sea = find((x, y) -> {
			var bot = -1;
			for( z in 1...WorldData.HEIGHT - 3 ) {
				var b = w.block(x, y, z);
				if( b != null && b.type == BTWater && w.collidePoint(x + 0.5, y + 0.5, z - 0.5) ) { bot = z; break; }
			}
			bot > 0 && w.block(x, y, bot + 1) != null && w.block(x, y, bot + 1).type == BTWater && w.block(x, y, bot + 2) != null
				&& w.block(x, y, bot + 2).type == BTWater && !@:privateAccess ServerAnticheat.healAround(w, x + 0.5, y + 0.5, bot);
		});
		// bajo tierra: 8 bloques seguidos (de lado) con el cuerpo dentro de algo solido
		var rock = find((x, y) -> {
			var z = w.topCollide(x, y) - 8;
			if( z < 2 ) return false;
			for( k in 0...8 ) if( !w.collidePoint(x + k + 0.5, y + 0.5, z + 0.6) || !w.collidePoint(x + k + 0.5, y + 0.5, z + 1.2) ) return false;
			true;
		});
		check("anticheat: hay sitio para volar, agua honda y roca", col != null && sea != null && rock != null);
		if( col == null || sea == null || rock == null ) {
			ServerAnticheat.clock = MonoClock.now;
			server.stop();
			return;
		}
		var gx = col.x + 0.5, gy = col.y + 0.5, gz = ground(gx, gy);
		var seaBottom = 1;
		while( !(w.block(sea.x, sea.y, seaBottom) != null && w.block(sea.x, sea.y, seaBottom).type == BTWater) ) seaBottom++;

		// ---- los limites salen del cuerpo (HeroStats), y lo siguen
		var base = HeroStats.of(null), lim = cheat.limitsOf(base);
		check("anticheat: limites del cuerpo del juego (subida " + Std.int(lim.rise) + ", caida que mata " + Std.int(lim.lethal) + ", agua "
			+ Std.int(lim.drown) + " s, flotar " + Std.int(lim.hoverDrop) + " bloques)", lim.rise > 19.3 && lim.rise < 40 && lim.lethal > 40
			&& lim.lethal < 60 && lim.drown > 43.75 && lim.drown < 75 && lim.hoverDrop > 10 && lim.hoverDrop < 55.8);
		function body( f : HeroStats -> Void ) : ServerAnticheat.CheatLimits {
			var h = new HeroStats();
			f(h);
			return cheat.limitsOf(h);
		}
		var longJet = body(h -> h.jetUse = 0.01), moreLife = body(h -> h.lifeMax = 200), moreAir = body(h -> h.oxygenMax = 200),
			faster = body(h -> h.walk = 0.3);
		check("anticheat: un jetpack que dura el doble: se sube y se flota mas sin contar", longJet.rise > lim.rise && longJet.hoverDrop < lim.hoverDrop
			&& longJet.lethal > lim.lethal, longJet.rise + " " + longJet.hoverDrop + " " + longJet.lethal);
		check("anticheat: el doble de vida: una caida mas alta, mas tiempo bajo el agua", moreLife.lethal > lim.lethal && moreLife.drown > lim.drown);
		check("anticheat: el doble de oxigeno: mas tiempo bajo el agua", moreAir.drown > lim.drown + 25);
		check("anticheat: andar el doble de rapido: el limite tambien", Math.abs(faster.walk - lim.walk * 2) < 0.01);

		// ---- jugando bien (Leo): nada cuenta ni se corrige
		var fixed = 0;
		function play( s : GameServer.Session, x : Float, y : Float, z : Float, dt = 0.05 ) : Void {
			var p = st(x, y, z);
			now += dt;
			var r = cheat.onState(s, p);
			if( r != null ) s.pos = r;
			cheat.tick();
			if( r == null || r.x != x || r.y != y || r.z != z ) {
				fixed++;
			}
		}
		// andar a toda velocidad (HeroStats.walk por tick) con un salto cada 1.2 s, 30 s por el terreno que sea
		place(ls, gx, gy, gz);
		var x = gx;
		for( k in 0...600 ) {
			var t = k * 0.05;
			x += base.walk * 32 * 0.05;
			var jt = (t % 1.2) * 32, h = base.jump * jt - base.gravity / 2 * jt * jt;
			play(ls, x, gy, ground(x, gy) + Math.max(0, h));
		}
		check("anticheat: andar y saltar a toda velocidad 30 s: nada", total() == 0 && fixed == 0, countsText());
		// el jetpack de todas las maneras (empujar mientras cae mas rapido que vt), desde un salto y desde el inversor de gravedad (0.6)
		place(ls, gx, gy, gz);
		var flights = 0, top = 0., life = base.lifeMax, deaths = 0;
		for( v0 in [base.jump, 0.6] ) {
			var vt = -0.6;
			while( vt <= 0.9 ) {
				var a = { gravity : -v0, jetpack : 1., z : gz };
				var acc = 0.;
				for( tk in 0...32 * 20 ) {
					airTick(a, a.gravity > vt);
					if( a.z <= gz && a.gravity >= 0 ) {
						a.z = gz;
						if( base.fallPower(a.gravity) > 0 ) life -= base.fallDamage(a.gravity);
						break;
					}
					if( a.z - gz > top ) top = a.z - gz;
					acc += 1 / 32;
					if( acc >= 0.05 ) {
						play(ls, gx, gy, a.z, acc);
						acc = 0;
					}
				}
				for( _ in 0...10 ) play(ls, gx, gy, gz);
				if( life <= 0 ) {
					// muere y vuelve (aqui mismo, para seguir)
					cheat.onDeath(ls);
					life = base.lifeMax;
					deaths++;
				}
				flights++;
				vt += 0.05;
			}
		}
		check("anticheat: " + flights + " vuelos con el jetpack (hasta " + Std.int(top) + " bloques, " + deaths + " muertes): nada", total() == 0
			&& fixed == 0, countsText() + " dano " + ls.cheat.hurt);
		// caer desde muy alto (una columna de 50 y pico): la caida mata, y llega la muerte; y desde 45 con el jetpack, sin morir
		var rockB = Block.get(BRock);
		var tall = Std.int(Math.min(80, WorldData.HEIGHT - 4 - gz));
		// una columna de roca de h bloques (subida como se quiera), se baja por un lado; despues se quita
		function fallFrom( s : GameServer.Session, h : Int, jet : Bool ) {
			var w = s.instance.world;
			for( z in Std.int(gz)...Std.int(gz) + h ) w.setBlock(col.x, col.y, z, rockB);
			place(s, gx, gy, gz + h);
			for( _ in 0...10 ) play(s, gx, gy, gz + h);
			var a = { gravity : 0., jetpack : 1., z : gz + h };
			var acc = 0.;
			while( a.z > gz ) {
				airTick(a, jet && a.gravity > 0.05);
				acc += 1 / 32;
				if( acc >= 0.05 ) {
					play(s, gx + 1.1, gy, Math.max(gz, a.z), acc);
					acc = 0;
				}
			}
			play(s, gx + 1.1, gy, gz);
			for( z in Std.int(gz)...Std.int(gz) + h ) w.setBlock(col.x, col.y, z, null);
		}
		fallFrom(ls, 45, true);
		wait(8);
		fallFrom(ls, tall, false);
		wait(0.6);
		cheat.onDeath(ls);
		play(ls, gx, gy, WorldData.SHIP_Z + 2);
		wait(8);
		check("anticheat: caer " + tall + " bloques y morir, 45 con el jetpack: nada", total() == 0 && fixed == 0, countsText());
		// lanzarse desde lo alto con el jetpack como en el navegador: el tiempo en el aire es el del juego, no la hora a la que llegan
		// los estados. El juego avanza como mucho 0.1 s por imagen (GameView.update) y manda un estado cada 0.05 s de juego o mas
		// (NetGame.update): imagenes lentas, paradas (los trozos del planeta, la pestana), la red que retiene los estados y los
		// entrega de golpe (0 ms entre ellos)
		var flyLife = base.lifeMax, flyDeaths = 0;
		/**
		 * desde lo alto de una columna de h bloques (en col): un salto con carrerilla hacia +x y el jetpack (thrust: empuja en el tick
		 * tk desde el salto), de lado hasta aterrizar. frame(k): lo que dura de verdad la imagen k del juego; la red retiene lo mandado
		 * en los ultimos stall s de cada every s y lo entrega de golpe al acabar (every 0: nunca)
		 */
		function flyDown( s : GameServer.Session, h : Int, thrust : ({ gravity : Float, jetpack : Float, z : Float }, Int) -> Bool,
				frame : Int -> Float, stall : Float, every : Float ) {
			var w = s.instance.world;
			for( z in Std.int(gz)...Std.int(gz) + h ) w.setBlock(col.x, col.y, z, rockB);
			var top = gz + h;
			place(s, gx, gy, top);
			for( _ in 0...10 ) play(s, gx, gy, top);
			var a = { gravity : -base.jump, jetpack : 1., z : top };
			var x = gx, dir = 1., tk = 0, ticks = 0., acc = 0., real = 0., k = 0, landed = false;
			var sent = [];
			while( !landed && tk < 32 * 90 ) {
				var r = frame(k++), g = Math.min(r, 0.1);
				real += r;
				ticks += g * 32;
				while( ticks >= 1 && !landed ) {
					ticks -= 1;
					airTick(a, thrust(a, tk++));
					// de lado a toda velocidad, sin pasar por la columna
					x += dir * base.walk;
					if( x > gx + 2.3 ) dir = -1 else if( x < gx + 0.8 && dir < 0 ) dir = 1;
					if( a.z <= gz && a.gravity >= 0 ) {
						a.z = gz;
						landed = true;
					}
				}
				acc += g;
				if( acc >= 0.05 || landed ) {
					acc = 0;
					sent.push({ x : x, z : a.z, at : real });
				}
			}
			var last = 0.;
			for( p in sent ) {
				var at = p.at;
				if( every > 0 && at % every >= every - stall ) at += every - at % every;
				play(s, p.x, gy, p.z, at - last);
				last = at;
			}
			for( _ in 0...10 ) play(s, x, gy, gz);
			if( base.fallPower(a.gravity) > 0 ) flyLife -= base.fallDamage(a.gravity);
			if( flyLife <= 0 ) {
				cheat.onDeath(s);
				flyLife = base.lifeMax;
				flyDeaths++;
			}
			for( z in Std.int(gz)...Std.int(gz) + h ) w.setBlock(col.x, col.y, z, null);
		}
		var styles : Array<({ gravity : Float, jetpack : Float, z : Float }, Int) -> Bool> = [
			// planear: empujar en cuanto cae (lo que mas dura en el aire); ya subiendo; dejandose caer un poco antes de cada empujon
			(a, tk) -> a.gravity > 0, (a, tk) -> a.gravity > -0.2, (a, tk) -> a.gravity > 0.2,
			// a golpes: 6 ticks si y 4 no; toques cortos; caer y frenar cerca del suelo
			(a, tk) -> tk % 10 < 6, (a, tk) -> tk > 32 && tk % 24 < 4, (a, tk) -> a.z < gz + 12 && a.gravity > 0];
		var screens : Array<{ name : String, frame : Int -> Float, stall : Float, every : Float }> = [
			{ name : "60 imagenes/s", frame : k -> 1 / 60, stall : 0, every : 0 },
			{ name : "4 imagenes/s", frame : k -> 0.25, stall : 0, every : 0 },
			{ name : "paradas de 0.5 s", frame : k -> k % 30 == 29 ? 0.5 : 1 / 60, stall : 0, every : 0 },
			{ name : "la pestana parada 20 s", frame : k -> k == 60 ? 20 : 1 / 60, stall : 0, every : 0 },
			{ name : "la red retiene 2.5 s de cada 4", frame : k -> 1 / 60, stall : 2.5, every : 4 },
			{ name : "paradas y la red", frame : k -> k % 30 == 29 ? 0.3 : 1 / 60, stall : 1.5, every : 3 }];
		var flyH = Std.int(Math.min(60, WorldData.HEIGHT - 6 - gz));
		for( sc in screens ) {
			for( f in styles ) flyDown(ls, flyH, f, sc.frame, sc.stall, sc.every);
			check("anticheat: lanzarse desde " + flyH + " bloques con el jetpack de " + styles.length + " maneras, " + sc.name + ": nada",
				total() == 0 && fixed == 0, countsText() + " (" + flyDeaths + " muertes)");
		}
		// nadar: 40 s bajo el agua, salir a respirar, otros 40; luego 50 s y morir ahogado
		var sx = sea.x + 0.5, sy = sea.y + 0.5;
		place(ls, sx, sy, seaBottom + 0.01);
		for( _ in 0...800 ) play(ls, sx, sy, seaBottom + 0.01);
		var surf = seaBottom;
		while( w.block(sea.x, sea.y, surf) != null && w.block(sea.x, sea.y, surf).hasFlag(BFLiquid) ) surf++;
		for( _ in 0...40 ) play(ls, sx, sy, surf - 1.0);
		for( _ in 0...800 ) play(ls, sx, sy, seaBottom + 0.01);
		for( _ in 0...40 ) play(ls, sx, sy, surf - 1.0);
		for( _ in 0...1000 ) play(ls, sx, sy, seaBottom + 0.01);
		cheat.onDeath(ls);
		play(ls, sx, sy, WorldData.SHIP_Z + 2);
		wait(8);
		check("anticheat: nadar 40 s dos veces, ahogarse a los 50: nada", total() == 0 && fixed == 0, countsText());
		// bajo el agua 30 s, el juego parado 2 min (una pestana de fondo: no manda nada) y otros 30 s: el juego no ha corrido, nada
		place(ls, sx, sy, seaBottom + 0.01);
		for( _ in 0...600 ) play(ls, sx, sy, seaBottom + 0.01);
		now += 120;
		cheat.tick();
		for( _ in 0...600 ) play(ls, sx, sy, seaBottom + 0.01);
		for( _ in 0...40 ) play(ls, sx, sy, surf - 1.0);
		wait(8);
		check("anticheat: bajo el agua con el juego parado 2 min (pestana de fondo): nada", total() == 0 && fixed == 0, countsText());
		// pilotar la nave 20 s a toda velocidad y bajar donde se para; morir a 150 bloques de ella y volver a ella
		place(ls, gx + 3, gy, gz);
		cheat.onShipOffset(ls, Std.int(gx + 3), Std.int(gy));
		var px = gx + 3;
		play(ls, px, gy, WorldData.SHIP_Z + 2);
		var shipMoved = true;
		for( k in 0...400 ) {
			px += base.pilot * 0.05;
			if( k % 2 == 0 && !cheat.onShipOffset(ls, Math.round(px) % size, Std.int(gy)) ) shipMoved = false;
			play(ls, px % size, gy, WorldData.SHIP_Z + 2);
		}
		play(ls, px % size, gy, ground(px % size, gy));
		var ship = px % size;
		var py = gy;
		var leoPlays = (x, y, z, dt) -> play(ls, x, y, z, dt);
		for( _ in 0...620 ) {
			py += base.walk * 32 * 0.05;
			walkTo(ls, leoPlays, ship, py % size, 0.05);
		}
		cheat.onDeath(ls);
		wait(3);
		play(ls, ship, gy, WorldData.SHIP_Z + 2);
		// Mayus+K lejos de la nave sin CDeath (en el tutorial no lo manda): tambien
		play(ls, ship, gy, ground(ship, gy));
		py = gy;
		for( _ in 0...620 ) {
			py += base.walk * 32 * 0.05;
			walkTo(ls, leoPlays, ship, py % size, 0.05);
		}
		play(ls, ship, gy, WorldData.SHIP_Z + 2);
		check("anticheat: pilotar, bajar, morir lejos y volver a la nave; Mayus+K: nada", total() == 0 && fixed == 0 && shipMoved, countsText());
		// lag: 2.5 s sin noticias y lo de esos 2.5 s de golpe; y mensajes que llegan cuando les toca
		place(ls, gx + 3, gy, gz);
		x = gx + 3;
		for( _ in 0...100 ) {
			x += 4.8 * 0.05;
			walkTo(ls, leoPlays, x % size, gy, 0.05);
		}
		now += 2.5;
		for( _ in 0...50 ) {
			x += 4.8 * 0.05;
			walkTo(ls, leoPlays, x % size, gy, 0);
		}
		var seed = 7;
		for( _ in 0...400 ) {
			seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
			var dt = 0.01 + (seed % 1000) / 1000 * 0.2;
			x += 4.8 * dt;
			walkTo(ls, leoPlays, x % size, gy, dt);
		}
		check("anticheat: lag de 2.5 s y mensajes desiguales: nada", total() == 0 && fixed == 0, countsText());
		// en el hielo el juego va mas deprisa cuantas mas imagenes por segundo: alli no se mira la velocidad (ida y vuelta a 18
		// bloques/s sobre el suelo llano de la columna, cubierto de hielo y vuelto a dejar como estaba)
		var ice = Block.get(BIce), gb = Std.int(gz) - 1;
		var under = [for( dx in -1...3 ) for( dy in -1...2 ) w.block(col.x + dx, col.y + dy, gb)];
		for( dx in -1...3 ) for( dy in -1...2 ) w.setBlock(col.x + dx, col.y + dy, gb, ice);
		place(ls, col.x - 0.5, gy, gz);
		x = col.x - 0.5;
		var slide = 0.9;
		for( _ in 0...60 ) {
			if( x + slide > col.x + 2.6 || x + slide < col.x - 0.6 ) slide = -slide;
			x += slide;
			play(ls, x, gy, gz);
		}
		var k = 0;
		for( dx in -1...3 ) for( dy in -1...2 ) w.setBlock(col.x + dx, col.y + dy, gb, under[k++]);
		check("anticheat: deslizarse en el hielo a 18 bloques/s: nada", total() == 0 && fixed == 0, countsText());
		// volver a entrar donde se dejo (la partida guarda el sitio que ha visto el servidor)
		x = gx + 50;
		ls.record.px = x;
		ls.record.py = gy;
		cheat.onPlanet(ls);
		play(ls, x + 0.5, gy, ground(x + 0.5, gy));
		check("anticheat: volver a entrar donde se estaba: nada", total() == 0 && fixed == 0, countsText());
		// un moderador vuela en creativo y vuelve a la supervivencia lejos de alli: nada
		ls.creative = true;
		for( k in 0...100 ) play(ls, x + k * 2, gy, gz + 40);
		ls.creative = false;
		x += 200;
		play(ls, x, gy, ground(x, gy));
		for( _ in 0...20 ) play(ls, x, gy, ground(x, gy));
		check("anticheat: del creativo a la supervivencia lejos de donde estaba: nada", total() == 0 && fixed == 0, countsText());
		// el laser a su ritmo, con un turbo minero a 12 bloques (x3) y sin el: siempre rompe. El bloque, a sus pies, delante
		var top = w.topCollide(col.x, col.y);
		place(ls, col.x - 0.5, gy, gz);
		for( _ in 0...10 ) play(ls, col.x - 0.5, gy, gz);
		var turbo = Block.get(BMiningGenerator);
		function setCell( x : Int, y : Int, z : Int, b : Block ) {
			var old = w.block(x, y, z);
			w.setBlock(x, y, z, b);
			ls.instance.process.onSet(x, y, z, old, b);
		}
		setCell(col.x + 11, col.y, top, turbo);
		var minedOk = 0;
		for( _ in 0...40 ) {
			now += 1 / base.minePower(3, 1, rockB.requiredPower) / 32 + 0.01;
			if( cheat.mine(ls, rockB, col.x, col.y, top - 1) ) minedOk++;
		}
		check("anticheat: el laser con el turbo minero cerca, 40 bloques: todos", minedOk == 40 && total() == 0, minedOk + " " + countsText());
		// el mismo turbo con el planeta vuelto a cargar de lo guardado (vacio y descargado, o el servidor reiniciado): sigue contando.
		// Antes el servidor solo veia los turbos puestos desde que cargo el planeta: el laser iba 3 veces demasiado rapido
		var leoKey = ls.instance.key;
		leo.client.send(CTakeoff);
		check("anticheat: Leo despega", until(() -> ls.instance == null));
		var worlds = @:privateAccess server.worlds;
		@:privateAccess worlds.unload(@:privateAccess worlds.instances.get(leoKey));
		leo.client.send(CLand("", TutoSetup.PLANET));
		check("anticheat: Leo vuelve a su planeta, cargado de lo guardado", until(() -> ls.instance != null && ls.instance.ready(), 30)
			&& ls.instance.world != w && ls.instance.world.block(col.x + 11, col.y, top) == turbo);
		w = ls.instance.world;
		place(ls, col.x - 0.5, gy, gz);
		for( _ in 0...10 ) play(ls, col.x - 0.5, gy, gz);
		minedOk = 0;
		for( _ in 0...40 ) {
			now += 1 / base.minePower(3, 1, rockB.requiredPower) / 32 + 0.01;
			if( cheat.mine(ls, rockB, col.x, col.y, top - 1) ) minedOk++;
		}
		check("anticheat: el turbo de antes de cargar el planeta, 40 bloques a su ritmo: todos", minedOk == 40 && total() == 0,
			minedOk + " " + countsText());
		setCell(col.x + 11, col.y, top, null);
		now += 6;
		minedOk = 0;
		for( _ in 0...20 ) {
			now += 1 / base.minePower(1, 1, rockB.requiredPower) / 32 + 0.01;
			if( cheat.mine(ls, rockB, col.x, col.y, top - 1) ) minedOk++;
		}
		check("anticheat: el laser sin turbo, a su ritmo, 20 bloques: todos", minedOk == 20 && total() == 0, minedOk + " " + countsText());
		// un bloque a 3 de lado, a la altura de los pies, detras de agua, de una planta y de aluminio (no paran el laser): se rompe
		var water = Block.get(BWater), alu = Block.get(BAluminium);
		var plant : Block = null;
		for( b in Block.all ) if( plant == null && b != null && b.type == BTSprite && b.hasProp(PCanPick) && !b.hasFlag(BFLiquid) ) plant = b;
		w.setBlock(col.x + 2, col.y, top, rockB);
		function screen( b : Block ) for( dx in 0...2 ) for( dz in 0...3 ) w.setBlock(col.x + dx, col.y, top + dz, b);
		var seen = 0;
		for( b in [water, plant, alu] ) {
			screen(b);
			now += 2;
			if( cheat.mine(ls, rockB, col.x + 2, col.y, top) ) seen++;
		}
		screen(null);
		w.setBlock(col.x + 2, col.y, top, null);
		check("anticheat: el laser a traves del agua, de una planta (" + plant.k + ") y del aluminio: se rompe", seen == 3 && total() == 0, seen + " "
			+ countsText());
		// una puerta que se cierra justo al pasar (un bloque solido en el camino): nada
		place(ls, col.x - 0.5, gy, gz);
		x = col.x - 0.5;
		for( k in 0...14 ) {
			x += 0.24;
			if( k == 3 ) for( dz in 0...2 ) w.setBlock(col.x, col.y, top + dz, rockB);
			play(ls, x, gy, gz);
		}
		for( dz in 0...2 ) w.setBlock(col.x, col.y, top + dz, null);
		check("anticheat: una puerta que se cierra al pasar: nada", total() == 0 && fixed == 0, countsText());
		// pisar la lava un momento (de pasada) y 20 s en el agua acida (64 de dano de 100): nada
		var lava = Block.get(BLava), acid = Block.get(BAcidWater);
		w.setBlock(col.x, col.y, top, lava);
		place(ls, col.x - 0.5, gy, gz);
		for( k in 0...4 ) play(ls, col.x - 0.5 + (k + 1) * 0.24, gy, gz);
		for( k in 0...4 ) play(ls, col.x + 0.46 + (k + 1) * 0.24, gy, gz);
		w.setBlock(col.x, col.y, top, acid);
		for( _ in 0...400 ) play(ls, col.x + 0.5, gy, gz);
		w.setBlock(col.x, col.y, top, null);
		for( _ in 0...10 ) play(ls, col.x + 1.5, gy, gz);
		wait(12);
		check("anticheat: pasar por la lava, 20 s en el agua acida: nada", total() == 0 && fixed == 0 && ls.cheat.hurt < base.lifeMax,
			countsText() + " dano " + ls.cheat.hurt);
		check("anticheat: nadie ha perdido puntos", cheat.score(ls.uid) == 0 && server.cheatLog.size() == 0);

		// ---- lo imposible (Ana), una cosa cada vez: se corrige, nada se bloquea
		function clear() {
			@:privateAccess cheat.scores.remove(as.uid);
			@:privateAccess cheat.pointed = new Map();
		}
		function again( k : String, f : Void -> Void ) : Bool {
			clear();
			var before = counted(k);
			f();
			return counted(k) > before;
		}
		function near( p : NetState, x : Float, y : Float, z : Float ) return p != null && Math.abs(p.x - x) < 0.01 && Math.abs(p.y - y) < 0.01 && Math.abs(p.z - z) < 0.01;
		var back : NetState = null;
		// de vuelta al suelo: al ultimo sitio con los pies en algo (unas decimas por encima, la posicion llega con retraso)
		function onGround( p : NetState, x : Float, y : Float ) return p != null && Math.abs(p.x - x) < 0.01 && Math.abs(p.y - y) < 0.01
			&& p.z >= gz - 0.01 && p.z < gz + 1;
		check("anticheat: teletransporte de 100 bloques: contado y de vuelta donde estaba", again("teleport", () -> {
			place(as, gx, gy, gz);
			for( _ in 0...20 ) step(as, gx, gy, gz);
			back = step(as, gx + 100, gy, ground(gx + 100, gy));
		}) && near(back, gx, gy, gz) && as.cheat.correcting);
		var ignored = 0;
		for( _ in 0...10 ) if( step(as, gx + 100.5, gy, ground(gx + 100, gy)) == null ) ignored++;
		check("anticheat: lo que manda antes de aplicar la correccion no cuenta", ignored == 10 && as.cheat.x == gx);
		var before = counted("teleport");
		for( _ in 0...80 ) step(as, gx + 100.5, gy, ground(gx + 100, gy));
		check("anticheat: si no la aplica, se le vuelve a mandar y cuenta otra vez", counted("teleport") > before && as.cheat.correcting);
		check("anticheat: al aplicarla, sigue jugando", near(obey(as), gx, gy, gz) && !as.cheat.correcting);
		check("anticheat: no se bloquea nada (rompe al momento)", { now += 2; cheat.mine(as, rockB, col.x + 1, col.y, w.topCollide(col.x, col.y) - 1); });
		check("anticheat: 10 s quieto y un salto de 60 bloques: contado y corregido", again("teleport", () -> {
			place(as, gx, gy, gz);
			for( _ in 0...200 ) step(as, gx, gy, gz);
			back = step(as, gx + 60, gy, ground(gx + 60, gy));
		}) && near(back, gx, gy, gz));
		obey(as);
		var gone = 0.;
		check("anticheat: un paso de 10 bloques tras 5 s quieto: contado y de vuelta", again("teleport", () -> {
			place(as, gx, gy, gz);
			for( _ in 0...100 ) step(as, gx, gy, gz);
			back = step(as, gx + 10, gy, ground(gx + 10, gy));
		}) && near(back, gx, gy, gz));
		obey(as);
		var top = w.topCollide(col.x, col.y);
		function wall( b : Block ) for( dx in 0...2 ) for( dy in -1...2 ) for( dz in 0...3 ) aw.setBlock(col.x + dx, col.y + dy, top + dz, b);
		wall(rockB);
		check("anticheat: atravesar una pared de 2 bloques a paso normal: contado y de vuelta", again("noclip", () -> {
			place(as, col.x - 0.5, gy, gz);
			x = col.x - 0.5;
			back = null;
			for( _ in 0...12 ) {
				x += 0.24;
				var r = step(as, x, gy, gz);
				if( r != null && r.x != x && back == null ) back = r;
			}
		}) && back != null && back.x < col.x, "" + back);
		obey(as);
		check("anticheat: atravesarla de un paso de 3.5: contado y de vuelta", again("noclip", () -> {
			place(as, col.x - 0.6, gy, gz);
			for( _ in 0...10 ) step(as, col.x - 0.6, gy, gz);
			back = step(as, col.x + 2.9, gy, gz);
		}) && near(back, col.x - 0.6, gy, gz), "" + back);
		obey(as);
		wall(null);
		for( dx in -1...3 ) for( dy in -1...2 ) for( dz in 10...13 ) aw.setBlock(col.x + dx, col.y + dy, top + dz, rockB);
		check("anticheat: bajar de golpe a traves de un suelo de 3: contado y de vuelta arriba", again("noclip", () -> {
			place(as, gx, gy, top + 13.01);
			for( _ in 0...10 ) step(as, gx, gy, top + 13.01);
			back = step(as, gx, gy, gz);
		}) && near(back, gx, gy, top + 13.01), "" + back);
		obey(as);
		for( dx in -1...3 ) for( dy in -1...2 ) for( dz in 10...13 ) aw.setBlock(col.x + dx, col.y + dy, top + dz, null);
		var spent = 0.;
		check("anticheat: el doble de rapido (ida y vuelta en el llano): contado, y no llega lejos", again("speed", () -> {
			place(as, col.x - 0.5, gy, gz);
			var t0 = now;
			x = col.x - 0.5;
			var run = 9.6 * 0.05;
			for( _ in 0...400 ) {
				if( as.cheat.correcting ) x = as.cheat.x;
				if( x + run > col.x + 2.6 || x + run < col.x - 0.6 ) run = -run;
				var before = as.pos.x;
				x += run;
				var r = step(as, x, gy, gz);
				if( r != null && r.x == x ) gone += Math.abs(r.x - before);
			}
			spent = now - t0;
		}) && gone < 9.6 * spent * 0.85, gone + " en " + spent + " s");
		obey(as);
		check("anticheat: quedarse en el aire: contado y de vuelta al suelo", again("hover", () -> {
			place(as, gx + 3, gy, gz);
			var z = gz;
			back = null;
			for( _ in 0...60 ) step(as, gx + 3, gy, z = Math.min(gz + 6, z + 0.1));
			for( _ in 0...200 ) {
				var r = step(as, gx + 3, gy, gz + 6);
				if( r != null && r.z != gz + 6 ) back = r;
			}
		}) && onGround(back, gx + 3, gy), "" + back);
		obey(as);
		// con 4 estados por segundo (un juego a 4 imagenes/s, o uno que manda menos): cada uno cuenta 0.1 s de juego, y se le ve igual
		check("anticheat: quedarse en el aire con 4 estados por segundo: contado", again("hover", () -> {
			place(as, gx + 3, gy, gz);
			var z = gz;
			for( _ in 0...60 ) step(as, gx + 3, gy, z = Math.min(gz + 6, z + 0.1));
			for( _ in 0...120 ) if( !as.cheat.correcting ) step(as, gx + 3, gy, gz + 6, 0.25);
		}) && as.cheat.correcting);
		obey(as);
		// la correccion que el juego aplica tarde (lag) salta adonde se le devolvio: no es un teletransporte. Un estado de antes de
		// aplicarla, cerca de alli, ya contaba como vuelto y sigue en el aire unos bloques de lado; o la que se le volvio a mandar llega
		// cuando ya habia vuelto y andado. El salto llega de golpe (0 ms) con lo anterior, como lo que la red retiene
		var hx = gx + 2.3, hy = gy + 1.3, tele = 0;
		function drift( z : Float ) for( k in 1...23 ) step(as, hx - 3.6 * k / 22, hy - 2.6 * k / 22, z);
		check("anticheat: flotar cerca del suelo y la correccion llega tarde (un estado de antes ya valia): solo el vuelo", again("hover", () -> {
			place(as, hx, hy, gz);
			var z = gz;
			for( _ in 0...30 ) step(as, hx, hy, z = Math.min(gz + 3, z + 0.1));
			for( _ in 0...400 ) if( !as.cheat.correcting ) step(as, hx, hy, gz + 3);
			tele = counted("teleport");
			step(as, hx, hy, gz + 3);
			drift(gz + 3);
			step(as, hx, hy, gz, 0);
		}) && counted("teleport") == tele && near(as.pos, hx, hy, gz), countsText());
		obey(as);
		check("anticheat: la correccion que se le volvio a mandar llega cuando ya habia vuelto y andado: solo el vuelo", again("hover", () -> {
			place(as, hx, hy, gz);
			var z = gz;
			for( _ in 0...60 ) step(as, hx, hy, z = Math.min(gz + 6, z + 0.1));
			for( _ in 0...400 ) if( !as.cheat.correcting ) step(as, hx, hy, gz + 6);
			for( _ in 0...40 ) step(as, hx, hy, gz + 6);
			tele = counted("teleport");
			obey(as);
			drift(gz);
			step(as, hx, hy, gz, 0);
		}) && counted("teleport") == tele && near(as.pos, hx, hy, gz), countsText());
		obey(as);
		check("anticheat: justo despues, un salto de 10 bloques a otro sitio: contado y de vuelta", again("teleport", () -> {
			back = step(as, hx + 10, hy, ground(hx + 10, hy));
		}) && near(back, hx, hy, gz), "" + back);
		obey(as);
		check("anticheat: el salto adonde se le devolvio hace mas de " + ServerAnticheat.LATE + " s: contado", again("teleport", () -> {
			drift(gz);
			wait(ServerAnticheat.LATE + 1);
			back = step(as, hx, hy, gz);
		}) && near(back, hx - 3.6, hy - 2.6, gz), "" + back);
		obey(as);
		check("anticheat: subir 40 bloques: contado y de vuelta al suelo", again("fly", () -> {
			place(as, gx + 3, gy, gz);
			var z = gz;
			back = null;
			for( _ in 0...100 ) {
				var r = step(as, gx + 3, gy, z = Math.min(gz + 40, z + 0.5));
				if( r != null && r.z != z && back == null ) back = r;
			}
		}) && onGround(back, gx + 3, gy), "" + back);
		obey(as);
		var rz = w.topCollide(rock.x, rock.y) - 8;
		check("anticheat: atravesar la roca: contado y de vuelta fuera", again("noclip", () -> {
			// llega a un hueco junto a la roca (el ultimo sitio fuera) y entra en ella
			aw.setBlock(rock.x - 1, rock.y, rz, null);
			aw.setBlock(rock.x - 1, rock.y, rz + 1, null);
			place(as, rock.x - 0.5, rock.y + 0.5, rz);
			back = null;
			for( k in 0...16 ) {
				var r = step(as, rock.x + 0.5 + k * 0.45, rock.y + 0.5, rz);
				if( r != null && r.x != rock.x + 0.5 + k * 0.45 && back == null ) back = r;
			}
		}) && near(back, rock.x - 0.5, rock.y + 0.5, rz), "" + back);
		obey(as);
		check("anticheat: sobrevivir a una caida de " + tall + " bloques: contado y muere", again("nofall", () -> {
			fallFrom(as, tall, false);
			wait(8);
		}) && until(() -> ana.has(m -> m.match(SCorrect(1, _, _, _)))));
		// no la aplica: la aplica el servidor, y hasta que vuelve a su nave no cuenta ni toca nada
		wait(4);
		var text = sys.io.File.getContent(dir + "/serveur.log");
		check("anticheat: no muere: el servidor le mata", cheat.dead(as) && text.indexOf("anticheat: Ana dies by the server") >= 0);
		check("anticheat: muerto por el servidor, su partida ya en su nave", as.record.px == -1 && as.record.pz == -1 && as.toShip, as.record.px + " " + as.toShip);
		check("anticheat: muerto, no toca nada", step(as, gx, gy, gz) == null
			&& !@:privateAccess server.worlds.near(as, as.instance, col.x, col.y, w.topCollide(col.x, col.y) - 1));
		check("anticheat: su muerte llega tarde: no otra vez", !cheat.onDeath(as));
		check("anticheat: en su nave, sigue", step(as, gx, gy, WorldData.SHIP_Z + 2) != null && !cheat.dead(as) && cheat.onDeath(as));
		// step no pasa por ServerWorlds.handle, que lo quita con el primer estado en su nave
		as.toShip = false;
		check("anticheat: sin aire mas de lo posible: contado y se ahoga", again("noair", () -> {
			place(as, sx, sy, seaBottom + 0.01);
			for( _ in 0...Std.int((lim.drown + 8) * 20) ) step(as, sx, sy, seaBottom + 0.01);
		}) && until(() -> ana.has(m -> m.match(SCorrect(2, _, _, _)))));
		check("anticheat: 10 s en la lava sin morir: contado y muere", again("nohurt", () -> {
			aw.setBlock(col.x, col.y, top, lava);
			place(as, gx, gy, gz);
			for( _ in 0...200 ) step(as, gx, gy, gz);
			aw.setBlock(col.x, col.y, top, null);
		}) && until(() -> ana.has(m -> switch( m ) {
			case SCorrect(3, c, _, _): c == 2;
			default: false;
		})));
		place(as, gx, gy, gz);
		// (el aterrizaje se ve hasta 0.6 por encima del suelo: se cuenta una caida algo menor)
		var fall40 = lim.fallHurt(38), falls = Math.ceil(base.lifeMax * 1.5 / Math.max(fall40, 1)) + 1;
		check("anticheat: " + falls + " caidas de 40 bloques sin morir: contado y muere", fall40 > 0 && again("nohurt", () -> {
			for( z in Std.int(gz)...Std.int(gz) + 40 ) aw.setBlock(col.x, col.y, z, rockB);
			for( _ in 0...falls ) {
				// sube por su nave (el teletransportador) a lo alto de la columna y se tira
				step(as, gx, gy, WorldData.SHIP_Z + 2);
				step(as, gx, gy, gz + 40);
				var a = { gravity : 0., jetpack : 1., z : gz + 40 };
				var acc = 0.;
				while( a.z > gz ) {
					airTick(a, false);
					acc += 1 / 32;
					if( acc >= 0.05 ) {
						step(as, gx + 1.1, gy, Math.max(gz, a.z), acc);
						acc = 0;
					}
				}
				for( _ in 0...10 ) step(as, gx + 1.1, gy, gz);
			}
			for( z in Std.int(gz)...Std.int(gz) + 40 ) aw.setBlock(col.x, col.y, z, null);
			wait(6);
		}), fall40 + " x " + falls);
		// romper un bloque que no se ve (detras de dos de roca): no se rompe; el segundo cuenta
		var hidden = 0;
		aw.setBlock(col.x + 2, col.y, top, rockB);
		for( dx in 0...2 ) for( dz in 0...3 ) aw.setBlock(col.x + dx, col.y, top + dz, rockB);
		check("anticheat: romper un bloque que no se ve: no se rompe, el segundo cuenta", again("sight", () -> {
			place(as, col.x - 0.5, gy, gz);
			for( _ in 0...10 ) step(as, col.x - 0.5, gy, gz);
			for( _ in 0...2 ) {
				now += 2;
				if( !cheat.mine(as, rockB, col.x + 2, col.y, top) ) hidden++;
			}
		}) && hidden == 2);
		for( dx in 0...3 ) for( dz in 0...3 ) aw.setBlock(col.x + dx, col.y, top + dz, null);
		var shipStays = true;
		check("anticheat: la nave salta 200 bloques: contado y no se mueve", again("ship", () -> {
			place(as, gx + 3, gy, gz);
			cheat.onShipOffset(as, Std.int(gx + 3), Std.int(gy));
			now += 0.1;
			shipStays = !cheat.onShipOffset(as, (Std.int(gx) + 203) % size, Std.int(gy));
		}) && shipStays);
		check("anticheat: aparecer lejos de su nave y de su sitio: contado y de vuelta a su sitio", again("arrive", () -> {
			as.record.px = gx;
			as.record.py = gy;
			as.record.pz = gz;
			cheat.onPlanet(as);
			back = step(as, (gx + 150) % size, gy, ground((gx + 150) % size, gy));
		}) && near(back, gx, gy, gz));
		obey(as);
		check("anticheat: romper 30 bloques de golpe: los de mas no se rompen", again("fastmine", () -> {
			wait(3);
			var ok = 0;
			for( _ in 0...30 ) if( cheat.mine(as, rockB, col.x + 1, col.y, w.topCollide(col.x, col.y) - 1) ) ok++;
			if( ok == 0 || ok >= 30 ) throw "rotos " + ok;
		}));
		// con un turbo minero cerca (x3) tampoco: 30 de golpe, y el doble de su ritmo, se notan
		var aTurbo = Block.get(BMiningGenerator), atop = aw.topCollide(col.x, col.y);
		aw.setBlock(col.x + 11, col.y, atop, aTurbo);
		as.instance.process.onSet(col.x + 11, col.y, atop, null, aTurbo);
		check("anticheat: con el turbo minero, romper 30 bloques de golpe: los de mas no se rompen", again("fastmine", () -> {
			wait(3);
			var ok = 0;
			for( _ in 0...30 ) if( cheat.mine(as, rockB, col.x + 1, col.y, atop - 1) ) ok++;
			if( ok == 0 || ok >= 30 ) throw "rotos " + ok;
		}));
		check("anticheat: con el turbo minero, el doble de su ritmo: los de mas no se rompen", again("fastmine", () -> {
			wait(3);
			var ok = 0;
			for( _ in 0...60 ) {
				now += 1 / base.minePower(6, 1, rockB.requiredPower) / 32;
				if( cheat.mine(as, rockB, col.x + 1, col.y, atop - 1) ) ok++;
			}
			if( ok == 0 || ok >= 60 ) throw "rotos " + ok;
		}));
		aw.setBlock(col.x + 11, col.y, atop, null);
		as.instance.process.onSet(col.x + 11, col.y, atop, aTurbo, null);
		// romper a su ritmo con latencia: lo minado durante un corte de la red llega de golpe. Hasta MINE_BURST / MINE_MARGIN s
		// (~5.7) todo se rompe sin contar nada; antes, con MINE_BURST 2.5, a partir de ~3.6 s se rechazaban bloques que el juego
		// ya habia quitado
		// (un bloque blando, de unas decimas: la roca tarda 1.5 s con el laser del principio y cuenta a saltos)
		var soft : Block = null, least = 0.;
		for( b in Block.all ) {
			if( b == null || b.requiredPower == null || b.requiredPower <= 0 || b.quickBreaks != null || !b.hasProp(PCanPick) ) continue;
			var l = 1 / HeroStats.of(as.record).minePower(1, 1, b.requiredPower) / HeroStats.FPS;
			if( l >= 0.15 && l <= 0.5 && (soft == null || l < least) ) {
				soft = b;
				least = l;
			}
		}
		function mineAt( dt : Float ) : Bool {
			now += dt;
			return cheat.mine(as, soft, col.x + 1, col.y, atop - 1);
		}
		for( lag in [3.4, 3.8, 5.] ) {
			// lejos del turbo (TURBO_KEEP) y unos bloques a su ritmo
			wait(6);
			var before = counted("fastmine"), ok = 0, n = 0;
			for( _ in 0...20 ) {
				n++;
				if( mineAt(least) ) ok++;
			}
			now += lag;
			for( _ in 0...Math.floor(lag / least) ) {
				n++;
				if( mineAt(0) ) ok++;
			}
			check("anticheat: a su ritmo, " + lag + " s de mineria que llegan de golpe (latencia): todo se rompe, nada contado", ok == n && counted("fastmine") == before,
				ok + " / " + n + " (" + soft.k + ", un bloque cada " + Math.round(least * 1000) + " ms)");
		}
		// y el que mina al doble de su ritmo durante 20 s: no pasa de su ritmo / MINE_MARGIN (mas un cupo de MINE_BURST), contado
		wait(6);
		var before = counted("fastmine"), ok = 0, n = Math.ceil(20 / (least / 2));
		for( _ in 0...n ) if( mineAt(least / 2) ) ok++;
		var most = Math.floor((20 + @:privateAccess ServerAnticheat.MINE_BURST) / (least * @:privateAccess ServerAnticheat.MINE_MARGIN)) + 1;
		check("anticheat: al doble de su ritmo durante 20 s: los de mas no se rompen, contado", ok > 0 && ok <= most && ok < n && counted("fastmine") > before,
			ok + " / " + n + " (como mucho " + most + ")");
		check("anticheat: a Ana, \"Accion prohibida\"", until(() -> ana.notice("ac.denied")));
		// en creativo (lo da el servidor) no se mira
		clear();
		before = total();
		as.creative = true;
		place(as, gx, gy, gz);
		var free = step(as, gx + 200, gy, gz + 50);
		as.creative = false;
		check("anticheat: en creativo no se mira ni se corrige", total() == before && near(free, gx + 200, gy, gz + 50));

		// ---- el registro de la Administracion (ServerCheatLog)
		var log = server.cheatLog;
		var all = log.query("", "", "d");
		check("anticheat: lo de Ana en el registro, de lo mas nuevo", all.total > 10 && all.list.length == all.total
			&& Lambda.foreach(all.list, c -> c.name == "Ana") && all.list[0].t >= all.list[all.list.length - 1].t, "" + all.total);
		var flies = log.query("an", "fly", "d");
		check("anticheat: filtrado por tipo y jugador", flies.total >= 1 && Lambda.foreach(flies.list, c -> c.check == "fly" && c.name == "Ana")
			&& log.query("leo", "", "d").total == 0, flies.total + " " + [for( c in all.list ) c.check].join(","));
		var byType = log.query("", "", "c");
		var order = [for( c in byType.list ) CheatChecks.ALL.indexOf(c.check)];
		var sortedOk = true;
		for( k in 1...order.length ) if( order[k] < order[k - 1] ) sortedOk = false;
		check("anticheat: ordenado por tipo", sortedOk && byType.total == all.total);
		log.flush();
		check("anticheat: el registro se guarda (al volver a abrir, lo mismo)", new ServerCheatLog(@:privateAccess server.db).size() == log.size());

		// ---- por la red, con la hora de verdad (Tom)
		ServerAnticheat.clock = MonoClock.now;
		@:privateAccess cheat.pointed = new Map();
		var tw = ts.instance.world;
		var tx = col.x + 0.5, ty = col.y + 0.5, tz = tw.topCollide(col.x, col.y) + 0.01;
		for( z in Std.int(tz)...Std.int(tz) + 80 ) tw.setBlock(col.x, col.y, z, null);
		tom.client.send(CState(st(tx, ty, WorldData.SHIP_Z + 2)));
		until(() -> false, 0.1);
		tom.client.send(CState(st(tx, ty, tz)));
		until(() -> false, 0.3);
		// 12 bloques de roca a su alrededor, rotos de golpe: unos si, los de mas no (sin gastar su carga)
		var cells = [];
		for( dx in -2...3 ) for( dy in -2...3 ) if( cells.length < 12 && (dx != 0 || dy != 0) ) {
			tw.setBlock(col.x + dx, col.y + dy, Std.int(tz), rockB);
			cells.push({ x : col.x + dx, y : col.y + dy });
		}
		var seq = 100;
		for( c in cells ) tom.client.send(CBreak(++seq, c.x, c.y, Std.int(tz), rockB.index));
		until(() -> result(tom, seq) != null);
		var yes = 0, no = 0;
		for( k in 101...seq + 1 ) if( result(tom, k) == true ) yes++ else if( result(tom, k) == false ) no++;
		check("anticheat: por la red, el laser demasiado rapido: unos si, los de mas no", yes > 0 && no > 0 && yes + no == cells.length, yes + " / " + no);
		// cada bloque rechazado vuelve al juego (que ya lo habia quitado) con la celda del servidor: NetGame la vuelve a poner
		var restored = 0;
		for( k in 101...seq + 1 ) for( m in tom.msgs ) switch( m ) {
			case SSetResult(q, false, cur) if( q == k ):
				var c = cells[k - 101], z = Std.int(tz);
				if( cur == tw.valueAt(((c.x + c.y * tw.size) << WorldData.ZBITS) | z) && tw.block(c.x, c.y, z) == rockB ) restored++;
			default:
		}
		check("anticheat: por la red, cada bloque rechazado vuelve con la celda del servidor (la roca)", restored == no, restored + " / " + no);
		check("anticheat: y \"Accion prohibida\" abajo", until(() -> tom.notice("ac.denied")));
		// teletransporte: de vuelta (SCorrect) y el servidor le tiene donde estaba; romper alli no
		var far = (tx + 100) % tw.size, fz = tw.topCollide(Std.int(far), Std.int(ty)) + 0.01;
		tom.client.send(CState(st(far, ty, fz)));
		check("anticheat: por la red, teletransporte: de vuelta donde estaba", until(() -> tom.has(m -> switch( m ) {
			case SCorrect(0, cx, cy, _): Math.abs(cx - tx) < 0.01 && Math.abs(cy - ty) < 0.01;
			default: false;
		})) && Math.abs(ts.pos.x - tx) < 0.01);
		tw.setBlock(Std.int(far) + 1, Std.int(ty), Std.int(fz), rockB);
		tom.client.send(CBreak(++seq, Std.int(far) + 1, Std.int(ty), Std.int(fz), rockB.index));
		check("anticheat: alli no se rompe nada (no esta alli)", until(() -> result(tom, seq) != null) && result(tom, seq) == false
			&& tw.block(Std.int(far) + 1, Std.int(ty), Std.int(fz)) == rockB);
		// la aplica: sigue, y rompe a su lado
		tom.client.send(CState(st(tx, ty, tz)));
		until(() -> false, 0.3);
		tom.client.send(CState(st(tx + 0.3, ty, tz)));
		until(() -> false, 1);
		tw.setBlock(col.x + 1, col.y, Std.int(tz), rockB);
		tom.client.send(CBreak(++seq, col.x + 1, col.y, Std.int(tz), rockB.index));
		check("anticheat: de vuelta, juega normal (rompe a su lado)", until(() -> result(tom, seq) != null) && result(tom, seq) == true
			&& Math.abs(ts.pos.x - (tx + 0.3)) < 0.01, "" + result(tom, seq));
		// el sitio de su partida es el que ha visto el servidor (keepPlace, en cada guardado): el juego ya no manda el suyo
		server.worlds.markRecord(ts);
		check("anticheat: el sitio de su partida, el del servidor", until(() -> Math.abs(ts.record.px - (tx + 0.3)) < 0.01)
			&& Math.abs(ts.record.py - ty) < 0.01, ts.record.px + "," + ts.record.py);
		// y desde el espacio: se queda el de antes
		tom.client.send(CTakeoff);
		until(() -> ts.instance == null);
		server.worlds.markRecord(ts);
		until(() -> false, 1.2);
		check("anticheat: desde el espacio, el sitio de antes", Math.abs(ts.record.px - (tx + 0.3)) < 0.01, "" + ts.record.px);
		tom.client.send(CLand("", TutoSetup.PLANET));
		check("anticheat: vuelve a su planeta", until(() -> ts.instance != null && ts.instance.ready(), 30));
		tw = ts.instance.world;
		tom.client.send(CState(st(tx, ty, WorldData.SHIP_Z + 2)));
		until(() -> false, 0.2);
		tom.client.send(CState(st(tx, ty, tz)));
		until(() -> false, 0.2);
		// sigue haciendo trampas sin aplicar nada: nadie le echa; los moderadores lo saben (los demas no)
		for( k in 0...3 ) {
			tom.client.send(CState(st((tx + 100 * (k + 1)) % tw.size, ty, tz)));
			until(() -> false, 3.2);
		}
		check("anticheat: nadie es expulsado", tom.kicked == null && ts.state == SPlay);
		check("anticheat: los moderadores lo saben", until(() -> sam.notice("ac.flag")));
		check("anticheat: los demas jugadores no", !leo.notice("ac.flag"));
		text = sys.io.File.getContent(dir + "/serveur.log");
		check("anticheat: en serveur.log, Ana y Tom; de Leo nada", text.indexOf("anticheat: Tom teleport") >= 0
			&& text.indexOf("anticheat: Ana fly") >= 0 && text.indexOf("anticheat: Leo") < 0);
		// la Administracion por la red: los moderadores, con su filtro; los demas no
		sam.client.send(CAdminQuery(QCheats, "c=teleport|p=" + AdminArgs.value("to") + "|o=p"));
		var got : { total : Int, list : Array<NetCheat> } = null;
		check("anticheat: Administracion > Antitrampas: los teletransportes de Tom", until(() -> {
			for( m in sam.msgs ) switch( m ) {
				case SAdminCheats(t, l): got = { total : t, list : l };
				default:
			}
			got != null;
		}) && got.total >= 3 && Lambda.foreach(got.list, c -> c.check == "teleport" && c.name == "Tom"), got == null ? "" : "" + got.total);
		leo.client.send(CAdminQuery(QCheats, ""));
		check("anticheat: un jugador sin derechos no lo ve", until(() -> leo.notice("mp.admin.denied")) && !leo.has(m -> m.match(SAdminCheats(_, _))));
		server.stop();
	}

	/**
	 * La nave en el servidor (ServerShip): solo se pone y se quita en las zonas del sintetizador, lo que se quita vuelve como
	 * suelto de a bordo, fabrica el servidor (con los bloques de la zona o del inventario), el stockage no crea nada y lo que se
	 * tira a bordo queda en la nave.
	 */
	/**
	 * Lo suelto a bordo (ServerShip.loot) no esta en la partida: al desconectarse pasa al inventario, lo que quepa (keepLoot), y al
	 * volver lo tiene. Lo fabricado por el sintetizador sin recoger y lo tirado a bordo; despues, al parar el servidor con el dentro.
	 */
	static function shipLootTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55171);
		clients = [];
		var f = add(new TestClient("Fia", secret(41)));
		f.tcp(55171);
		until(() -> f.welcome != null);
		f.client.send(CSetMode(false));
		f.client.send(CNewGame(false));
		until(() -> f.has(m -> m.match(SRecord(_))) && lastInv(f) != null);
		var wood = Block.get(BWood), rock = Block.get(BRock);
		// una madera en la zona del sintetizador (sin otra en el inventario: la receta gasta la de la zona) y a fabricar; lo que
		// sale se queda suelto a bordo. owed: lo que hay suelto, por bloque
		function craft( c : TestClient, seq : Int ) : Map<Int, Int> {
			var cs = @:privateAccess server.sessionById(c.id);
			var ship = server.worlds.shipOf(cs);
			var a = ship.crafts[0];
			server.worlds.items.devGive(cs, wood, 1);
			until(() -> count(lastInv(c), wood.index) == 1);
			var slot = -1, li = lastInv(c);
			for( i in 0...li.t.length ) if( li.t[i] != null && li.t[i].k == wood.index ) slot = i + 1;
			var here = ship.world.block(a.x, a.y, a.z);
			c.client.send(CShipSet(seq, a.x, a.y, a.z, here == null ? 0 : here.index, wood.index, slot));
			until(() -> c.has(m -> m.match(SSetResult(_, true, _))) && a.engine.checkAll() != null);
			var n0 = Lambda.count(ship.loot);
			c.client.send(CShipCraft(a.out.x, a.out.y, a.out.z));
			check("sintetizador: lo fabricado queda suelto a bordo", until(() -> Lambda.count(ship.loot) > n0));
			var owed = new Map<Int, Int>();
			for( l in ship.loot ) owed.set(l.b.index, (owed.exists(l.b.index) ? owed.get(l.b.index) : 0) + l.n);
			return owed;
		}
		// vuelve a entrar (la misma identidad): el inventario que le manda el servidor
		function back() : TestClient {
			var c = add(new TestClient("Fia", secret(41)));
			c.tcp(55171);
			until(() -> c.welcome != null && lastInv(c) != null);
			return c;
		}
		// lo que tenia de cada uno al irse (base) y lo suelto (owed): al volver, todo en el inventario
		function counts( c : TestClient, owed : Map<Int, Int> ) return [for( k in owed.keys() ) k => count(lastInv(c), k)];
		function has( c : TestClient, owed : Map<Int, Int>, base : Map<Int, Int> ) : Bool {
			for( k => n in owed ) if( count(lastInv(c), k) != base.get(k) + n ) return false;
			return true;
		}
		function list( c : TestClient, owed : Map<Int, Int>, base : Map<Int, Int> )
			return [for( k => n in owed ) Block.all[k].k + " " + base.get(k) + "+" + n + " -> " + count(lastInv(c), k)].join(", ");
		var owed = craft(f, 1);
		// y tres rocas tiradas a bordo
		var fs = @:privateAccess server.sessionById(f.id);
		var a = server.worlds.shipOf(fs).crafts[0];
		server.worlds.items.devGive(fs, rock, 3);
		until(() -> count(lastInv(f), rock.index) == 3);
		f.client.send(CState({ id : 0, x : a.x + 0.5, y : a.y + 0.5, z : a.z + WorldData.SHIP_Z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		var rs = -1, ri = lastInv(f);
		for( i in 0...ri.t.length ) if( ri.t[i] != null && ri.t[i].k == rock.index ) rs = i + 1;
		f.client.send(CThrow(2, rs, 3));
		until(() -> f.has(m -> m.match(SInventory(2, _))) && count(lastInv(f), rock.index) == 0);
		owed.set(rock.index, 3);
		var base = counts(f, owed);
		f.client.close();
		until(() -> @:privateAccess server.sessionById(f.id) == null);
		var g = back();
		check("sintetizador: al desconectarse, lo suelto a bordo pasa al inventario", has(g, owed, base), list(g, owed, base));
		// parar el servidor con el dentro: tambien
		var owed2 = craft(g, 3);
		var base2 = counts(g, owed2);
		server.stop();
		clients = [];
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55171);
		var h = back();
		check("sintetizador: al parar el servidor, tambien", has(h, owed2, base2), list(h, owed2, base2));
		server.stop();
		clients = [];
	}

	static function shipTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55095);
		clients = [];
		var f = add(new TestClient("Fia", secret(40)));
		f.tcp(55095);
		until(() -> f.welcome != null);
		f.client.send(CSetMode(false));
		f.client.send(CNewGame(false));
		until(() -> f.has(m -> m.match(SRecord(_))) && lastInv(f) != null);
		var fs = @:privateAccess server.sessionById(f.id);
		var ship = server.worlds.shipOf(fs);
		var c = ship.crafts[0];
		var wood = Block.get(BWood);
		server.worlds.items.devGive(fs, wood, 2);
		until(() -> count(lastInv(f), wood.index) == 2);
		var slot = -1;
		var fi = lastInv(f);
		for( i in 0...fi.t.length ) if( fi.t[i] != null && fi.t[i].k == wood.index ) slot = i + 1;
		var x = c.x, y = c.y, z = c.z;
		var here = ship.world.block(x, y, z);
		f.client.send(CShipSet(1, x, y, z, here == null ? 0 : here.index, wood.index, slot));
		check("nave: poner en la zona del sintetizador gasta el bloque", until(() -> f.has(m -> m.match(SSetResult(1, true, _))))
			&& until(() -> count(lastInv(f), wood.index) == 1) && ship.world.block(x, y, z) == wood && fs.record.shipEdits.length > 0);
		f.client.send(CShipSet(2, c.x - 3 < 0 ? c.x + c.w + 3 : c.x - 3, c.y, c.z, 0, wood.index, slot));
		check("nave: fuera de las zonas no se pone nada", until(() -> f.has(m -> m.match(SSetResult(2, false, _)))) && until(() -> count(lastInv(f), wood.index) == 1));
		f.client.send(CShipSet(3, x, y, z, wood.index, 0, 0));
		var lid = -1;
		check("nave: quitar suelta el bloque a bordo", until(() -> { for( l in loots(f) ) if( l.id >= ServerShip.LOOT_BASE && l.gi == wood.index ) lid = l.id; lid >= 0; }) && ship.world.block(x, y, z) == null);
		f.client.send(CPick(4, lid));
		check("nave: recogerlo lo devuelve al inventario", until(() -> count(lastInv(f), wood.index) == 2 && !loots(f).exists(lid)));
		// receta con el bloque de la zona (el inventario no tiene bastante: se gasta el de la zona)
		f.client.send(CShipSet(5, x, y, z, 0, wood.index, slot));
		until(() -> f.has(m -> m.match(SSetResult(5, true, _))));
		var r = c.engine.checkAll();
		var before = Lambda.count(loots(f));
		if( r != null ) {
			// sin madera en el inventario, la receta gasta la de la zona
			var ws = -1;
			var li = lastInv(f);
			for( i in 0...li.t.length ) if( li.t[i] != null && li.t[i].k == wood.index ) ws = i + 1;
			fs.record.inv.t[ws - 1] = null;
			f.client.send(CShipCraft(c.out.x, c.out.y, c.out.z));
			check("nave: el servidor fabrica con la zona (la vacia y suelta el resultado)", until(() -> f.has(m -> m.match(SShipCells(_))) && Lambda.count(loots(f)) > before)
				&& ship.world.block(x, y, z) == null);
		} else check("nave: hay receta para un bloque de madera", false);
		// stockage: mover del inventario al stockage vale; inventar algo no
		server.worlds.items.devGive(fs, Block.get(BRock), 5);
		until(() -> count(lastInv(f), Block.get(BRock).index) == 5);
		var inv = lastInv(f);
		var st = StorageData.ensure(fs.record);
		var nst : NetInv = { t : [for( s in st.t ) s], charges : [] };
		var ninv : NetInv = { t : [for( s in inv.t ) s == null ? null : { k : s.k, n : s.n }], charges : inv.charges };
		for( i in 0...ninv.t.length ) if( ninv.t[i] != null && ninv.t[i].k == Block.get(BRock).index ) { nst.t[0] = { k : ninv.t[i].k, n : ninv.t[i].n }; ninv.t[i] = null; }
		f.client.send(CStorage(6, nst, ninv));
		check("nave: el stockage guarda lo que sale del inventario", until(() -> f.has(m -> m.match(SInventory(6, _)))) && count(lastInv(f), Block.get(BRock).index) == 0
			&& fs.record.storage.t[0] != null && fs.record.storage.t[0].n == 5);
		var cheat : NetInv = { t : [for( s in st.t ) s == null ? null : { k : s.k, n : s.n }], charges : [] };
		cheat.t[1] = { k : Block.get(BChest).index, n : 1 };
		f.client.send(CStorage(7, cheat, ninv));
		check("nave: el stockage no crea nada", until(() -> f.has(m -> m.match(SInventory(7, _)))) && fs.record.storage.t[1] == null);
		// una partida creativa traida al servidor: 30 rosas en el inventario (maximo 10); el stockage sigue funcionando para lo
		// demas (antes se rechazaba todo) y las rosas no pueden subir
		var pink = Type.enumIndex(Common.ChargeKind.CPink);
		var ic = fs.record.inv.charges;
		for( c in ic.copy() ) if( c.c == pink ) ic.remove(c);
		ic.push({ c : pink, n : 30 });
		var back : NetInv = { t : [for( s in fs.record.inv.t ) s == null ? null : { k : s.k, n : s.n }], charges : [for( c in ic ) { c : c.c, n : c.n }] };
		for( i in 0...back.t.length ) if( back.t[i] == null ) { back.t[i] = { k : Block.get(BRock).index, n : 5 }; break; }
		var empty : NetInv = { t : [for( s in fs.record.storage.t ) null], charges : [for( c in fs.record.storage.charges ) { c : c.c, n : c.n }] };
		f.client.send(CStorage(8, empty, back));
		check("nave: con 30 rosas (maximo 10) el stockage sigue funcionando", until(() -> f.has(m -> m.match(SInventory(8, _))))
			&& fs.record.storage.t[0] == null && count(lastInv(f), Block.get(BRock).index) == 5);
		// 2 rosas guardadas que vuelven al inventario: los totales cuadran, pero 32 pasaria de las 30 que ya tenia
		fs.record.storage.charges = [{ c : pink, n : 2 }];
		var more : NetInv = { t : back.t, charges : [for( c in back.charges ) { c : c.c, n : c.c == pink ? c.n + 2 : c.n }] };
		f.client.send(CStorage(9, { t : empty.t, charges : [] }, more));
		check("nave: las rosas de mas no pueden subir", until(() -> f.has(m -> m.match(SInventory(9, _))))
			&& Lambda.exists(fs.record.inv.charges, c -> c.c == pink && c.n == 30) && fs.record.storage.charges.length == 1);
		// cargas repetidas (un juego trucado) se cuentan juntas: 5 x 2 rosas son 10 y no caben en un stockage de 2, ni 2 x 6 en un
		// inventario de 10 (antes se miraba cada entrada sola)
		for( c in ic.copy() ) if( c.c == pink ) ic.remove(c);
		ic.push({ c : pink, n : 10 });
		fs.record.storage.charges = [];
		var others = [for( c in ic ) if( c.c != pink ) { c : c.c, n : c.n }];
		var invT = [for( s in fs.record.inv.t ) s == null ? null : { k : s.k, n : s.n }];
		var noBlocks = [for( s in fs.record.storage.t ) s == null ? null : { k : s.k, n : s.n }];
		f.client.send(CStorage(40, { t : noBlocks, charges : [for( i in 0...5 ) { c : pink, n : 2 }] }, { t : invT, charges : others }));
		check("nave: 5 x 2 rosas no caben en un stockage de 2", until(() -> f.has(m -> m.match(SInventory(40, _))))
			&& fs.record.storage.charges.length == 0 && Lambda.exists(fs.record.inv.charges, c -> c.c == pink && c.n == 10));
		fs.record.storage.charges = [{ c : pink, n : 2 }];
		f.client.send(CStorage(41, { t : noBlocks, charges : [] }, { t : invT, charges : others.concat([{ c : pink, n : 6 }, { c : pink, n : 6 }]) }));
		check("nave: 2 x 6 rosas no caben en un inventario de 10", until(() -> f.has(m -> m.match(SInventory(41, _))))
			&& fs.record.storage.charges.length == 1 && Lambda.count(fs.record.inv.charges, c -> c.c == pink) == 1
			&& Lambda.exists(fs.record.inv.charges, c -> c.c == pink && c.n == 10));
		// tirar a bordo: queda en la nave
		server.worlds.items.devGive(fs, wood, 3);
		until(() -> count(lastInv(f), wood.index) == 3);
		f.client.send(CState({ id : 0, x : c.x + 0.5, y : c.y + 0.5, z : c.z + WorldData.SHIP_Z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		var ts = -1;
		var ti = lastInv(f);
		for( i in 0...ti.t.length ) if( ti.t[i] != null && ti.t[i].k == wood.index ) ts = i + 1;
		var n0 = Lambda.count(ship.loot);
		f.client.send(CThrow(10, ts, 3));
		check("nave: lo tirado a bordo es un suelto de la nave", until(() -> f.has(m -> m.match(SInventory(10, _)))) && count(lastInv(f), wood.index) == 0 && Lambda.count(ship.loot) == n0 + 1);
		// la puerta blindada puesta en Y (BFFlip) sale de la casilla de la puerta, como en el planeta (variantsTest)
		var door = Block.get(BShipDoor), doorY = Block.get(BShipDoorY);
		server.worlds.items.devGive(fs, door, 1);
		until(() -> count(lastInv(f), door.index) == 1);
		var ds = -1;
		var di = lastInv(f);
		for( i in 0...di.t.length ) if( di.t[i] != null && di.t[i].k == door.index ) ds = i + 1;
		var dz = ship.world.block(x, y, z);
		f.client.send(CShipSet(11, x, y, z, dz == null ? 0 : dz.index, doorY.index, ds));
		check("nave: la puerta en Y sale de la casilla de la puerta", until(() -> result(f, 11) != null) && result(f, 11) == true
			&& ship.world.block(x, y, z) == doorY && until(() -> count(lastInv(f), door.index) == 0));
		server.stop();
	}

	/** cuantos SPatch de key ha recibido c */
	static function patchCount( c : TestClient, key : String ) : Int {
		return Lambda.count(c.msgs, m -> switch( m ) { case SPatch(k, _): k == key; default: false; });
	}

	/**
	 * Mejoras de la ESCorp en el servidor (ServerEcon, EscorpUpgrades, DeathDrops.fate), con un jugador que no es gestionnaire:
	 * comprar un nivel paga en hexalita; sin bastante o pasado el tope no se hace nada; un interruptor se enciende y se apaga; al
	 * morir, una bouee se gasta y el equipo se queda, pero no cuando lo guarda una sauvegarde (cometa, planeta principal) ni a
	 * bordo; sin nada, el contenedor; KEEP_MAIN se pierde al cambiar de principal; las licencias y el stockage son los de cada
	 * jugador; sin la opcion del servidor de perder el equipo, ni bouees ni sauvegardes.
	 */
	static function upgradesTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55089);
		clients = [];
		// el primero es el propietario (gestionnaire: licencias sin limite); las pruebas van con el segundo
		var own = add(new TestClient("Olga", secret(80)));
		own.tcp(55089);
		until(() -> own.welcome != null);
		var u = add(new TestClient("Uma", secret(81)));
		u.tcp(55089);
		until(() -> u.welcome != null);
		u.client.send(CNewGame(false));
		until(() -> u.has(m -> m.match(SRecord(_))) && lastInv(u) != null);
		var us = @:privateAccess server.sessionById(u.id);
		var info = us.record;
		var bonus = Type.enumIndex(Common.ChargeKind.CBonus), rock = Block.get(BRock).index;
		function setHex( n : Int ) {
			var cs = info.inv.charges;
			for( c in cs.copy() ) if( c.c == bonus ) cs.remove(c);
			if( n > 0 ) cs.push({ c : bonus, n : n });
		}
		function hex() : Int {
			for( c in info.inv.charges ) if( c.c == bonus ) return c.n;
			return 0;
		}
		var seq = 0;
		// una accion sobre una mejora, como el boton de su pantalla; espera a que el servidor la haya hecho (su SInventory)
		function act( id : String, a : EscorpUpgrades.UpgradeAction ) {
			var q = ++seq;
			u.client.send(CEcon(q, EUpgrade, id, a));
			until(() -> u.has(m -> switch( m ) { case SInventory(ack, _): ack == q; default: false; }));
		}
		var lv = EscorpUpgrades.level.bind(info);
		setHex(1000);
		act(EscorpUpgrades.STORAGE_SLOTS, UBuy);
		check("mejoras: comprar un nivel cobra su precio en hexalita", lv(EscorpUpgrades.STORAGE_SLOTS) == 1 && hex() == 800 && patched(u, "escorp") != null, hex() + "");
		setHex(100);
		act(EscorpUpgrades.STORAGE_SLOTS, UBuy);
		check("mejoras: sin bastante hexalita no se compra", lv(EscorpUpgrades.STORAGE_SLOTS) == 1 && hex() == 100);
		info.upgradeLevels.set(EscorpUpgrades.STORAGE_SLOTS, 8);
		setHex(20000);
		act(EscorpUpgrades.STORAGE_SLOTS, UBuy);
		check("mejoras: pasado el tope no se compra", lv(EscorpUpgrades.STORAGE_SLOTS) == 8 && hex() == 20000);
		act(EscorpUpgrades.KEEP_COMET, UBuy);
		check("mejoras: un interruptor comprado queda encendido", EscorpUpgrades.isOn(info, EscorpUpgrades.KEEP_COMET) && hex() == 19750);
		act(EscorpUpgrades.KEEP_COMET, UOff);
		check("mejoras: apagarlo es gratis", EscorpUpgrades.has(info, EscorpUpgrades.KEEP_COMET) && !EscorpUpgrades.isOn(info, EscorpUpgrades.KEEP_COMET) && hex() == 19750);
		act(EscorpUpgrades.KEEP_COMET, UOn);
		check("mejoras: y volver a encenderlo", EscorpUpgrades.isOn(info, EscorpUpgrades.KEEP_COMET) && hex() == 19750);
		act(EscorpUpgrades.KEEP_MAIN, UBuy);
		check("mejoras: sin planeta principal no se compra KEEP_MAIN", !EscorpUpgrades.has(info, EscorpUpgrades.KEEP_MAIN) && hex() == 19750);
		act(EscorpUpgrades.BUOY, UBuy);
		check("mejoras: una bouee", EscorpUpgrades.buoys(info) == 1 && hex() == 19720, hex() + "");
		// varias de una vez (GalaxyApp.askUpgradeCount): una compra seguida de otra, sin esperar
		for( i in 0...2 ) u.client.send(CEcon(++seq, EUpgrade, EscorpUpgrades.BUOY, UBuy));
		act(EscorpUpgrades.BUOY, UBuy);
		check("mejoras: tres bouees seguidas", EscorpUpgrades.buoys(info) == 4 && hex() == 19630, EscorpUpgrades.buoys(info) + " " + hex());
		// el detector de anomalias (interruptor de 600; Kubindex.approach) y las anomalias cerca de las que se ha pasado (Kubindex
		// near): las apunta el servidor (ServerKub.near)
		var hexBefore = hex();
		setHex(600);
		act(EscorpUpgrades.ANOMALY_DETECTOR, UBuy);
		check("mejoras: el detector de anomalias cuesta 600 y queda encendido", EscorpUpgrades.isOn(info, EscorpUpgrades.ANOMALY_DETECTOR) && hex() == 0, hex() + "");
		var ctx = { creative : true, freeLicenses : false };
		check("mejoras: el detector no sale en creativo", !EscorpUpgrades.shown(info, EscorpUpgrades.get(EscorpUpgrades.ANOMALY_DETECTOR), ctx));
		var old : Dynamic = haxe.Json.parse(haxe.Json.stringify(info));
		Reflect.deleteField(old.kub, "near");
		var oldInfo = SaveData.parse(old, "x");
		check("mejoras: una partida de antes, sin anomalias vistas", oldInfo != null && oldInfo.kub.near != null && oldInfo.kub.near.length == 0);
		setHex(hexBefore);
		info.upgradeLevels.set(EscorpUpgrades.BUOY, 1);
		// muertes: rocas en el inventario; cada CDeath termina con su SPatch "escorp"
		function give() {
			for( i in 0...info.inv.t.length ) info.inv.t[i] = null;
			info.inv.t[0] = { k : rock, n : 5 };
			server.worlds.items.sendInv(us);
		}
		function rocks() {
			var n = 0;
			for( s in info.inv.t ) if( s != null && s.k == rock ) n += s.n;
			return n;
		}
		function die( at : { x : Float, y : Float, z : Float } ) {
			u.client.send(CState({ id : 0, x : at.x, y : at.y, z : at.z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
			var n = patchCount(u, "escorp");
			u.client.send(CDeath(false));
			until(() -> patchCount(u, "escorp") > n);
		}
		function containers() return us.instance == null ? 0 : Lambda.count(us.instance.items.drops, d -> d.loot != null);
		// 1) en una cometa con KEEP_COMET: ni bouee ni contenedor; apagada, se gasta la bouee
		var uni = info.uni;
		var d = ExpData.ExpOffline.make(uni.seed, uni.start, null, null, null, uni.gone);
		Comets.devForce = d.systems[0].id;
		u.client.send(CLand("", Comets.idOf(d.systems[0].id)));
		until(() -> us.instance != null && us.instance.ready(), 30);
		var sp = us.instance.world.spawnPoint();
		give();
		die(sp);
		check("mejoras: en una cometa con su sauvegarde, el equipo se queda sin gastar bouee", info.comet != null && rocks() == 5 && EscorpUpgrades.buoys(info) == 1 && containers() == 0);
		act(EscorpUpgrades.KEEP_COMET, UOff);
		die(sp);
		check("mejoras: con la sauvegarde apagada, se gasta la bouee", rocks() == 5 && EscorpUpgrades.buoys(info) == 0 && containers() == 0);
		u.client.send(CTakeoff);
		until(() -> us.instance == null);
		Comets.devForce = -1;
		// 2) el planeta principal (el primero en el que se aterriza) con KEEP_MAIN: ni bouee ni contenedor
		var pid = TutoSetup.PLANET;
		u.client.send(CLand("", pid));
		until(() -> us.instance != null && us.instance.ready(), 30);
		var ground = dryPoint(us.instance.world);
		check("mejoras: el primer planeta es el principal", uni.main == pid);
		act(EscorpUpgrades.KEEP_MAIN, UBuy);
		check("mejoras: KEEP_MAIN va con el principal", EscorpUpgrades.isOn(info, EscorpUpgrades.KEEP_MAIN) && info.keepMainPlanet == pid);
		act(EscorpUpgrades.BUOY, UBuy);
		give();
		die(ground);
		check("mejoras: en el principal con su sauvegarde, el equipo se queda sin gastar bouee", rocks() == 5 && EscorpUpgrades.buoys(info) == 1 && containers() == 0);
		// 3) a bordo de la nave: nada, ni con KEEP_MAIN apagada
		act(EscorpUpgrades.KEEP_MAIN, UOff);
		die({ x : ground.x, y : ground.y, z : WorldData.SHIP_Z + 3.01 });
		check("mejoras: morir a bordo no cuesta nada (ni bouee)", rocks() == 5 && EscorpUpgrades.buoys(info) == 1 && containers() == 0);
		// 4) en el suelo sin sauvegarde: la bouee; sin bouees: el contenedor
		die(ground);
		check("mejoras: al morir se gasta una bouee y el equipo se queda", rocks() == 5 && EscorpUpgrades.buoys(info) == 0 && containers() == 0);
		die(ground);
		check("mejoras: sin bouees, el contenedor", rocks() == 0 && until(() -> containers() == 1));
		// 5) cambiar de planeta principal: KEEP_MAIN se pierde
		var pid2 = -1, pid3 = -1;
		for( s in d.systems ) for( p in s.planets ) if( p.id != pid && !p.gas ) {
			if( pid2 < 0 ) pid2 = p.id else if( pid3 < 0 ) pid3 = p.id;
		}
		u.client.send(CTakeoff);
		until(() -> us.instance == null);
		u.client.send(CLand("", pid2));
		until(() -> us.instance != null && us.instance.row.pid == pid2);
		var q = ++seq;
		u.client.send(CEcon(q, EMainPlanet, "", pid2));
		until(() -> u.has(m -> switch( m ) { case SInventory(ack, _): ack == q; default: false; }));
		check("mejoras: al cambiar de principal se pierde KEEP_MAIN", uni.main == pid2 && info.upgrades.indexOf(EscorpUpgrades.KEEP_MAIN) < 0
			&& info.keepMainPlanet == null && !EscorpUpgrades.has(info, EscorpUpgrades.KEEP_MAIN), uni.main + " " + info.upgrades);
		// 6) licencias del jugador: con 4 planetas (2 de verdad y 2 apuntados aqui) no hay otro; con un nivel, si
		server.db.begin();
		for( k in 0...2 ) server.db.putPlanet({ gkey : us.uid + ":" + (900000 + k), owner : us.uid, galaxy : us.uid, pid : 900000 + k, seed : 1,
			biome : "BIMoon", size : 1, gen : gen.Generator.VERSION, shipAt : "", access : "" });
		server.db.commit();
		u.client.send(CTakeoff);
		until(() -> us.instance == null);
		var lost = Lambda.count(u.msgs, m -> m.match(SPlanetLost(_)));
		u.client.send(CLand("", pid3));
		check("mejoras: sin licencia libre no se aterriza en otro planeta", until(() -> Lambda.count(u.msgs, m -> m.match(SPlanetLost(_))) > lost) && us.instance == null,
			"propios " + @:privateAccess server.worlds.ownedCount(us.uid) + " instancia " + (us.instance == null ? "-" : us.instance.key));
		// la hexalita se fue en el contenedor (es una carga): otra vez
		setHex(20000);
		act(EscorpUpgrades.LICENSES, UBuy);
		u.client.send(CLand("", pid3));
		check("mejoras: con una licencia mas, si", until(() -> us.instance != null && us.instance.row.pid == pid3) && Licenses.max(info) == Licenses.MAX + 1,
			"nivel " + EscorpUpgrades.level(info, EscorpUpgrades.LICENSES) + " hexalita " + hex() + " max " + Licenses.max(info) + " licencias " + info.uni.licenses
			+ " instancia " + (us.instance == null ? "-" : us.instance.key) + " perdidos " + Lambda.count(u.msgs, m -> m.match(SPlanetLost(_))));
		// 7) stockage: 20 casillas para quien tiene los 8 niveles; 20 para otro, no
		var st = StorageData.ensure(info);
		give();
		var nst : NetInv = { t : [for( s in st.t ) null], charges : [] };
		nst.t[19] = { k : rock, n : 5 };
		var ninv : NetInv = { t : [for( s in info.inv.t ) null], charges : [for( c in info.inv.charges ) { c : c.c, n : c.n }] };
		q = ++seq;
		u.client.send(CStorage(q, nst, ninv));
		until(() -> u.has(m -> switch( m ) { case SInventory(ack, _): ack == q; default: false; }));
		check("mejoras: stockage de 20 casillas con los 8 niveles", st.t.length == 20 && info.storage.t[19] != null && info.storage.t[19].n == 5 && rocks() == 0);
		var v = add(new TestClient("Vera", secret(82)));
		v.tcp(55089);
		until(() -> v.welcome != null);
		v.client.send(CNewGame(false));
		until(() -> v.has(m -> m.match(SRecord(_))) && lastInv(v) != null);
		var vs = @:privateAccess server.sessionById(v.id);
		vs.record.inv.t[0] = { k : rock, n : 5 };
		var vst : NetInv = { t : [for( k in 0...20 ) null], charges : [] };
		vst.t[19] = { k : rock, n : 5 };
		v.client.send(CStorage(1, vst, { t : [for( s in vs.record.inv.t ) null], charges : [] }));
		until(() -> v.has(m -> switch( m ) { case SInventory(ack, _): ack == 1; default: false; }));
		check("mejoras: 20 casillas sin los niveles: no", StorageData.ensure(vs.record).t.length == 4 && vs.record.inv.t[0] != null && vs.record.inv.t[0].n == 5);
		// 8) sin la opcion del servidor: llega a la partida, no se venden bouees ni sauvegardes y morir no gasta nada
		var dd = patchCount(u, "dropOnDeath");
		own.client.send(CAdmin(ADeathDrop, 0, "0"));
		check("mejoras: la opcion del servidor llega a cada jugador", until(() -> patchCount(u, "dropOnDeath") > dd) && info.dropOnDeath == false);
		setHex(20000);
		act(EscorpUpgrades.BUOY, UBuy);
		act(EscorpUpgrades.KEEP_MAIN, UBuy);
		check("mejoras: sin perder el equipo no se venden bouees ni sauvegardes", EscorpUpgrades.buoys(info) == 0 && !EscorpUpgrades.has(info, EscorpUpgrades.KEEP_MAIN)
			&& hex() == 20000);
		info.upgradeLevels.set(EscorpUpgrades.BUOY, 1);
		give();
		until(() -> us.instance.ready(), 30);
		var ground3 = dryPoint(us.instance.world);
		die(ground3);
		check("mejoras: sin la opcion, morir no gasta la bouee ni deja nada", rocks() == 5 && EscorpUpgrades.buoys(info) == 1 && containers() == 0);
		own.client.send(CAdmin(ADeathDrop, 0, "1"));
		server.stop();
		clients = [];
	}

	/** lo ultimo que el servidor le ha dicho a c de la sauvegarde compartida del planeta (SSharedKeep); null si nada */
	static function sharedKeepOf( c : TestClient ) : Null<Bool> {
		var r : Null<Bool> = null;
		for( m in c.msgs ) switch( m ) { case SSharedKeep(on): r = on; default: }
		return r;
	}

	/**
	 * La sauvegarde d'equipement del planeta principal vale para todos los que estan en el (ServerWorlds.sharedKeep,
	 * DeathDrops.GearSpot.shared): una invitada en el principal de otro jugador que la tiene encendida no deja nada al morir ni
	 * gasta su bouee, y el servidor se lo dice al llegar (SSharedKeep); el propietario la apaga: se lo dice, y la invitada gasta su
	 * bouee y despues deja el contenedor; encendida otra vez y con el propietario desconectado, vale lo de su partida (recien
	 * desconectado y ya guardada en la base); en otro planeta del propietario, no.
	 */
	static function sharedKeepTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55182);
		clients = [];
		// el primero es el propietario del servidor (gestionnaire); las pruebas van con los otros dos
		var own = add(new TestClient("Olga", secret(80)));
		own.tcp(55182);
		until(() -> own.welcome != null);
		var u = add(new TestClient("Uma", secret(81)));
		u.tcp(55182);
		until(() -> u.welcome != null);
		u.client.send(CNewGame(false));
		until(() -> u.has(m -> m.match(SRecord(_))) && lastInv(u) != null);
		var v = add(new TestClient("Vera", secret(82)));
		v.tcp(55182);
		until(() -> v.welcome != null);
		v.client.send(CNewGame(false));
		until(() -> v.has(m -> m.match(SRecord(_))) && lastInv(v) != null);
		var us = @:privateAccess server.sessionById(u.id), vs = @:privateAccess server.sessionById(v.id);
		var info = us.record, vinfo = vs.record;
		var seq = 0;
		// una accion de Uma sobre una mejora, como el boton de su pantalla; espera a que el servidor la haya hecho (su SInventory)
		function act( id : String, a : EscorpUpgrades.UpgradeAction ) {
			var q = ++seq;
			u.client.send(CEcon(q, EUpgrade, id, a));
			until(() -> u.has(m -> switch( m ) { case SInventory(ack, _): ack == q; default: false; }));
		}
		// Uma en su planeta principal (el primero en el que aterriza), con la sauvegarde comprada
		var pid = TutoSetup.PLANET;
		u.client.send(CLand("", pid));
		until(() -> us.instance != null && us.instance.ready(), 30);
		var inst = us.instance;
		var ground = dryPoint(inst.world);
		check("sauvegarde compartida: el primer planeta es el principal", info.uni.main == pid);
		info.inv.charges.push({ c : Type.enumIndex(Common.ChargeKind.CBonus), n : 1000 });
		act(EscorpUpgrades.KEEP_MAIN, UBuy);
		check("sauvegarde compartida: comprada y encendida", EscorpUpgrades.isOn(info, EscorpUpgrades.KEEP_MAIN));
		// Vera, invitada (exploradora), llega: el servidor le dice que alli no se pierde el equipo
		u.client.send(CInvite(pid, v.id));
		until(() -> v.notice("mp.invited"));
		v.client.send(CLand(server.db.pubOf(us.uid), pid));
		check("sauvegarde compartida: la invitada llega y lo sabe (SSharedKeep)", until(() -> vs.instance == inst && sharedKeepOf(v) == true)
			&& vs.rights & (RVisitor : Int) == 0, Std.string(sharedKeepOf(v)));
		var rock = Block.get(BRock).index;
		if( vinfo.upgradeLevels == null ) vinfo.upgradeLevels = new haxe.DynamicAccess<Int>();
		vinfo.upgradeLevels.set(EscorpUpgrades.BUOY, 1);
		// muertes de Vera: rocas en el inventario; cada CDeath termina con su SPatch "escorp"
		function give() {
			for( i in 0...vinfo.inv.t.length ) vinfo.inv.t[i] = null;
			vinfo.inv.t[0] = { k : rock, n : 5 };
			server.worlds.items.sendInv(vs);
		}
		function rocks() {
			var n = 0;
			for( s in vinfo.inv.t ) if( s != null && s.k == rock ) n += s.n;
			return n;
		}
		function die() {
			v.client.send(CState({ id : 0, x : ground.x, y : ground.y, z : ground.z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
			var n = patchCount(v, "escorp");
			v.client.send(CDeath(false));
			until(() -> patchCount(v, "escorp") > n);
		}
		function containers() return Lambda.count(inst.items.drops, d -> d.loot != null);
		give();
		die();
		check("sauvegarde compartida: la invitada se queda el equipo sin gastar su bouee", rocks() == 5 && EscorpUpgrades.buoys(vinfo) == 1 && containers() == 0);
		// el propietario la apaga: la invitada lo sabe y pierde como en cualquier otro planeta (su bouee, despues el contenedor)
		act(EscorpUpgrades.KEEP_MAIN, UOff);
		check("sauvegarde compartida: apagada, la invitada lo sabe", until(() -> sharedKeepOf(v) == false));
		die();
		check("sauvegarde compartida: apagada, la invitada gasta su bouee", rocks() == 5 && EscorpUpgrades.buoys(vinfo) == 0 && containers() == 0);
		die();
		check("sauvegarde compartida: apagada y sin bouee, el contenedor", rocks() == 0 && until(() -> containers() == 1));
		// encendida otra vez, con el propietario desconectado: recien desconectado (su partida aun por guardar) y ya en la base
		act(EscorpUpgrades.KEEP_MAIN, UOn);
		check("sauvegarde compartida: encendida otra vez, la invitada lo sabe", until(() -> sharedKeepOf(v) == true));
		u.client.close();
		until(() -> !Lambda.exists(server.playing(), p -> p.uid == us.uid));
		give();
		die();
		check("sauvegarde compartida: con el propietario recien desconectado, vale", rocks() == 5 && containers() == 1);
		server.worlds.commit();
		give();
		die();
		check("sauvegarde compartida: con su partida ya en la base, vale", rocks() == 5 && containers() == 1);
		check("sauvegarde compartida: la invitada sigue en el planeta", vs.instance == inst);
		// en el mismo planeta, si; en otro planeta de Uma que no es el principal o en una cometa suya, no
		var row : ServerDb.PlanetRow = Reflect.copy(inst.row);
		check("sauvegarde compartida: el principal, si", server.worlds.sharedKeep(row));
		row.pid = pid + 1;
		check("sauvegarde compartida: no en otro planeta del propietario", !server.worlds.sharedKeep(row));
		row.pid = pid;
		row.biome = CometRules.KINDS[0];
		check("sauvegarde compartida: ni en una cometa", !server.worlds.sharedKeep(row));
		server.stop();
		clients = [];
	}

	/** la nave del hangar como la guarda el juego (Hangar.shipBytes) a partir de las celdas del cobertizo (shedData) */
	static function hangarBytes( cells : Map<Int, Int> ) : haxe.io.Bytes {
		var SX = Hangar.SX, SY = Hangar.SY, SZ = Hangar.SZ, OX = @:privateAccess Hangar.OX;
		var data = haxe.io.Bytes.alloc(SX * SY * SZ * 2 + 3);
		data.set(0, SX);
		data.set(1, SY);
		data.set(2, SZ);
		var pos = 3;
		for( y in 0...SY )
			for( x in 0...SX )
				for( z in 0...SZ ) {
					var k = (((2 + x + OX) & Common.Const.MASK) << 16) | ((2 + y) << 8) | (1 + z);
					var id = cells.exists(k) ? ShipData.shipId(Block.all[cells.get(k)]) : 0;
					data.set(pos, id & 0xFF);
					data.set(pos + 1, id >> 8);
					pos += 2;
				}
		return haxe.zip.Compress.run(data, 9);
	}

	/**
	 * Hangar (ServerShip.saveShip): la nave que manda el cliente al salir solo vale si es valida y si el inventario no tiene mas
	 * de lo que daba la nave de antes menos la nueva; poner un bloque que no se tiene, inventar algo o una nave rota no pasan.
	 */
	static function hangarTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55094);
		clients = [];
		var g = add(new TestClient("Gus", secret(50)));
		g.tcp(55094);
		until(() -> g.welcome != null);
		g.client.send(CSetMode(false));
		g.client.send(CNewGame(false));
		until(() -> g.has(m -> m.match(SRecord(_))) && lastInv(g) != null);
		var gs = @:privateAccess server.sessionById(g.id);
		var cells = new Map<Int, Int>();
		for( c in Hangar.shedData(ShipData.current(gs.record)).cells ) cells.set((c.x << 16) | (c.y << 8) | c.z, c.id);
		var same = hangarBytes(cells);
		var inv0 = lastInv(g);
		g.client.send(CSaveShip(1, same, inv0));
		check("hangar: la misma nave y el mismo inventario valen", until(() -> g.has(m -> m.match(SInventory(1, _)))) && gs.record.shipData != null && !g.has(m -> m.match(SPatch("ship", _))));
		// un bloque de casco de mas en una celda libre de la zona que deje la nave valida
		var hull = Block.get(BShipHull);
		var added = -1;
		for( z in 1...Hangar.SZ + 1 ) for( y in 2...Hangar.SY + 2 ) for( x in 2...Hangar.SX + 2 ) {
			if( added >= 0 ) break;
			var k = (((x + @:privateAccess Hangar.OX) & Common.Const.MASK) << 16) | (y << 8) | z;
			if( cells.exists(k) ) continue;
			cells.set(k, hull.index);
			if( Hangar.serverCheck(hangarBytes(cells), NetZip.inflate) == null ) added = k else cells.remove(k);
		}
		check("hangar: hay sitio para un bloque de casco", added >= 0);
		var bigger = hangarBytes(cells);
		g.client.send(CSaveShip(2, bigger, inv0));
		check("hangar: poner un bloque que no se tiene no pasa", until(() -> g.has(m -> m.match(SPatch("ship", _)))) && gs.record.shipData == haxe.crypto.Base64.encode(same));
		server.worlds.items.devGive(gs, hull, 1);
		until(() -> count(lastInv(g), hull.index) == 1);
		var withHull = lastInv(g);
		var spent : NetInv = { t : [for( s in withHull.t ) s == null || s.k == hull.index ? null : { k : s.k, n : s.n }], charges : withHull.charges };
		g.client.send(CSaveShip(3, bigger, spent));
		check("hangar: con el bloque en el inventario, se gasta y la nave vale", until(() -> g.has(m -> m.match(SInventory(3, _))))
			&& gs.record.shipData == haxe.crypto.Base64.encode(bigger) && count(lastInv(g), hull.index) == 0 && gs.ship == null);
		var cheat : NetInv = { t : [for( s in spent.t ) s], charges : spent.charges };
		for( i in 0...cheat.t.length ) if( cheat.t[i] == null ) { cheat.t[i] = { k : Block.get(BChest).index, n : 3 }; break; }
		g.client.send(CSaveShip(4, bigger, cheat));
		check("hangar: el inventario no puede inventar nada", until(() -> g.has(m -> m.match(SInventory(4, _)))) && count(lastInv(g), Block.get(BChest).index) == 0);
		cells.remove(added);
		var back : NetInv = { t : [for( s in spent.t ) s], charges : spent.charges };
		var drop = hull.getDrop();
		for( i in 0...back.t.length ) if( back.t[i] == null ) { back.t[i] = { k : drop.b.index, n : drop.count }; break; }
		g.client.send(CSaveShip(5, hangarBytes(cells), back));
		check("hangar: quitar un bloque lo devuelve", until(() -> g.has(m -> m.match(SInventory(5, _)))) && count(lastInv(g), drop.b.index) == drop.count
			&& gs.record.shipData == haxe.crypto.Base64.encode(hangarBytes(cells)));
		// la nave del servidor (en la partida y en SPatch "ship") pasa tal cual por lo que comprueba el cliente (NetSanitize)
		var shipPatch : String = null;
		for( m in g.msgs ) switch( m ) { case SPatch("ship", j): shipPatch = haxe.Json.parse(j); default: }
		check("hangar: la nave del servidor pasa tal cual por el cliente (NetSanitize)", NetSanitize.netShipData(gs.record.shipData) == gs.record.shipData
			&& shipPatch != null && NetSanitize.netShipData(shipPatch) == shipPatch);
		g.client.send(CSaveShip(6, haxe.zip.Compress.run(haxe.io.Bytes.alloc(Hangar.SX * Hangar.SY * Hangar.SZ * 2 + 3), 9), back));
		check("hangar: una nave que no vale no pasa", until(() -> g.has(m -> m.match(SInventory(6, _)))) && gs.record.shipData == haxe.crypto.Base64.encode(hangarBytes(cells)));
		// cambio del port: hacen falta las 2x2 losas de ensamblaje; con una sola (las otras 3 cambiadas por casco) la nave no vale
		// para el servidor aunque el inventario cuadre (3 cascos gastados, 3 losas devueltas)
		var slab = Block.get(BCrafter);
		var slabs = [for( k => id in cells ) if( id == slab.index ) k];
		var oneSlab = [for( k => id in cells ) k => id];
		for( k in slabs.slice(1) ) oneSlab.set(k, hull.index);
		check("hangar: una sola losa de ensamblaje no vale (need_craft)", slabs.length == 4
			&& Hangar.serverCheck(hangarBytes(oneSlab), NetZip.inflate) == "invalid (need_craft)");
		// mas losas: valen si se tocan con las demas por un lado y tienen 2 bloques vacios encima (la nave de serie: casco en x0+2,
		// y0+1 con aire encima; en x0+1, y0-1 con la pared encima; x0+2, y0-1 solo toca el cuadrado por una esquina)
		var x0 = 255, y0 = 255, z0 = slabs[0] & 0xFF;
		for( k in slabs ) {
			if( k >> 16 < x0 ) x0 = k >> 16;
			if( (k >> 8) & 0xFF < y0 ) y0 = (k >> 8) & 0xFF;
		}
		function withSlab( x : Int, y : Int ) {
			var k = (x << 16) | (y << 8) | z0;
			if( cells.get(k) != hull.index ) return "no es casco";
			var m = [for( k => id in cells ) k => id];
			m.set(k, slab.index);
			return Hangar.serverCheck(hangarBytes(m), NetZip.inflate);
		}
		check("hangar: una 5a losa pegada al cuadrado con aire encima vale", withSlab(x0 + 2, y0 + 1) == null);
		check("hangar: una 5a losa sin 2 bloques vacios encima no vale (access_craft)", withSlab(x0 + 1, y0 - 1) == "invalid (access_craft)");
		check("hangar: una losa aislada no vale (craft_isolated)", withSlab(x0 + 2, y0 - 1) == "invalid (craft_isolated)");
		// una nave guardada antes de la regla sigue volando igual: la velocidad (tiempo en las cometas) no depende de las losas
		check("hangar: una nave de antes con una sola losa conserva su velocidad", Hangar.speedOf(hangarBytes(oneSlab)) > 0
			&& Hangar.speedOf(hangarBytes(oneSlab)) == Hangar.speedOf(hangarBytes(cells)));
		var h0 = count(lastInv(g), hull.index);
		server.worlds.items.devGive(gs, hull, 3);
		until(() -> count(lastInv(g), hull.index) == h0 + 3);
		var inv3 = lastInv(g);
		var swapped : NetInv = { t : [for( s in inv3.t ) s == null ? null : { k : s.k, n : s.n }], charges : inv3.charges };
		var spend = 3;
		for( i in 0...swapped.t.length ) {
			var s = swapped.t[i];
			if( s == null || s.k != hull.index || spend == 0 ) continue;
			var n = s.n < spend ? s.n : spend;
			spend -= n;
			if( s.n == n ) swapped.t[i] = null else s.n -= n;
		}
		var slabDrop = slab.getDrop();
		for( i in 0...swapped.t.length ) if( swapped.t[i] == null ) { swapped.t[i] = { k : slabDrop.b.index, n : slabDrop.count * 3 }; break; }
		g.client.send(CSaveShip(7, hangarBytes(oneSlab), swapped));
		check("hangar: el servidor no guarda una nave con una sola losa", until(() -> g.has(m -> m.match(SInventory(7, _))))
			&& gs.record.shipData == haxe.crypto.Base64.encode(hangarBytes(cells)) && count(lastInv(g), hull.index) == h0 + 3
			&& sys.io.File.getContent(dir + "/serveur.log").indexOf("invalid (need_craft)") >= 0);
		// escaleras: una escalera girada (BFStair 1 a 3) se pone gastando la escalera de la paleta, que es la que esta en el
		// inventario (Block.getMain, como ServerItems.placesFrom), y al quitarla vuelve esa misma
		var stair = Block.get(BShipHullStairs), turned = Block.get(BShipHullStairsTurn1);
		var stairAt = -1;
		for( z in 1...Hangar.SZ + 1 ) for( y in 2...Hangar.SY + 2 ) for( x in 2...Hangar.SX + 2 ) {
			if( stairAt >= 0 ) break;
			var k = (((x + @:privateAccess Hangar.OX) & Common.Const.MASK) << 16) | (y << 8) | z;
			if( cells.exists(k) ) continue;
			cells.set(k, turned.index);
			if( Hangar.serverCheck(hangarBytes(cells), NetZip.inflate) == null ) stairAt = k else cells.remove(k);
		}
		check("hangar: hay sitio para una escalera girada", stairAt >= 0);
		var s0 = count(lastInv(g), stair.index);
		server.worlds.items.devGive(gs, stair, 1);
		until(() -> count(lastInv(g), stair.index) == s0 + 1);
		var withStair = lastInv(g);
		var stairSpent : NetInv = { t : [for( s in withStair.t ) s == null ? null : { k : s.k, n : s.n }], charges : withStair.charges };
		for( i in 0...stairSpent.t.length ) {
			var s = stairSpent.t[i];
			if( s == null || s.k != stair.index ) continue;
			if( s.n == 1 ) stairSpent.t[i] = null else s.n--;
			break;
		}
		g.client.send(CSaveShip(8, hangarBytes(cells), stairSpent));
		check("hangar: una escalera girada gasta la escalera del inventario y la nave vale", until(() -> g.has(m -> m.match(SInventory(8, _))))
			&& gs.record.shipData == haxe.crypto.Base64.encode(hangarBytes(cells)) && count(lastInv(g), stair.index) == s0,
			sys.io.File.getContent(dir + "/serveur.log").split("\n").filter(l -> l.indexOf("counts (") >= 0).pop());
		cells.remove(stairAt);
		var stairBack : NetInv = { t : [for( s in stairSpent.t ) s == null ? null : { k : s.k, n : s.n }], charges : stairSpent.charges };
		var sd = turned.getDrop();
		for( i in 0...stairBack.t.length ) if( stairBack.t[i] == null ) { stairBack.t[i] = { k : sd.b.index, n : sd.count }; break; }
		g.client.send(CSaveShip(9, hangarBytes(cells), stairBack));
		check("hangar: quitar una escalera girada devuelve la escalera de la paleta", until(() -> g.has(m -> m.match(SInventory(9, _))))
			&& sd.b == stair && gs.record.shipData == haxe.crypto.Base64.encode(hangarBytes(cells)) && count(lastInv(g), stair.index) == s0 + 1);
		server.stop();
	}

	/** el ultimo SChest de (x, y, z) que le ha llegado a c: version y contenido (null: ninguno) */
	/** una celda libre del hangar (clave de cells) donde b deja la nave valida, ya puesta en cells; -1 si no hay */
	static function shipCellFor( cells : Map<Int, Int>, b : Block ) : Int {
		for( z in 1...Hangar.SZ + 1 ) for( y in 2...Hangar.SY + 2 ) for( x in 2...Hangar.SX + 2 ) {
			var k = (((x + @:privateAccess Hangar.OX) & Common.Const.MASK) << 16) | (y << 8) | z;
			if( cells.exists(k) ) continue;
			cells.set(k, b.index);
			if( Hangar.serverCheck(hangarBytes(cells), NetZip.inflate) == null ) return k;
			cells.remove(k);
		}
		return -1;
	}

	static function chestAt( c : TestClient, x : Int, y : Int, z : Int ) : { ver : Int, t : Array<Null<{ k : Int, n : Int }>> } {
		var r : { ver : Int, t : Array<Null<{ k : Int, n : Int }>> } = null;
		for( m in c.msgs ) switch( m ) { case SChest(cx, cy, cz, v, t, _) if( cx == x && cy == y && cz == z ): r = { ver : v, t : t }; default: }
		return r;
	}

	/** el inventario de c con n de b en la primera casilla libre (o sin ninguno de b si n = 0) */
	static function invWith( i : NetInv, b : Block, n : Int ) : NetInv {
		var t = [for( s in i.t ) s == null || (n == 0 && s.k == b.index) ? null : { k : s.k, n : s.n }];
		if( n > 0 ) for( k in 0...t.length ) if( t[k] == null ) { t[k] = { k : b.index, n : n }; break; }
		return { t : t, charges : i.charges };
	}

	/**
	 * Cantinas de la nave (ShipChests): un solo contenido, el de a bordo, que manda. Al entrar en el hangar el servidor manda las
	 * que tiene (SPatch "chests"), no la copia que el cliente recibio al entrar en el servidor; una nave del hangar que pierde una
	 * cantina con algo dentro no pasa (vacia si, y se borra); en la nave nodriza la cantina de la nave aparcada es la del servidor
	 * (CChestOpen con las coordenadas de la nave) y el mismo cambio repetido no saca nada dos veces. Migracion: lo que una version
	 * de antes dejo en una cantina sin su bloque vuelve al entrar como regalos de la ESCorp (todo, una sola vez, y se recoge); con
	 * la lista de regalos llena se queda donde estaba.
	 */
	static function shipChestsTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55110);
		clients = [];
		var iv = add(new TestClient("Ivo", secret(150)));
		iv.tcp(55110);
		until(() -> iv.welcome != null);
		iv.client.send(CSetMode(false));
		iv.client.send(CNewGame(false));
		until(() -> iv.has(m -> m.match(SRecord(_))) && lastInv(iv) != null);
		var is = @:privateAccess server.sessionById(iv.id);
		var uid = is.uid;
		var chest = Block.get(BChest), rock = Block.get(BRock), iron = Block.get(BIron);
		var full = rock.index + "x20,-,-,-";
		// una cantina en una celda libre de la zona que deje la nave valida, con la del inventario
		var cells = new Map<Int, Int>();
		for( c in Hangar.shedData(ShipData.current(is.record)).cells ) cells.set((c.x << 16) | (c.y << 8) | c.z, c.id);
		var at = shipCellFor(cells, chest);
		check("cantinas: hay sitio para una cantina en la nave", at >= 0);
		var withChest = hangarBytes(cells);
		server.worlds.items.devGive(is, chest, 1);
		until(() -> count(lastInv(iv), chest.index) == 1);
		iv.client.send(CSaveShip(1, withChest, invWith(lastInv(iv), chest, 0)));
		check("cantinas: la nave con su cantina vale", until(() -> iv.has(m -> m.match(SInventory(1, _)))) && is.record.shipData == haxe.crypto.Base64.encode(withChest));
		// su clave: la celda en vuelo que le da el hangar (Hangar.flightCell, GameView.chestKey) es la del plano (ShipData, ServerShip)
		var f = Hangar.flightCell(at >> 16, (at >> 8) & 0xFF, at & 0xFF, withChest);
		var key = ShipChests.key(f.x, f.y, f.z);
		var sz = f.z + WorldData.SHIP_Z;
		check("cantinas: la celda del hangar es la de la nave en vuelo", ShipChests.containers(ShipData.load(withChest)).exists(key), key);
		// a bordo: 20 piedras a la cantina
		server.worlds.items.devGive(is, rock, 20);
		until(() -> count(lastInv(iv), rock.index) == 20);
		iv.client.send(CChestOpen(f.x, f.y, sz));
		check("cantinas: a bordo se abre la del servidor, vacia", until(() -> chestAt(iv, f.x, f.y, sz) != null) && slotsText(chestAt(iv, f.x, f.y, sz).t) == "-,-,-,-");
		var c0 = chestAt(iv, f.x, f.y, sz);
		iv.client.send(CChestMove(f.x, f.y, sz, c0.ver, [{ k : rock.index, n : 20 }, null, null, null], invWith(lastInv(iv), rock, 0)));
		check("cantinas: a bordo, las piedras a la cantina", until(() -> count(lastInv(iv), rock.index) == 0 && chestAt(iv, f.x, f.y, sz).ver > c0.ver)
			&& slotsText(ShipChests.find(is.record.chests, key)) == full);
		iv.client.send(CChestClose);
		// la partida que el cliente recibio al entrar no tiene la cantina (la copia que abrian el hangar y la nodriza)
		var stale : SaveData.SaveInfo = null;
		for( m in iv.msgs ) switch( m ) { case SRecord(d): stale = SaveData.parse(haxe.Json.parse(NetZip.unpackString(d, 64 << 20)), "x"); default: }
		check("cantinas: la copia del cliente no tiene las piedras", stale != null && ShipChests.find(stale.chests, key) == null);
		// el hangar: el servidor manda sus cantinas, con las piedras
		iv.client.send(CWhere(WHangar));
		var patch : Array<Dynamic> = null;
		check("cantinas: al entrar en el hangar llegan las del servidor", until(() -> {
			for( m in iv.msgs ) switch( m ) { case SPatch("chests", j): patch = haxe.Json.parse(j); default: }
			patch != null;
		}));
		var pt : Dynamic = patch == null ? null : Lambda.find(patch, c -> c.key == key);
		check("cantinas: con las piedras de a bordo", pt != null && pt.t[0] != null && pt.t[0].k == rock.index && pt.t[0].n == 20, Std.string(patch));
		// quitar en el hangar la cantina llena: la nave no pasa y nada cambia
		cells.remove(at);
		var noChest = hangarBytes(cells);
		var cd = chest.getDrop();
		iv.client.send(CSaveShip(2, noChest, invWith(lastInv(iv), cd.b, cd.count)));
		check("cantinas: una nave del hangar sin la cantina llena no pasa", until(() -> iv.has(m -> m.match(SInventory(2, _))))
			&& iv.has(m -> m.match(SPatch("ship", _))) && is.record.shipData == haxe.crypto.Base64.encode(withChest)
			&& slotsText(ShipChests.find(is.record.chests, key)) == full && count(lastInv(iv), chest.index) == 0
			&& sys.io.File.getContent(dir + "/serveur.log").indexOf("a canteen with something inside is gone") >= 0);
		// la nave nodriza: la cantina de la nave aparcada es la de a bordo; sacar las piedras pasa una vez
		iv.client.send(CWhere(WMother));
		var n0 = Lambda.count(iv.msgs, m -> m.match(SChest(_, _, _, _, _, _)));
		iv.client.send(CChestOpen(f.x, f.y, sz));
		check("cantinas: en la nodriza se abre la de a bordo, con las piedras", until(() -> Lambda.count(iv.msgs, m -> m.match(SChest(_, _, _, _, _, _))) > n0)
			&& slotsText(chestAt(iv, f.x, f.y, sz).t) == full);
		var move = CChestMove(f.x, f.y, sz, chestAt(iv, f.x, f.y, sz).ver, [null, null, null, null], invWith(lastInv(iv), rock, 20));
		iv.client.send(move);
		check("cantinas: en la nodriza las piedras salen de la cantina de a bordo", until(() -> count(lastInv(iv), rock.index) == 20)
			&& ShipChests.isEmpty(ShipChests.find(is.record.chests, key)));
		iv.client.send(move);
		until(() -> false, 0.3);
		var rocks = ServerItems.totals(is.record.inv.t, null, ServerItems.totals(ShipChests.find(is.record.chests, key), null)).get(rock.index);
		check("cantinas: el mismo cambio repetido no saca nada dos veces", count(lastInv(iv), rock.index) == 20 && rocks == 20, "" + rocks);
		iv.client.send(CChestClose);
		// el hangar con un cliente trucado: alli las cantinas no se abren, pero sus mensajes llegan igual al servidor. La nave nueva
		// solo puede llevar lo que el jugador tenia (en el inventario o en una cantina) y lo gasta una vez: nada sale dos veces
		iv.client.send(CWhere(WHangar));
		var total = () -> ServerItems.totals(is.record.inv.t, null, ServerItems.totals(ShipChests.find(is.record.chests, key), null)).get(rock.index);
		var ver = () -> chestAt(iv, f.x, f.y, sz).ver;
		var v0 = ver();
		iv.client.send(CChestOpen(f.x, f.y, sz));
		iv.client.send(CChestMove(f.x, f.y, sz, v0, [{ k : rock.index, n : 20 }, null, null, null], invWith(lastInv(iv), rock, 0)));
		until(() -> ver() > v0 && count(lastInv(iv), rock.index) == 0);
		// las piedras en la cantina y tambien en el inventario de la nave del hangar: no pasa
		iv.client.send(CSaveShip(20, withChest, invWith(lastInv(iv), rock, 20)));
		check("cantinas: trucado, lo guardado en una cantina no sigue en el inventario del hangar", until(() -> iv.has(m -> m.match(SInventory(20, _))))
			&& is.record.shipData == haxe.crypto.Base64.encode(withChest) && count(is.record.inv, rock.index) == 0 && total() == 20);
		// una piedra sacada de la cantina (por el servidor) y puesta en la nave: vale, se gasta
		var rc = [for( k => v in cells ) k => v];
		rc.set(at, chest.index);
		var rat = shipCellFor(rc, rock);
		var withRock = hangarBytes(rc);
		var v1 = ver();
		iv.client.send(CChestMove(f.x, f.y, sz, v1, [{ k : rock.index, n : 19 }, null, null, null], invWith(lastInv(iv), rock, 1)));
		until(() -> ver() > v1 && count(lastInv(iv), rock.index) == 1);
		iv.client.send(CSaveShip(21, withRock, invWith(lastInv(iv), rock, 0)));
		check("cantinas: trucado, una piedra de la cantina puesta en la nave se gasta", rat >= 0 && until(() -> iv.has(m -> m.match(SInventory(21, _))))
			&& is.record.shipData == haxe.crypto.Base64.encode(withRock) && count(is.record.inv, rock.index) == 0 && total() == 19);
		// otra piedra mas en la nave, sin tenerla (la de la cantina ya se gasto): no pasa
		var rc2 = [for( k => v in rc ) k => v];
		var rat2 = shipCellFor(rc2, rock);
		iv.client.send(CSaveShip(22, hangarBytes(rc2), invWith(lastInv(iv), rock, 0)));
		check("cantinas: trucado, la misma piedra no se pone dos veces", rat2 >= 0 && until(() -> iv.has(m -> m.match(SInventory(22, _))))
			&& is.record.shipData == haxe.crypto.Base64.encode(withRock) && total() == 19);
		// como antes: las 19 al inventario y la nave con su cantina (la piedra de la nave vuelve). La nave guardada se rehizo: la
		// cantina se vuelve a abrir
		var n2 = Lambda.count(iv.msgs, m -> m.match(SChest(_, _, _, _, _, _)));
		iv.client.send(CChestOpen(f.x, f.y, sz));
		until(() -> Lambda.count(iv.msgs, m -> m.match(SChest(_, _, _, _, _, _))) > n2);
		var n3 = n2 + 1;
		iv.client.send(CChestMove(f.x, f.y, sz, ver(), [null, null, null, null], invWith(lastInv(iv), rock, 19)));
		until(() -> Lambda.count(iv.msgs, m -> m.match(SChest(_, _, _, _, _, _))) > n3 && count(lastInv(iv), rock.index) == 19);
		iv.client.send(CChestClose);
		iv.client.send(CSaveShip(23, withChest, invWith(invWith(lastInv(iv), rock, 0), rock, 20)));
		check("cantinas: trucado, quitar la piedra de la nave la devuelve, 20 en total", until(() -> iv.has(m -> m.match(SInventory(23, _))))
			&& is.record.shipData == haxe.crypto.Base64.encode(withChest) && count(is.record.inv, rock.index) == 20 && total() == 20
			&& ShipChests.isEmpty(ShipChests.find(is.record.chests, key)));
		iv.client.send(CWhere(WMother));
		// vacia, se quita en el hangar y se borra
		iv.client.send(CWhere(WHangar));
		iv.client.send(CSaveShip(3, noChest, invWith(lastInv(iv), cd.b, cd.count)));
		check("cantinas: vacia, se quita en el hangar y se borra", until(() -> iv.has(m -> m.match(SInventory(3, _))))
			&& is.record.shipData == haxe.crypto.Base64.encode(noChest) && ShipChests.find(is.record.chests, key) == null && count(lastInv(iv), chest.index) == 1);
		iv.client.send(CWhere(WNone));
		// una cantina puesta a bordo en la zona del sintetizador: no es del plano (el hangar no la tiene) y una nave nueva la quita
		// (shipEdits = []). Con algo dentro, una nave nueva no pasa; vacia, si
		var ship = server.worlds.shipOf(is);
		var cz = ship.crafts[0];
		server.worlds.items.devGive(is, chest, 2);
		until(() -> count(lastInv(iv), chest.index) == 3);
		var li = lastInv(iv), cslot = -1;
		for( i in 0...li.t.length ) if( li.t[i] != null && li.t[i].k == chest.index ) cslot = i + 1;
		var here = ship.world.block(cz.x, cz.y, cz.z);
		iv.client.send(CShipSet(10, cz.x, cz.y, cz.z, here == null ? 0 : here.index, chest.index, cslot));
		check("cantinas: una cantina en la zona del sintetizador", until(() -> iv.has(m -> m.match(SSetResult(10, true, _)))) && ship.world.block(cz.x, cz.y, cz.z) == chest);
		var skey = ShipChests.key(cz.x, cz.y, cz.z), ssz = cz.z + WorldData.SHIP_Z;
		iv.client.send(CChestOpen(cz.x, cz.y, ssz));
		until(() -> chestAt(iv, cz.x, cz.y, ssz) != null && count(lastInv(iv), chest.index) == 2);
		iv.client.send(CChestMove(cz.x, cz.y, ssz, chestAt(iv, cz.x, cz.y, ssz).ver, [null, { k : rock.index, n : 20 }, null, null], invWith(lastInv(iv), rock, 0)));
		check("cantinas: las piedras a la cantina del sintetizador", until(() -> count(lastInv(iv), rock.index) == 0) && slotsText(ShipChests.find(is.record.chests, skey)) == "-," + rock.index + "x20,-,-");
		iv.client.send(CChestClose);
		iv.client.send(CWhere(WHangar));
		check("cantinas: al entrar en el hangar, la del sintetizador con las piedras", until(() -> {
			var l : Array<Dynamic> = null;
			for( m in iv.msgs ) switch( m ) { case SPatch("chests", j): l = haxe.Json.parse(j); default: }
			l != null && Lambda.exists(l, c -> c.key == skey && c.t[1] != null && c.t[1].n == 20);
		}));
		// una nave nueva (la de antes con su cantina del plano, gastando una del inventario) quitaria la del sintetizador llena
		var withC = invWith(lastInv(iv), chest, 0);
		for( i in 0...withC.t.length ) if( withC.t[i] == null ) { withC.t[i] = { k : chest.index, n : 1 }; break; }
		iv.client.send(CSaveShip(11, withChest, withC));
		check("cantinas: con la del sintetizador llena, una nave nueva no pasa", until(() -> iv.has(m -> m.match(SInventory(11, _))))
			&& is.record.shipData == haxe.crypto.Base64.encode(noChest) && slotsText(ShipChests.find(is.record.chests, skey)) == "-," + rock.index + "x20,-,-"
			&& ship.world.block(cz.x, cz.y, cz.z) == chest);
		iv.client.send(CWhere(WNone));
		iv.client.send(CChestOpen(cz.x, cz.y, ssz));
		var n1 = Lambda.count(iv.msgs, m -> m.match(SChest(_, _, _, _, _, _)));
		until(() -> Lambda.count(iv.msgs, m -> m.match(SChest(_, _, _, _, _, _))) >= n1);
		iv.client.send(CChestMove(cz.x, cz.y, ssz, chestAt(iv, cz.x, cz.y, ssz).ver, [null, null, null, null], invWith(lastInv(iv), rock, 20)));
		until(() -> count(lastInv(iv), rock.index) == 20);
		iv.client.send(CChestClose);
		iv.client.send(CWhere(WHangar));
		withC = invWith(lastInv(iv), chest, 0);
		for( i in 0...withC.t.length ) if( withC.t[i] == null ) { withC.t[i] = { k : chest.index, n : 1 }; break; }
		iv.client.send(CSaveShip(12, withChest, withC));
		check("cantinas: vacia, la nave nueva pasa y la del sintetizador se borra", until(() -> iv.has(m -> m.match(SInventory(12, _))))
			&& is.record.shipData == haxe.crypto.Base64.encode(withChest) && ShipChests.find(is.record.chests, skey) == null);
		iv.client.send(CWhere(WNone));
		// otra en la zona del sintetizador, con hierro: no es una perdida (sigue a bordo) y al volver a entrar no pasa a regalo
		ship = server.worlds.shipOf(is);
		cz = ship.crafts[0];
		li = lastInv(iv);
		for( i in 0...li.t.length ) if( li.t[i] != null && li.t[i].k == chest.index ) cslot = i + 1;
		here = ship.world.block(cz.x, cz.y, cz.z);
		iv.client.send(CShipSet(13, cz.x, cz.y, cz.z, here == null ? 0 : here.index, chest.index, cslot));
		until(() -> iv.has(m -> m.match(SSetResult(13, true, _))));
		check("cantinas: otra en la zona del sintetizador", ship.world.block(cz.x, cz.y, cz.z) == chest && ShipChests.find(is.record.chests, skey) == null);
		is.record.chests.push({ key : skey, t : [{ k : iron.index, n : 9 }, null, null, null] });
		// migracion: una version de antes dejo dos cantinas de la nave sin su bloque, una de 4 casillas y otra de 6 (dos regalos), y una vacia
		var lostA : Array<Null<{ k : Int, n : Int }>> = [{ k : iron.index, n : 7 }, null, { k : rock.index, n : 5 }, { k : chest.index, n : 1 }];
		var lostB : Array<Null<{ k : Int, n : Int }>> = [for( i in 0...6 ) { k : rock.index, n : 10 + i }];
		var keyA = ShipChests.key(3, 3, 3), keyB = ShipChests.key(1, 1, 1), keyC = ShipChests.key(2, 2, 2);
		is.record.chests.push({ key : keyA, t : lostA });
		is.record.chests.push({ key : keyB, t : lostB });
		is.record.chests.push({ key : keyC, t : [null, null, null, null] });
		server.worlds.markRecord(is);
		var lostTotals = ServerItems.totals(lostA, null, ServerItems.totals(lostB, null));
		server.stop();
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55111);
		clients = [];
		var iv2 = add(new TestClient("Ivo", secret(150)));
		iv2.tcp(55111);
		check("cantinas: Ivo vuelve", until(() -> iv2.welcome != null && iv2.has(m -> m.match(SRecord(_)))), iv2.lastEvent());
		var gl : Array<NetGift> = null;
		check("cantinas: lo que quedo sin cantina le espera, 3 regalos de la ESCorp", until(() -> (gl = lastGifts(iv2)) != null) && gl.length == 3
			&& Lambda.foreach(gl, g -> g.from == "ESCorp"), Std.string(gl));
		var giftTotals = new Map<Int, Int>();
		if( gl != null ) for( g in gl ) giftTotals = ServerItems.totals(g.items, null, giftTotals);
		check("cantinas: todo vuelve, ni mas ni menos", ServerItems.sameTotals(giftTotals, lostTotals));
		var is2 = @:privateAccess server.sessionById(iv2.id);
		var saved = SaveData.parse(haxe.Json.parse(server.db.getPlayer(uid).record), uid);
		check("cantinas: la del sintetizador, a bordo, sigue con su hierro", slotsText(ShipChests.find(is2.record.chests, skey)) == iron.index + "x9,-,-,-");
		check("cantinas: ya no estan en la partida (memoria y base), la vacia tampoco", ShipChests.find(is2.record.chests, keyA) == null
			&& ShipChests.find(is2.record.chests, keyB) == null && ShipChests.find(is2.record.chests, keyC) == null
			&& ShipChests.find(saved.chests, keyA) == null && ShipChests.find(saved.chests, keyB) == null);
		check("cantinas: recogido, el regalo pasa al inventario", newNotice(iv2, "gift.got", () -> iv2.client.send(CGiftClaim(gl[0].id)))
			&& until(() -> count(lastInv(iv2), iron.index) == 7));
		// otra vez dentro: nada sale dos veces
		server.stop();
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55112);
		clients = [];
		var iv3 = add(new TestClient("Ivo", secret(150)));
		iv3.tcp(55112);
		var gl3 : Array<NetGift> = null;
		check("cantinas: al volver, los 2 regalos que quedan y nada mas", until(() -> (gl3 = lastGifts(iv3)) != null) && gl3.length == 2, Std.string(gl3));
		// con la lista de regalos llena lo perdido espera en la partida (nada se pierde)
		var is3 = @:privateAccess server.sessionById(iv3.id);
		var box = server.gifts.load(uid);
		while( box.l.length < Msg.GIFTS_MAX ) box.l.push({ id : box.next++, from : ServerGifts.ESCORP, name : "ESCorp", t : 0., items : [{ k : rock.index, n : 1 }, null, null, null] });
		server.db.setMeta(ServerGifts.KEY + uid, haxe.Json.stringify(box));
		is3.record.chests.push({ key : keyB, t : lostB });
		server.gifts.recoverShipChests(is3);
		check("cantinas: lista llena, la cantina perdida se queda donde estaba", slotsText(ShipChests.find(is3.record.chests, keyB)) == slotsText(lostB)
			&& server.gifts.load(uid).l.length == Msg.GIFTS_MAX);
		server.stop();
		clients = [];
	}

	/**
	 * Cometas en el servidor: solo se aterriza en la que el servidor dice que hay (con su hora), es de ese jugador y de nadie mas,
	 * acabado su tiempo no se rompe nada y al despegar se borra y ya no se vuelve.
	 */
	static function cometTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55093);
		clients = [];
		var h = add(new TestClient("Hal", secret(60)));
		h.tcp(55093);
		until(() -> h.welcome != null);
		h.client.send(CSetMode(false));
		h.client.send(CNewGame(false));
		until(() -> h.has(m -> m.match(SRecord(_))) && lastInv(h) != null);
		var hs = @:privateAccess server.sessionById(h.id);
		var uni = hs.record.uni;
		var d = ExpData.ExpOffline.make(uni.seed, uni.start, null, null, null, uni.gone);
		var sys = d.systems[0].id;
		Comets.devForce = -1;
		var none = true;
		for( q in d.systems ) if( Comets.of(uni, q) != null ) none = false;
		if( none ) {
			h.client.send(CLand("", Comets.idOf(sys)));
			check("cometa: sin cometa ahora no se aterriza", until(() -> h.has(m -> m.match(SPlanetLost(_)))));
		}
		Comets.devForce = sys;
		h.client.send(CLand("", Comets.idOf(sys)));
		check("cometa: con la cometa del servidor se aterriza", until(() -> h.has(m -> m.match(SPlanetData(_, _, _, _, _, _, _, _, _, _)))) && hs.record.comet != null
			&& CometRules.isComet(hs.instance.row.biome));
		var inst = hs.instance;
		until(() -> inst.ready(), 30);
		var w = inst.world;
		var sp = w.spawnPoint();
		h.client.send(CState({ id : 0, x : sp.x, y : sp.y, z : sp.z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		until(() -> false, 0.2);
		var bx = Std.int(sp.x), by = Std.int(sp.y), bz = Std.int(sp.z) - 1;
		h.client.send(CBreak(1, bx, by, bz, w.block(bx, by, bz).index));
		check("cometa: se rompe con tiempo", until(() -> h.has(m -> m.match(SSetResult(1, true, _)))));
		// las 3 capas de roca madre de abajo son del terreno: la de z = 1 no la rompe ni un operador en creativo; la puesta encima,
		// si (PortRules.operatorBreaks)
		var bed = Block.get(BBedrock), cy = (by + 1) % w.size;
		h.client.send(CSetMode(true));
		until(() -> hs.creative);
		h.client.send(CState({ id : 0, x : bx + 0.5, y : cy + 0.5, z : 2., yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		until(() -> false, 0.2);
		w.setBlock(bx, cy, 3, bed);
		h.client.send(CBreak(10, bx, cy, 1, bed.index));
		h.client.send(CBreak(11, bx, cy, 3, bed.index));
		check("cometa: su roca madre (z = 1) no la rompe un operador en creativo, la puesta (z = 3) si",
			until(() -> result(h, 10) != null && result(h, 11) != null) && result(h, 10) == false && result(h, 11) == true
			&& w.block(bx, cy, 1) == bed && w.block(bx, cy, 3) == null, "z1=" + result(h, 10) + " z3=" + result(h, 11));
		h.client.send(CSetMode(false));
		until(() -> !hs.creative);
		h.client.send(CState({ id : 0, x : sp.x, y : sp.y, z : sp.z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		until(() -> false, 0.2);
		// un panneau puesto con tiempo (ServerSigns): acabado el tiempo, su texto ya no vale
		var sg = Block.get(BWoodSign), sgx = (bx + 2) % w.size, sgz = w.topCollide((bx + 2) % w.size, by);
		hs.record.inv.t[0] = { k : sg.index, n : 1 };
		server.worlds.items.sendInv(hs);
		until(() -> count(lastInv(h), sg.index) == 1);
		h.client.send(CPlace(30, sgx, by, sgz, Block.get(BWoodSignPost).index, 0, 1));
		var signPlaced = until(() -> result(h, 30) != null) && result(h, 30) == true;
		hs.record.comet.left = 0;
		var bz2 = w.topCollide(bx + 1, by) - 1;
		h.client.send(CBreak(2, bx + 1, by, bz2, w.block(bx + 1, by, bz2).index));
		check("cometa: acabado el tiempo no se rompe nada", until(() -> h.has(m -> m.match(SSetResult(2, false, _)))));
		h.client.send(CSignSet(sgx, by, sgz, "Trop tard", "", ""));
		until(() -> false, 0.2);
		check("cometa: acabado el tiempo, el panneau puesto antes se queda sin texto", signPlaced
			&& server.worlds.signs.textAt(inst, sgx, by, sgz) == null, "puesto " + signPlaced);
		var key = inst.key;
		h.client.send(CTakeoff);
		check("cometa: al despegar se borra y queda visitada", until(() -> hs.instance == null && !@:privateAccess server.worlds.instances.exists(key))
			&& hs.record.comet == null && hs.record.uni.comets != null && hs.record.uni.comets.indexOf(sys) >= 0);
		var lost = Lambda.count(h.msgs, m -> m.match(SPlanetLost(_)));
		h.client.send(CLand("", Comets.idOf(sys)));
		check("cometa: no se vuelve a una cometa visitada", until(() -> Lambda.count(h.msgs, m -> m.match(SPlanetLost(_))) > lost));
		// un juego trucado vuelve a aterrizar en su cometa sin despegar: queda como al despegar (visitada, borrada con sus cambios)
		// y no se aterriza; antes seguia en la misma con su tiempo otra vez entero
		var sys2 = d.systems[1].id;
		Comets.devForce = sys2;
		h.client.send(CLand("", Comets.idOf(sys2)));
		until(() -> hs.instance != null && hs.record.comet != null && hs.record.comet.sys == sys2);
		var inst2 = hs.instance;
		until(() -> inst2.ready(), 30);
		var w2 = inst2.world, sp2 = inst2.world.spawnPoint();
		h.client.send(CState({ id : 0, x : sp2.x, y : sp2.y, z : sp2.z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		until(() -> false, 0.2);
		var cx = Std.int(sp2.x), cy = Std.int(sp2.y), cz = Std.int(sp2.z) - 1;
		h.client.send(CBreak(3, cx, cy, cz, w2.block(cx, cy, cz).index));
		until(() -> h.has(m -> m.match(SSetResult(3, true, _))));
		server.worlds.commit();
		var key2 = inst2.key, edited = server.db.loadEdits(key2).length > 0;
		lost = Lambda.count(h.msgs, m -> m.match(SPlanetLost(_)));
		h.client.send(CLand("", Comets.idOf(sys2)));
		check("cometa: volver a aterrizar en ella sin despegar: no (visitada y sin sus cambios)", until(() -> Lambda.count(h.msgs, m -> m.match(SPlanetLost(_))) > lost)
			&& edited && hs.instance == null && hs.record.comet == null && !@:privateAccess server.worlds.instances.exists(key2)
			&& server.db.loadEdits(key2).length == 0 && hs.record.uni.comets.indexOf(sys2) >= 0 && hs.record.uni.space == true);
		// aterrizar en otro planeta desde una cometa: la cometa queda visitada y borrada, como al despegar
		var sys3 = d.systems[2].id;
		Comets.devForce = sys3;
		h.client.send(CLand("", Comets.idOf(sys3)));
		until(() -> hs.instance != null && hs.record.comet != null && hs.record.comet.sys == sys3);
		var key3 = hs.instance.key, pid = d.systems[0].planets[0].id;
		h.client.send(CLand("", pid));
		check("cometa: aterrizar en otro planeta desde ella la deja visitada y borrada", until(() -> hs.instance != null && hs.instance.row.pid == pid)
			&& hs.record.comet == null && !@:privateAccess server.worlds.instances.exists(key3) && hs.record.uni.comets.indexOf(sys3) >= 0);
		Comets.devForce = -1;
		server.stop();
	}

	/**
	 * Lo que el servidor lleva el mismo de la partida (el juego ya no la manda): los planetas visitados con lo de su fila (eventos,
	 * version del generador, sitio de la nave), el sitio en el mapa al aterrizar, en el espacio o no, el hangar y la nodriza (CWhere,
	 * inMother, con el sitio de dentro que dice el juego con CMap), el tutorial y cuando se guardo. Los visitados de antes sin eventos
	 * se reparan al entrar, y los planetas de una partida solo aun sin fila no pierden nada
	 */
	static function serverRecordTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55128);
		clients = [];
		// las filas nuevas sin eventos (en enero): los de A se ven solo si vienen de su fila
		CalendarEvents.forcedDay = 105;
		var oldGen = gen.Generator.MIN_VERSION < gen.Generator.VERSION ? gen.Generator.VERSION - 1 : gen.Generator.VERSION;
		var seq = 500;
		function join() : { c : TestClient, rec : Dynamic, s : GameServer.Session } {
			var c = add(new TestClient("Rui", secret(411)));
			c.tcp(55128);
			until(() -> c.welcome != null);
			if( c.firstTime == true ) c.client.send(CNewGame(false));
			var rec : Dynamic = null;
			until(() -> { for( m in c.msgs ) switch( m ) { case SRecord(d): rec = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: } rec != null; }, 30);
			var s = @:privateAccess server.sessionById(c.id);
			if( rec != null && rec.uni.space != true ) until(() -> s.instance != null && s.instance.ready(), 30);
			return { c : c, rec : rec, s : s };
		}
		var j = join();
		var uid = j.s.uid;
		function cut() {
			@:privateAccess j.c.client.channel.transport.close("cable cut");
			until(() -> j.s.state == SClosed);
			j = join();
		}
		// dentro de la nodriza: el sitio que dice su juego (CMap con mother, solo eso) y espera a que el servidor lo haya leido
		function motherSaid( x : Float, y : Float, z : Float, yaw : Float ) : Bool {
			var t = j.s.record.uni.traveled == null ? 0. : j.s.record.uni.traveled;
			j.c.client.send(CMap({ pos : [], ship : null, robot : null, traveled : t, mother : { x : x, y : y, z : z, yaw : yaw, pitch : 0.25 } }));
			return synced(j.c);
		}
		function landOn( pid : Int ) : Bool {
			j.c.client.send(CLand("", pid));
			return until(() -> j.s.instance != null && j.s.instance.row.pid == pid && j.s.instance.ready(), 30);
		}
		function takeoff() : Bool {
			j.c.client.send(CTakeoff);
			return until(() -> j.s.instance == null && j.s.record.uni.space == true);
		}
		function where( w : ClientPlace ) {
			j.c.client.send(CWhere(w));
			until(() -> j.s.clientPlace == w);
		}
		function visited( id : Int ) : SaveData.UniPlanet return Lambda.find(j.s.record.uni.planets, p -> p.id == id);
		function desc( p : Dynamic ) : String return p == null ? "no esta" : "v" + p.genVersion + " " + Std.string(p.events) + " " + Std.string(p.shipAt);
		function events( p : Dynamic ) : String return p == null || p.events == null ? "null" : (p.events : Array<String>).join(",");
		function fromRowOf( p : Dynamic, pid : Int ) : Bool {
			var row = server.db.getPlanet(uid + ":" + pid);
			return p != null && row != null && p.genVersion == row.gen && events(p) == CalendarEvents.decode(row.events).join(",");
		}
		function mapPos() : String return j.s.record.uni.pos.join(",") + (j.s.record.uni.ship == null ? "" : " nave " + j.s.record.uni.ship.x);
		function dbRecord() : SaveData.SaveInfo {
			@:privateAccess server.worlds.commit();
			return SaveData.parse(haxe.Json.parse(server.db.getPlayer(uid).record), uid);
		}
		var ids = [];
		for( sy in ExpData.ExpOffline.make(j.s.record.uni.seed, j.s.record.uni.start).systems ) for( p in sy.planets ) if( ids.length < 4 ) ids.push(p.id);
		var a = ids[0], b = ids[1], c = ids[2], d = ids[3];

		// 1) aterriza en A: en el mapa en A, sin la nave en el espacio; su fila con eventos, una version de antes y el sitio de la nave
		check("partida del servidor: aterriza en A", landOn(a));
		check("partida del servidor: en A, en el mapa [2, A] y sin nave", mapPos() == "2," + a && visited(a) == null, mapPos());
		j.s.instance.row.events = "christmas";
		j.s.instance.row.gen = oldGen;
		j.c.client.send(CShipMove(30, 40));
		check("partida del servidor: la fila de A con eventos, version y nave", until(() -> {
			var row = server.db.getPlanet(uid + ":" + a);
			row != null && row.shipAt != "" && row.events == "christmas" && row.gen == oldGen;
		}));

		// 2) en el espacio el mapa lo dice el juego con CMap (mapTest)
		check("partida del servidor: despega", takeoff());
		j.c.client.send(CMap({ pos : [0, 12, 34], ship : { x : 12.5, y : 34.5, sys : -1 }, robot : null, traveled : 0, mother : null }));
		check("partida del servidor: en el espacio, el de CMap", until(() -> mapPos() == "0,12,34 nave 12.5"), mapPos());

		// 3) aterriza en B: A pasa a los visitados con lo de su fila (como hace el juego, landOnPlanet); en el mapa en B
		check("partida del servidor: aterriza en B", landOn(b));
		var pa = visited(a);
		check("partida del servidor: A en los visitados, con los eventos, la version y la nave de su fila", pa != null && events(pa) == "christmas"
			&& pa.genVersion == oldGen && pa.shipAt != null && pa.shipAt.x == 30 && pa.shipAt.y == 40 && visited(b) == null, desc(pa));
		check("partida del servidor: en B, en el mapa [2, B] y sin nave", mapPos() == "2," + b, mapPos());

		// 4) lo demas lo lleva el servidor: el tutorial, cuando se guardo, el hangar, la nodriza, el espacio, los visitados y el mapa
		var tutorial = j.s.record.tutorial;
		var t0 = Date.now().getTime();
		var saved = dbRecord();
		var r = j.s.record;
		pa = visited(a);
		check("partida del servidor: el tutorial, la fecha, el hangar, la nodriza y el espacio, los del servidor", r.tutorial == tutorial
			&& r.saved > 0 && r.savedWith == GameVersion.VERSION && r.hangar == null && r.mothership == null && r.inMother == null && r.uni.space != true,
			r.tutorial + " " + r.saved + " " + r.savedWith + " " + r.hangar + " " + r.mothership + " " + r.inMother + " " + r.uni.space);
		check("partida del servidor: los visitados y el mapa en B, los del servidor", events(pa) == "christmas" && pa.genVersion == oldGen && mapPos() == "2," + b,
			desc(pa) + " " + mapPos());
		check("partida del servidor: guardada con la fecha de ahora y la version del servidor", saved.saved >= t0 - 2000 && saved.saved <= Date.now().getTime() + 2000
			&& saved.savedWith == GameVersion.VERSION, saved.saved + " " + saved.savedWith);

		// 5) la nodriza desde el planeta (ordenador de a bordo): al volver no se entra en ella
		where(WMother);
		check("partida del servidor: nodriza desde un planeta, no se apunta", j.s.record.inMother == null);
		where(WNone);

		// 6) cortado en B: la partida en la base y la que vuelve, justas
		cut();
		var rec = j.rec;
		var ra : Dynamic = rec == null ? null : Lambda.find((rec.uni.planets : Array<Dynamic>), p -> p.id == a);
		check("partida del servidor: cortado en B, vuelve con A visitado con sus eventos, en B, sin hangar ni nodriza", rec != null && rec.uni.space != true
			&& events(ra) == "christmas" && ra.genVersion == oldGen && (rec.uni.pos : Array<Int>).join(",") == "2," + b && rec.uni.ship == null
			&& rec.tutorial == tutorial && rec.hangar == null && rec.mothership == null && rec.inMother == null, rec == null ? "sin partida" : desc(ra));

		// 7) datos de antes en la base: A sin eventos ni version (los borraba cada partida del juego) y C, de una partida solo, con
		// licencia, sin fila aun, con sus cambios y sus eventos. Al entrar, A vuelve a tener lo de su fila; C se queda tal cual
		var size = ExpData.ExpOffline.planet(ExpData.ExpOffline.make(j.s.record.uni.seed, j.s.record.uni.start), c).p.size << Common.Const.BITS;
		var cell = ((5 + 6 * size) << WorldData.ZBITS) | 100, block = Block.get(BYellowCrystalLight).index;
		pa = visited(a);
		pa.events = null;
		pa.genVersion = null;
		pa.shipAt = null;
		j.s.record.uni.licenses.push(c);
		j.s.record.uni.planets.push({ id : c, edits : [cell, block], genVersion : oldGen, events : ["christmas"] });
		@:privateAccess server.worlds.markRecord(j.s);
		@:privateAccess server.worlds.commit();
		cut();
		ra = Lambda.find((j.rec.uni.planets : Array<Dynamic>), p -> p.id == a);
		var pc = visited(c);
		check("partida del servidor: los visitados de antes sin eventos vuelven con los de su fila", events(ra) == "christmas" && ra.genVersion == oldGen
			&& ra.shipAt != null && ra.shipAt.x == 30, desc(ra));
		check("partida del servidor: uno de una partida solo aun sin fila se queda con sus cambios y sus eventos", pc != null && pc.edits.length == 2
			&& events(pc) == "christmas" && pc.genVersion == oldGen, desc(pc));
		pa = dbRecord().uni.planets.filter(p -> p.id == a)[0];
		check("partida del servidor: reparada tambien en la base", events(pa) == "christmas" && pa.genVersion == oldGen, desc(pa));

		// 8) aterriza en C: su fila con sus cambios, su version y sus eventos; sale de los visitados; B entra con lo de su fila
		check("partida del servidor: despega de B", takeoff());
		check("partida del servidor: aterriza en C", landOn(c));
		var rowC = server.db.getPlanet(uid + ":" + c), editsC = server.db.loadEdits(uid + ":" + c);
		var hasCell = false;
		var i = 0;
		while( i + 1 < editsC.length ) {
			if( editsC[i] == cell && editsC[i + 1] == block ) hasCell = true;
			i += 2;
		}
		check("partida del servidor: C, con sus cambios, su version y sus eventos de la partida solo", rowC != null && rowC.gen == oldGen && rowC.events == "christmas"
			&& hasCell && visited(c) == null, rowC == null ? "sin fila" : rowC.gen + " " + rowC.events + " " + editsC.length);
		check("partida del servidor: B en los visitados con lo de su fila", fromRowOf(visited(b), b), desc(visited(b)));

		// 9) la nodriza llegando del mapa: al volver, dentro (en el teletransportador, o donde estaba si el juego lo ha dicho: CMap)
		check("partida del servidor: despega de C", takeoff());
		where(WMother);
		var m = j.s.record.inMother;
		check("partida del servidor: nodriza desde el mapa, al teletransportador", m != null && m.x == -1 && m.y == -1 && m.z == -1, Std.string(m));
		check("partida del servidor: nodriza, el sitio que dice el juego", motherSaid(50.5, 60.5, 20, 1.5)
			&& j.s.record.inMother.x == 50.5 && j.s.record.inMother.yaw == 1.5 && j.s.record.inMother.pitch == 0.25, Std.string(j.s.record.inMother));
		check("partida del servidor: nodriza, un sitio fuera de su mundo no se toma", motherSaid(100000, 60.5, 20, 0)
			&& motherSaid(50, 60, -3, 0) && j.s.record.inMother.x == 50.5, Std.string(j.s.record.inMother));
		cut();
		check("partida del servidor: cortado dentro, vuelve con el sitio de dentro", j.rec.uni.space == true && j.rec.inMother != null && j.rec.inMother.x == 50.5
			&& j.rec.inMother.y == 60.5 && j.rec.inMother.z == 20, Std.string(j.rec.inMother));
		where(WMother);
		check("partida del servidor: al volver a entrar, el mismo sitio", j.s.record.inMother != null && j.s.record.inMother.x == 50.5);
		where(WNone);
		check("partida del servidor: al salir de la nodriza, ya no", j.s.record.inMother == null && dbRecord().inMother == null);

		// 10) el planeta de una partida solo en el que estaba, sin fila (aun sin pisar en el servidor): al aterrizar en otro pasa a los
		// visitados con lo de la partida (su version, sus eventos y el sitio de la nave), como en el juego
		var f = ExpData.ExpOffline.planet(ExpData.ExpOffline.make(j.s.record.uni.seed, j.s.record.uni.start), d).p;
		r = j.s.record;
		r.uni.planetId = d;
		r.uni.licenses.push(d);
		r.seed = f.seed;
		r.biome = f.biome;
		r.sizeChunks = f.size;
		r.genVersion = oldGen;
		r.events = ["christmas"];
		r.shipAt = { x : 7, y : 8 };
		check("partida del servidor: aterriza en A otra vez", landOn(a));
		var pd = visited(d);
		check("partida del servidor: el planeta sin fila pasa a los visitados con lo de la partida", pd != null && pd.genVersion == oldGen && events(pd) == "christmas"
			&& pd.shipAt != null && pd.shipAt.x == 7 && pd.seed == f.seed && visited(a) == null && server.db.getPlanet(uid + ":" + d) == null, desc(pd));
		check("partida del servidor: sigue conectado", !j.c.closed && j.c.kicked == null, j.c.lastEvent());
		CalendarEvents.forcedDay = null;
		server.stop();
		clients = [];
	}

	/**
	 * El sitio al volver es el ultimo que ha visto el servidor (ServerWorlds.keepPlace): con la conexion cortada sin despedirse,
	 * echado por mensajes de mas (RFlood), saliendo normal y yendo al hangar. Recien aterrizado y sin estado aun, en su nave (-1), no
	 * en el sitio del planeta de antes. Muerto o con Mayus+K, en su nave (backAboard) hasta su primer estado alli, sin contar los de
	 * donde murio; ya en ella, el de a bordo. Antes valia el de la ultima partida que mandaba el juego (cada 2 minutos).
	 */
	static function placeTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55186);
		clients = [];
		var lic = TutoSetup.PLANET;
		function st( x : Float, y : Float, z : Float, yaw : Float ) : NetState
			return { id : 0, x : x, y : y, z : z, yaw : yaw, pitch : 0.25, flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. };
		// entra (partida nueva la primera vez) y espera su partida (SRecord) y, si esta en un planeta, que este listo
		function join() : { c : TestClient, rec : Dynamic, s : GameServer.Session } {
			var c = add(new TestClient("Paz", secret(401)));
			c.tcp(55186);
			until(() -> c.welcome != null);
			if( c.firstTime == true ) c.client.send(CNewGame(false));
			var rec : Dynamic = null;
			until(() -> { for( m in c.msgs ) switch( m ) { case SRecord(d): rec = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: } rec != null; }, 30);
			var s = @:privateAccess server.sessionById(c.id);
			if( rec != null && rec.uni.space != true ) until(() -> s.instance != null && s.instance.ready(), 30);
			return { c : c, rec : rec, s : s };
		}
		// anda hasta x, y, z (CState) y espera a que el servidor lo vea
		function walk( j : { c : TestClient, rec : Dynamic, s : GameServer.Session }, x : Float, y : Float, z : Float, yaw : Float ) : Bool {
			j.c.client.send(CState(st(x, y, z, yaw)));
			return until(() -> j.s.pos != null && Math.abs(j.s.pos.x - x) < 0.001 && Math.abs(j.s.pos.z - z) < 0.001);
		}
		function cut( j : { c : TestClient, rec : Dynamic, s : GameServer.Session } ) {
			@:privateAccess j.c.client.channel.transport.close("cable cut");
			until(() -> j.s.state == SClosed);
		}
		function placeIs( rec : Dynamic, x : Float, y : Float, z : Float, yaw : Float ) : Bool
			return rec != null && rec.uni.space != true && Math.abs(rec.px - x) < 0.001 && Math.abs(rec.py - y) < 0.001 && Math.abs(rec.pz - z) < 0.001
				&& Math.abs(rec.yaw - yaw) < 0.001 && Math.abs(rec.pitch - 0.25) < 0.001;
		function place( rec : Dynamic ) return rec == null ? "sin partida" : rec.px + "," + rec.py + "," + rec.pz + " yaw " + rec.yaw;

		// 1) aterriza, anda y se corta la conexion sin la ultima partida del juego: vuelve donde estaba
		var j = join();
		j.c.client.send(CLand("", lic));
		check("sitio: aterriza", until(() -> j.s.instance != null && j.s.instance.ready(), 30));
		check("sitio: recien aterrizado, en su nave", j.s.record.px == -1 && j.s.record.pz == -1, place(j.s.record));
		check("sitio: anda", walk(j, 20.5, 30.5, 41, 1.25));
		cut(j);
		j = join();
		check("sitio: conexion cortada: vuelve donde estaba", placeIs(j.rec, 20.5, 30.5, 41, 1.25), place(j.rec));

		// 2) muere (CDied): su partida, ya en su nave; los estados de donde murio (el fundido) no cuentan, y cortado antes de llegar a
		// su nave vuelve a ella (el juego le pone encima del teletransportador: -1)
		check("sitio: anda otra vez", walk(j, 25.5, 30.5, 42, 0.5));
		j.c.client.send(CDied(DLava));
		check("sitio: muerto, su partida en su nave", until(() -> j.s.record.px == -1 && j.s.record.pz == -1 && j.s.toShip), place(j.s.record));
		check("sitio: el fundido, aun donde murio", walk(j, 25.75, 30.5, 42, 0.5));
		server.worlds.markRecord(j.s);
		@:privateAccess server.worlds.commit();
		check("sitio: los estados de donde murio no cuentan", j.s.record.px == -1 && j.s.record.pz == -1, place(j.s.record));
		cut(j);
		j = join();
		check("sitio: cortado antes de llegar a su nave: vuelve a ella", j.rec != null && j.rec.uni.space != true && j.rec.px == -1 && j.rec.pz == -1, place(j.rec));
		// Mayus+K (CDeath): lo mismo; ya en su nave (su primer estado alli), vale el de a bordo, y al volver alli
		check("sitio: baja de su nave y anda", walk(j, 22.5, 31.5, 42, 0.5) && walk(j, 23.5, 31.5, 42, 0.5));
		j.c.client.send(CDeath(true));
		check("sitio: Mayus+K, su partida en su nave", until(() -> j.s.record.px == -1 && j.s.toShip), place(j.s.record));
		check("sitio: llega a su nave", walk(j, 24.5, 32.5, WorldData.SHIP_Z + 2, 0.5) && !j.s.toShip);
		server.worlds.markRecord(j.s);
		check("sitio: en su nave, el de a bordo", until(() -> placeIs(j.s.record, 24.5, 32.5, WorldData.SHIP_Z + 2, 0.5)), place(j.s.record));
		cut(j);
		j = join();
		check("sitio: cortado en su nave: vuelve alli", placeIs(j.rec, 24.5, 32.5, WorldData.SHIP_Z + 2, 0.5), place(j.rec));

		// 3) echado por mensajes de mas (como al recoger un monton de sueltos con un juego de antes): vuelve donde estaba
		check("sitio: anda antes de echarle", walk(j, 30.5, 35.5, 43, -1));
		for( i in 0...700 ) j.c.client.send(CPing(i));
		check("sitio: echado por mensajes de mas", until(() -> j.c.kicked == RFlood && j.s.state == SClosed), j.c.lastEvent());
		j = join();
		check("sitio: echado: vuelve donde estaba", placeIs(j.rec, 30.5, 35.5, 43, -1), place(j.rec));

		// 4) al hangar: el ultimo sitio en el planeta, ya en su partida; cortado alli, vuelve a ese sitio
		check("sitio: anda hasta la nave", walk(j, 35.5, 35.5, 44, 2));
		j.c.client.send(CWhere(WHangar));
		check("sitio: al hangar, su partida con el ultimo sitio", until(() -> placeIs(j.s.record, 35.5, 35.5, 44, 2)), place(j.s.record));
		cut(j);
		j = join();
		check("sitio: cortado en el hangar: vuelve a ese sitio", placeIs(j.rec, 35.5, 35.5, 44, 2), place(j.rec));

		// 5) despega y vuelve a aterrizar, cortado antes de mandar su primer estado: en su nave, no en el sitio de antes
		j.c.client.send(CTakeoff);
		until(() -> j.s.instance == null);
		j.c.client.send(CLand("", lic));
		until(() -> j.s.instance != null && j.s.instance.ready(), 30);
		cut(j);
		j = join();
		check("sitio: cortado recien aterrizado: en su nave", j.rec != null && j.rec.uni.space != true && j.rec.px == -1 && j.rec.pz == -1, place(j.rec));

		// 6) sale normal (CBye, sin la ultima partida del juego): vuelve donde estaba
		check("sitio: anda una ultima vez", walk(j, 40.5, 45.5, 45, 0.75));
		j.c.client.close();
		until(() -> j.s.state == SClosed);
		j = join();
		check("sitio: salida normal: vuelve donde estaba", placeIs(j.rec, 40.5, 45.5, 45, 0.75), place(j.rec));
		server.stop();
		clients = [];
	}

	/**
	 * La Base de datos ESCorp en el servidor (ServerKub): romper y poner en el planeta (tambien en modo creativo de una partida de
	 * aventura) y en las zonas del sintetizador, lo recuperado por el inventario, lo fabricado, el planeta al aterrizar, una anomalia
	 * del mundo de semilla fija (con la misma clave que en el juego), lo visto y mirado (CKub), lo del hangar solo en el hangar, lo que
	 * no vale y el ritmo, y tras salir y volver la partida en la base lo tiene todo. Sin los avisos del juego (el del anfitrion va en
	 * el mismo proceso) y sin guardar la partida si nada cambia.
	 */
	static function kubBaseTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55211);
		clients = [];
		// el juego del anfitrion en el mismo proceso: lo que hace el servidor no debe salir en sus avisos ni volver como suyo (CKub)
		var hooked = 0;
		Kubindex.onOp = (op, k) -> hooked++;
		Kubindex.onNews = n -> hooked++;
		function st( x : Float, y : Float, z : Float ) : NetState
			return { id : 0, x : x, y : y, z : z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. };
		function join() : { c : TestClient, rec : Dynamic, s : GameServer.Session } {
			var c = add(new TestClient("Kim", secret(420)));
			c.tcp(55211);
			until(() -> c.welcome != null);
			if( c.firstTime == true ) {
				// el primero es el propietario y empieza en creativo: a aventura
				c.client.send(CSetMode(false));
				c.client.send(CNewGame(false));
			}
			var rec : Dynamic = null;
			until(() -> { for( m in c.msgs ) switch( m ) { case SRecord(d): rec = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: } rec != null && lastInv(c) != null; }, 30);
			return { c : c, rec : rec, s : @:privateAccess server.sessionById(c.id) };
		}
		var j = join();
		var s = j.s, uid = s.uid, c = j.c;
		function kub() : Kubindex.KubInfo return s.record.kub;
		function stat( k : String ) : Kubindex.KubStat {
			for( x in kub().stats ) if( x.k == k ) return x;
			return null;
		}
		function p( k : String ) return stat(k) == null ? 0 : stat(k).p;
		function b( k : String ) return stat(k) == null ? 0 : stat(k).b;
		function slotOf( gi : Int ) {
			var li = lastInv(c);
			for( i in 0...li.t.length ) if( li.t[i] != null && li.t[i].k == gi ) return i + 1;
			return -1;
		}
		function give( bl : Block, n : Int ) {
			var had = count(lastInv(c), bl.index);
			server.worlds.items.devGive(s, bl, n);
			until(() -> count(lastInv(c), bl.index) == had + n);
		}
		function keyOf( bl : Block ) return Kubindex.key(KubData.get().entryOrCharge(bl));
		// lo que se mira al final, en la partida en memoria, en la base y en la que recibe el juego al volver
		function summary( k : Dynamic ) : String {
			function sp( n : String ) {
				for( x in (k.stats : Array<Dynamic>) ) if( x.k == n ) return Std.string(x.p) + "/" + Std.string(x.b);
				return "-";
			}
			var l : Array<String> = [Std.string(k.seen.length), Std.string(k.got.length), Std.string(k.fresh.length), Std.string(k.planets.length),
				k.anomalies.join(","), k.near.join(","), [for( x in (k.crafts : Array<Dynamic>) ) Std.string(x.id) + "x" + Std.string(x.n)].join(","), sp("BRock"), sp("BWood")];
			return l.join(" | ");
		}

		// 1) aterriza: el planeta queda explorado, con el bioma de su linea, y los kubes de su nave se conocen
		var lic = TutoSetup.PLANET;
		c.client.send(CLand("", lic));
		check("base: aterriza", until(() -> s.instance != null && s.instance.ready(), 30));
		var inst = s.instance, row = inst.row, w = inst.world;
		check("base: el planeta, explorado con el bioma de su linea", Lambda.exists(kub().planets, x -> x.id == lic && x.b == row.biome), haxe.Json.stringify(kub().planets));
		var shipKey : String = null;
		for( cell in ShipData.load(ShipData.current(s.record)).cells ) {
			var e = KubData.get().entryOf(Block.all[cell.id]);
			if( shipKey == null && e != null ) shipKey = Kubindex.key(e);
		}
		check("base: los kubes de su nave, recuperados", shipKey != null && kub().got.indexOf(shipKey) >= 0, shipKey);

		// 2) rompe: cuenta, y lo que suelta, recogido, queda recuperado
		var sp = dryPoint(w);
		c.client.send(CState(st(sp.x, sp.y, sp.z)));
		var bx = Std.int(sp.x), by = Std.int(sp.y), bz = Std.int(sp.z) - 1;
		var ground = w.block(bx, by, bz);
		var gk = Kubindex.key(KubData.get().entryOf(ground)), gb = b(gk);
		c.client.send(CBreak(1, bx, by, bz, ground.index));
		check("base: romper cuenta (" + gk + ")", until(() -> b(gk) == gb + 1) && (kub().seen.indexOf(gk) >= 0 || kub().got.indexOf(gk) >= 0));
		var lid = -1, lgi = -1;
		until(() -> { for( l in loots(c) ) { lid = l.id; lgi = l.gi; } lid >= 0; });
		var dk = lgi < 0 ? "-" : keyOf(Block.all[lgi]);
		// para que se vea que es al recogerlo: fuera de lo recuperado hasta entonces
		kub().got.remove(dk);
		c.client.send(CPick(2, lid));
		check("base: recoger lo suelto lo recupera (" + dk + ")", lid >= 0 && until(() -> kub().got.indexOf(dk) >= 0) && kub().seen.indexOf(dk) < 0);

		// 3) pone (con lo dado, ya recuperado), y en modo creativo de su partida de aventura tambien cuenta, como en el juego
		var rock = Block.get(BRock);
		kub().got.remove("BRock");
		give(rock, 2);
		check("base: lo que entra en el inventario, recuperado", kub().got.indexOf("BRock") >= 0);
		var p0 = p("BRock");
		c.client.send(CPlace(3, bx, by, bz, rock.index, 0, slotOf(rock.index)));
		check("base: poner cuenta", until(() -> p("BRock") == p0 + 1));
		c.client.send(CSetMode(true));
		until(() -> s.creative);
		c.client.send(CPlace(4, bx, by, bz + 1, rock.index, 0, slotOf(rock.index)));
		check("base: en modo creativo de una partida de aventura, tambien", until(() -> p("BRock") == p0 + 2) && !Kubindex.full(s.record));
		c.client.send(CSetMode(false));
		until(() -> !s.creative);

		// 4) en la zona del sintetizador: poner y quitar cuentan; fabricar (ServerShip.craft)
		var ship = server.worlds.shipOf(s);
		var a = ship.crafts[0];
		var wood = Block.get(BWood);
		give(wood, 1);
		var wp = p("BWood"), wb = b("BWood");
		var here = ship.world.block(a.x, a.y, a.z);
		c.client.send(CShipSet(5, a.x, a.y, a.z, here == null ? 0 : here.index, wood.index, slotOf(wood.index)));
		check("base: poner en la nave cuenta", until(() -> c.has(m -> m.match(SSetResult(5, true, _))) && p("BWood") == wp + 1));
		c.client.send(CShipSet(6, a.x, a.y, a.z, wood.index, 0, 0));
		check("base: quitar en la nave cuenta", until(() -> c.has(m -> m.match(SSetResult(6, true, _))) && b("BWood") == wb + 1));
		give(wood, 1);
		c.client.send(CShipSet(7, a.x, a.y, a.z, 0, wood.index, slotOf(wood.index)));
		var rule : CraftRule = null;
		until(() -> c.has(m -> m.match(SSetResult(7, true, _))) && (rule = a.engine.checkAll()) != null);
		c.client.send(CShipCraft(a.out.x, a.out.y, a.out.z));
		check("base: fabricado", rule != null && until(() -> Lambda.exists(kub().crafts, x -> x.id == rule.id && x.n == 1)));

		// 5) una anomalia del mundo de semilla fija: identificada y apuntada, con la clave del juego (Kubindex.approach)
		var list = w.anomalies();
		check("base: el planeta tiene anomalias", list.length > 0);
		var nearKey = "-", an = "-";
		if( list.length > 0 ) {
			var an0 = list[0], bx0 = an0.box;
			an = an0.n;
			var game : SaveData.SaveInfo = haxe.Json.parse(haxe.Json.stringify(s.record));
			game.kub = Kubindex.empty();
			game.uni.planetId = lic;
			game.seed = row.seed;
			// la del juego (sus avisos no cuentan: no son del servidor)
			var h = hooked;
			Kubindex.approach(game, 0, an);
			hooked = h;
			nearKey = game.kub.near[0];
			// cada 0,5 s como mucho, como el juego
			until(() -> false, 0.6);
			c.client.send(CState(st(an0.x + 0.5, an0.y + 0.5, (bx0[2] + bx0[5]) * 0.5)));
			check("base: en una anomalia: identificada y apuntada como en el juego (" + nearKey + ")",
				until(() -> kub().anomalies.indexOf(an) >= 0 && kub().near.indexOf(nearKey) >= 0) && nearKey == Kubindex.nearKey(row.pid, row.seed, 0),
				kub().near.join(","));
		}

		// 6) visto y mirado (CKub)
		var fresh = [for( e in KubData.get().entries ) if( kub().seen.indexOf(Kubindex.key(e)) < 0 && kub().got.indexOf(Kubindex.key(e)) < 0 ) Kubindex.key(e)];
		var kk = fresh[0];
		c.client.send(CKub(KSeen, kk, 1));
		check("base: visto (" + kk + "): en vistos y nuevos", until(() -> kub().seen.indexOf(kk) >= 0 && kub().fresh.indexOf(kk) >= 0));
		c.client.send(CKub(KViewed, kk, 1));
		check("base: mirado: ya no es nuevo", until(() -> kub().fresh.indexOf(kk) < 0) && kub().seen.indexOf(kk) >= 0);

		// 7) lo que no vale: claves que no son fichas, vistos de mas, lo del hangar fuera de el. El ultimo, valido, dice que ya han pasado
		var seen0 = kub().seen.length, rp = p("BRock"), rb = b("BRock");
		for( m in [CKub(KSeen, "BNoExiste", 1), CKub(KSeen, "editor:nada.kube#0", 1), CKub(KSeen, fresh[1], 2), CKub(KPlaced, "BRock", 5),
				CKub(KBroke, "BRock", 5), CKub(KSeen, fresh[2], 1)] )
			c.client.send(m);
		check("base: lo que no vale no cambia nada", until(() -> kub().seen.indexOf(fresh[2]) >= 0) && kub().seen.length == seen0 + 1
			&& kub().seen.indexOf("BNoExiste") < 0 && kub().seen.indexOf(fresh[1]) < 0 && p("BRock") == rp && b("BRock") == rb);

		// 8) en el hangar, lo puesto y roto alli si
		c.client.send(CWhere(WHangar));
		until(() -> s.clientPlace == WHangar);
		c.client.send(CKub(KPlaced, "BRock", 3));
		c.client.send(CKub(KBroke, "BRock", 2));
		check("base: en el hangar, lo puesto y roto se toma", until(() -> p("BRock") == rp + 3 && b("BRock") == rb + 2));
		c.client.send(CWhere(WNone));
		until(() -> s.clientPlace == WNone);

		// 9) el ritmo: muchos de golpe, solo los que caben (Session.kubRate), sin echarle ni contar como actividad
		until(() -> false, 1);
		var many = fresh.slice(3, 83), seen1 = kub().seen.length;
		for( k in many ) c.client.send(CKub(KSeen, k, 1));
		until(() -> false, 1);
		var took = kub().seen.length - seen1;
		check("base: muchos de golpe: solo unos pocos, sin echarle", took >= 40 && took < many.length && s.state != SClosed, took + " de " + many.length);
		check("base: CKub no cuenta como actividad", !@:privateAccess ServerIdle.counts(CKub(KSeen, "BRock", 1)));

		// 10) sin cambios no se guarda la partida (commit la reescribe entera); con uno, si
		@:privateAccess server.worlds.dirtyRecords.remove(uid);
		server.worlds.kub.inventory(s);
		check("base: sin cambios, la partida no se marca", !@:privateAccess server.worlds.dirtyRecords.exists(uid));
		kub().got.remove("BRock");
		server.worlds.kub.inventory(s);
		check("base: con uno, si", @:privateAccess server.worlds.dirtyRecords.exists(uid) && kub().got.indexOf("BRock") >= 0);
		check("base: sin avisos del juego", hooked == 0, hooked + " avisos");

		// 11) sale y vuelve: todo en la base y en la partida que recibe el juego
		c.client.close();
		until(() -> s.state == SClosed);
		var mem = summary(kub());
		var saved = SaveData.parse(haxe.Json.parse(server.db.getPlayer(uid).record), uid);
		check("base: en la base tras salir, todo", saved != null && summary(saved.kub) == mem, saved == null ? "sin partida" : summary(saved.kub) + " / " + mem);
		check("base: con lo de cada paso", saved != null && saved.kub.planets.length > 0 && saved.kub.got.indexOf(dk) >= 0 && saved.kub.seen.indexOf(kk) >= 0
			&& saved.kub.fresh.indexOf(kk) < 0 && saved.kub.anomalies.indexOf(an) >= 0 && saved.kub.near.indexOf(nearKey) >= 0
			&& Lambda.exists(saved.kub.crafts, x -> rule != null && x.id == rule.id));
		j = join();
		check("base: al volver, el juego la recibe", summary(j.rec.kub) == mem, summary(j.rec.kub));
		Kubindex.onOp = null;
		Kubindex.onNews = null;
		server.stop();
		clients = [];
	}

	/**
	 * Sin la partida del juego (ya no la manda: CSaveRecord ya no existe). Una partida entera con el tutorial: aterrizar, andar, romper y
	 * recoger, poner, el paso del tutorial, la Base de datos ESCorp, la vida; acabar el tutorial, fabricar a bordo (en el tutorial solo
	 * se fabrica lo que pide), morir; despegar al mapa y entrar en la nodriza llegando de el, con su sitio dentro. Tres veces cortada la
	 * conexion sin despedirse: al volver, todo esta como lo dejo, solo con lo que el servidor ha visto o lo que el juego le ha dicho al
	 * momento (CState, CBreak, CPick, CPlace, CTuto, CKub, CLife, CEcon, CShipSet, CShipCraft, CDied, CTakeoff, CMap, CWhere).
	 * hl port/out/net_test.hl --sans-sauvegarde
	 */
	static function noSaveTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55230);
		clients = [];
		check("sin sauvegarde: el protocolo ya no tiene la partida del juego", Type.getEnumConstructs(ClientMsg).indexOf("CSaveRecord") < 0);
		// entra (la primera vez, partida nueva con el tutorial, en supervivencia) y espera su partida (SRecord) y su inventario
		function join() : { c : TestClient, rec : Dynamic, s : GameServer.Session } {
			var c = add(new TestClient("Nora", secret(620)));
			c.tcp(55230);
			until(() -> c.welcome != null);
			if( c.firstTime == true ) {
				c.client.send(CSetMode(false));
				c.client.send(CNewGame(true));
			}
			var rec : Dynamic = null;
			until(() -> { for( m in c.msgs ) switch( m ) { case SRecord(d): rec = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: } rec != null && lastInv(c) != null; }, 30);
			var s = @:privateAccess server.sessionById(c.id);
			if( rec != null && rec.uni.space != true ) until(() -> s.instance != null && s.instance.ready(), 30);
			return { c : c, rec : rec, s : s };
		}
		var j = join();
		var uid = j.s.uid;
		function cut() {
			@:privateAccess j.c.client.channel.transport.close("cable cut");
			until(() -> j.s.state == SClosed);
			j = join();
		}
		function walk( x : Float, y : Float, z : Float ) : Bool {
			j.c.client.send(CState({ id : 0, x : x, y : y, z : z, yaw : 0.75, pitch : 0.25, flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
			return until(() -> j.s.pos != null && Math.abs(j.s.pos.x - x) < 0.001 && Math.abs(j.s.pos.y - y) < 0.001 && Math.abs(j.s.pos.z - z) < 0.001);
		}
		function slotOf( gi : Int ) : Int {
			var t = lastInv(j.c).t;
			for( i in 0...t.length ) if( t[i] != null && t[i].k == gi ) return i + 1;
			return -1;
		}
		function stat( rec : Dynamic, key : String ) : Dynamic return Lambda.find((rec.kub.stats : Array<Dynamic>), (st : Dynamic) -> st.k == key);
		function place( rec : Dynamic ) return rec == null ? "sin partida" : rec.px + "," + rec.py + "," + rec.pz + " yaw " + rec.yaw;
		check("sin sauvegarde: partida nueva con el tutorial", j.rec != null && j.rec.tuto != null && j.rec.uni.space == true);

		// 1) aterriza en su planeta y anda
		j.c.client.send(CLand("", TutoSetup.PLANET));
		check("sin sauvegarde: aterriza en su planeta (con los bloques del tutorial)", until(() -> j.s.instance != null && j.s.instance.ready()
			&& j.c.has(m -> m.match(SPatch("tuto", _))), 30));
		var w = j.s.instance.world, gkey = j.s.instance.key;
		var sp = dryPoint(w);
		check("sin sauvegarde: anda", walk(sp.x, sp.y, sp.z));

		// 2) rompe el bloque de debajo y recoge lo que suelta
		var bx = Std.int(sp.x), by = Std.int(sp.y), bz = Std.int(sp.z) - 1;
		var broken = w.block(bx, by, bz), bkey = ((bx + by * w.size) << WorldData.ZBITS) | bz;
		j.c.client.send(CBreak(1, bx, by, bz, broken.index));
		check("sin sauvegarde: rompe (" + broken.k + ")", until(() -> result(j.c, 1) == true) && w.block(bx, by, bz) == null);
		var lid = -1;
		until(() -> { for( l in loots(j.c) ) lid = l.id; lid >= 0; });
		var gotGi = lid < 0 ? -1 : loots(j.c).get(lid).gi;
		var had = count(lastInv(j.c), gotGi);
		j.c.client.send(CPick(2, lid));
		check("sin sauvegarde: recoge lo que suelta", lid >= 0 && until(() -> count(lastInv(j.c), gotGi) == had + 1));
		var gotN = had + 1;

		// 3) pone una roca (del servidor) en una celda vacia a su lado, al alcance
		var rock = Block.get(BRock);
		server.worlds.items.devGive(j.s, rock, 3);
		until(() -> count(lastInv(j.c), rock.index) >= 3);
		var rocks = count(lastInv(j.c), rock.index);
		var rx = -1, ry = -1, rz = -1;
		for( dz in [1, 2, 0] ) for( dy in -2...3 ) for( dx in -2...3 ) {
			if( rx >= 0 || (dx == 0 && dy == 0) ) continue;
			if( w.block(bx + dx, by + dy, bz + dz) == null && w.block(bx + dx, by + dy, bz + dz - 1) != null ) {
				rx = bx + dx;
				ry = by + dy;
				rz = bz + dz;
			}
		}
		var rkey = ((rx + ry * w.size) << WorldData.ZBITS) | rz;
		j.c.client.send(CPlace(3, rx, ry, rz, rock.index, 0, slotOf(rock.index)));
		check("sin sauvegarde: pone una roca", rx >= 0 && until(() -> result(j.c, 3) == true) && w.block(rx, ry, rz) == rock
			&& count(lastInv(j.c), rock.index) == rocks - 1, rx + "," + ry + "," + rz + " " + result(j.c, 3));

		// 4) el paso del tutorial, lo visto (Base de datos ESCorp) y la vida
		j.c.client.send(CTuto(4));
		check("sin sauvegarde: el paso 4 del tutorial", until(() -> j.s.record.tuto.step == 4));
		var k = j.s.record.kub;
		var seen = [for( e in KubData.get().entries ) if( k.seen.indexOf(Kubindex.key(e)) < 0 && k.got.indexOf(Kubindex.key(e)) < 0 ) Kubindex.key(e)][0];
		j.c.client.send(CKub(KSeen, seen, 1));
		check("sin sauvegarde: lo visto (" + seen + ")", until(() -> j.s.record.kub.seen.indexOf(seen) >= 0));
		j.c.client.send(CLife(37));
		check("sin sauvegarde: la vida (37)", until(() -> j.s.record.life == 37));

		// 5) anda hasta encima de su roca y se corta la conexion: todo vuelve, sin partida del juego
		check("sin sauvegarde: anda hasta su roca", walk(rx + 0.5, ry + 0.5, rz + 1));
		cut();
		var rec = j.rec;
		var edits = server.db.loadEdits(gkey);
		function edited( cell : Int ) : Null<Int> {
			var i = 0;
			while( i + 1 < edits.length ) {
				if( edits[i] == cell ) return edits[i + 1];
				i += 2;
			}
			return null;
		}
		check("sin sauvegarde: vuelve en su planeta, encima de su roca", rec != null && rec.uni.space != true && rec.px == rx + 0.5 && rec.py == ry + 0.5
			&& rec.pz == rz + 1 && rec.yaw == 0.75 && rec.pitch == 0.25, place(rec));
		check("sin sauvegarde: el terreno, roto y puesto", edited(bkey) == 0 && edited(rkey) == rock.index
			&& j.s.instance.world.block(bx, by, bz) == null && j.s.instance.world.block(rx, ry, rz) == rock, edited(bkey) + " " + edited(rkey));
		check("sin sauvegarde: el inventario (lo recogido, las rocas)", count(lastInv(j.c), gotGi) == gotN && count(lastInv(j.c), rock.index) == rocks - 1,
			count(lastInv(j.c), gotGi) + " " + count(lastInv(j.c), rock.index));
		var placed = stat(rec, "BRock");
		check("sin sauvegarde: la Base de datos (lo visto, la roca puesta)", (rec.kub.seen : Array<String>).indexOf(seen) >= 0 && placed != null && placed.p >= 1, haxe.Json.stringify(placed));
		check("sin sauvegarde: el paso del tutorial y la vida", rec.tuto != null && rec.tuto.step == 4 && rec.life == 37, haxe.Json.stringify(rec.tuto) + " " + rec.life);

		// 6) acaba el tutorial (CEcon: el envio de la ESCorp) y fabrica a bordo: un cofre de kubes en el sintetizador (receta al azar), lo
		// que sale queda suelto en la nave
		var credits = j.s.record.credits == null ? 0 : j.s.record.credits;
		j.c.client.send(CEcon(10, EEndTutorial, "", 0));
		check("sin sauvegarde: acaba el tutorial", until(() -> j.c.has(m -> m.match(SInventory(10, _)))) && j.s.record.tuto == null && j.s.record.credits > credits);
		credits = j.s.record.credits;
		var ship = server.worlds.shipOf(j.s);
		var a = ship.crafts[0];
		var chest = Block.get(BKubeChest);
		server.worlds.items.devGive(j.s, chest, 1);
		until(() -> count(lastInv(j.c), chest.index) == 1);
		var here = ship.world.block(a.x, a.y, a.z);
		j.c.client.send(CShipSet(11, a.x, a.y, a.z, here == null ? 0 : here.index, chest.index, slotOf(chest.index)));
		var rule : CraftRule = null;
		until(() -> result(j.c, 11) == true && (rule = a.engine.checkAll()) != null);
		var n0 = Lambda.count(ship.loot);
		j.c.client.send(CShipCraft(a.out.x, a.out.y, a.out.z));
		check("sin sauvegarde: fabrica a bordo", rule != null && until(() -> Lambda.count(ship.loot) > n0));
		var made : Block = null;
		for( l in ship.loot ) made = l.b;
		var madeN = made == null ? 0 : count(lastInv(j.c), made.index);

		// 7) muere (CDied) y se corta antes de llegar a su nave: vuelve en ella, con la vida llena, lo fabricado (lo suelto a bordo, en su
		// inventario) y el tutorial acabado
		check("sin sauvegarde: anda otra vez", walk(rx + 1.5, ry + 0.5, rz + 1));
		j.c.client.send(CDied(DLava));
		until(() -> j.s.toShip);
		check("sin sauvegarde: el fundido, aun donde murio", walk(rx + 1.75, ry + 0.5, rz + 1));
		cut();
		rec = j.rec;
		var max = HeroStats.of(j.s.record).lifeMax;
		check("sin sauvegarde: muerto y cortado: vuelve en su nave, con la vida llena", rec != null && rec.uni.space != true && rec.px == -1 && rec.pz == -1
			&& rec.life == max, place(rec) + " vida " + rec.life);
		check("sin sauvegarde: lo fabricado, en su inventario y en la Base de datos", made != null && count(lastInv(j.c), made.index) > madeN
			&& Lambda.exists((rec.kub.crafts : Array<Dynamic>), (c : Dynamic) -> rule != null && c.id == rule.id), made + " " + haxe.Json.stringify(rec.kub.crafts));
		check("sin sauvegarde: el tutorial acabado, con su envio", rec.tuto == null && rec.credits == credits, rec.credits + " / " + credits);

		// 8) despega, va a un sistema del mapa y entra en la nodriza llegando de el; dentro anda y se corta: vuelve dentro, en ese sitio
		j.c.client.send(CTakeoff);
		check("sin sauvegarde: despega", until(() -> j.s.instance == null && j.s.record.uni.space == true));
		var uni = j.s.record.uni;
		var sy = ExpData.ExpOffline.make(uni.seed, uni.start, null, null, null, uni.gone).systems[1];
		var t0 = uni.traveled == null ? 0. : uni.traveled;
		var m : NetMap = { pos : [1, sy.id], ship : { x : 1150.5, y : 1020.25, sys : sy.id }, robot : { x : 700.5, y : 820.75 }, traveled : t0 + 300, mother : null };
		j.c.client.send(CMap(m));
		check("sin sauvegarde: en el mapa, en el sistema " + sy.id, until(() -> j.s.record.uni.pos.join(",") == "1," + sy.id && j.s.record.uni.traveled == t0 + 300));
		j.c.client.send(CWhere(WMother));
		until(() -> j.s.clientPlace == WMother);
		j.c.client.send(CMap({ pos : [], ship : null, robot : null, traveled : t0 + 300, mother : { x : 40.5, y : 70.25, z : 21, yaw : -2.5, pitch : 0.5 } }));
		check("sin sauvegarde: dentro de la nodriza, su sitio", until(() -> j.s.record.inMother != null && j.s.record.inMother.x == 40.5));
		cut();
		rec = j.rec;
		var at : Dynamic = rec == null ? null : rec.inMother;
		check("sin sauvegarde: vuelve dentro de la nodriza, en su sitio", rec != null && rec.uni.space == true && at != null && at.x == 40.5 && at.y == 70.25
			&& at.z == 21 && at.yaw == -2.5 && at.pitch == 0.5, Std.string(at));
		var ship1 : Dynamic = rec.uni.ship;
		check("sin sauvegarde: y en el mapa donde estaba", (rec.uni.pos : Array<Int>).join(",") == "1," + sy.id && ship1 != null && ship1.x == 1150.5
			&& ship1.sys == sy.id && rec.uni.robot.x == 700.5 && rec.uni.traveled == t0 + 300, haxe.Json.stringify(rec.uni.pos) + " " + haxe.Json.stringify(ship1));
		check("sin sauvegarde: lo de antes sigue (el tutorial acabado, la Base de datos, lo fabricado)", rec.tuto == null && (rec.kub.seen : Array<String>).indexOf(seen) >= 0
			&& made != null && count(lastInv(j.c), made.index) > madeN);
		j.c.client.send(CWhere(WMother));
		until(() -> j.s.clientPlace == WMother);
		check("sin sauvegarde: al entrar de nuevo en la nodriza, el mismo sitio", j.s.record.inMother != null && j.s.record.inMother.x == 40.5);
		check("sin sauvegarde: nadie echado", j.c.kicked == null && !j.c.closed, j.c.lastEvent());
		server.stop();
		clients = [];
	}

	/**
	 * Lo fabricado en multijugador se queda: fabrica el servidor (ServerShip.craft: Kubindex.crafted), que lleva la Base de datos
	 * (ServerKub; el juego no sabe lo que sale de una receta al azar). Un cofre de kubes (receta al azar: crafts y stats.r), sale y
	 * vuelve: la partida en la base lo tiene.
	 */
	static function craftsKeptTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55210);
		clients = [];
		function join() : { c : TestClient, rec : Dynamic, s : GameServer.Session } {
			var c = add(new TestClient("Ines", secret(410)));
			c.tcp(55210);
			until(() -> c.welcome != null);
			if( c.firstTime == true ) {
				c.client.send(CSetMode(false));
				c.client.send(CNewGame(false));
			}
			var rec : Dynamic = null;
			until(() -> { for( m in c.msgs ) switch( m ) { case SRecord(d): rec = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: } rec != null && lastInv(c) != null; }, 30);
			return { c : c, rec : rec, s : @:privateAccess server.sessionById(c.id) };
		}
		var j = join();
		var s = j.s, uid = s.uid;
		var ship = server.worlds.shipOf(s);
		var a = ship.crafts[0];
		var chest = Block.get(BKubeChest);
		server.worlds.items.devGive(s, chest, 1);
		until(() -> count(lastInv(j.c), chest.index) == 1);
		var slot = -1, li = lastInv(j.c);
		for( i in 0...li.t.length ) if( li.t[i] != null && li.t[i].k == chest.index ) slot = i + 1;
		var here = ship.world.block(a.x, a.y, a.z);
		j.c.client.send(CShipSet(1, a.x, a.y, a.z, here == null ? 0 : here.index, chest.index, slot));
		var rule : CraftRule = null;
		until(() -> j.c.has(m -> m.match(SSetResult(1, true, _))) && (rule = a.engine.checkAll()) != null);
		check("crafts: el cofre de kubes, receta al azar", rule != null && rule.random != null, rule == null ? "sin receta" : "receta " + rule.id);
		if( rule == null ) {
			server.stop();
			clients = [];
			return;
		}
		var n0 = Lambda.count(ship.loot);
		j.c.client.send(CShipCraft(a.out.x, a.out.y, a.out.z));
		check("crafts: fabricado por el servidor", until(() -> Lambda.count(ship.loot) > n0));
		var out : Block = null;
		for( l in ship.loot ) out = l.b;
		var key = out == null ? "-" : Type.enumConstructor(KubData.get().entryOf(out).k);
		// la receta una vez y el kube que ha salido una vez (r)
		function kept( k : Dynamic ) : Bool {
			if( k == null ) return false;
			var made : Dynamic = Lambda.find((k.crafts : Array<Dynamic>), (c : Dynamic) -> c.id == rule.id);
			var st : Dynamic = Lambda.find((k.stats : Array<Dynamic>), (st : Dynamic) -> st.k == key);
			return made != null && made.n == 1 && st != null && st.r == 1;
		}
		function show( k : Dynamic ) return k == null ? "sin Base" : haxe.Json.stringify({ crafts : k.crafts, stats : k.stats });
		check("crafts: el servidor lo apunta", kept(s.record.kub), show(s.record.kub));
		// sale y vuelve
		j.c.client.close();
		until(() -> s.state == SClosed);
		var saved = SaveData.parse(haxe.Json.parse(server.db.getPlayer(uid).record), uid);
		check("crafts: en la base, tras salir", saved != null && kept(saved.kub), saved == null ? "sin partida" : show(saved.kub));
		j = join();
		check("crafts: al volver, el juego lo recibe", kept(j.rec.kub), show(j.rec.kub));
		server.stop();
		clients = [];
	}

	/**
	 * El mapa de estrellas en el servidor (CMap, ServerMap): lo que dice el juego en el espacio va a su partida (sistemas y planetas de
	 * su mapa, dentro del sector o del sistema, lo recorrido sin saltos, unos pocos por segundo); en un planeta o en el hangar, nada; en
	 * la nodriza llegando del mapa, tambien el sitio de dentro (mother), solo alli y dentro de su mundo. No se escribe en la base con cada
	 * CMap (lazyRecord): si al cabo de LAZY_SAVE s, al salir y con la conexion cortada, y al volver esta donde estaba. Rejoindre lo pone
	 * el servidor (ExpOffline.joinSector)
	 */
	static function mapTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55220);
		clients = [];
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		function marked( s : GameServer.Session ) return @:privateAccess server.worlds.dirtyRecords.exists(s.uid);
		function lazy( s : GameServer.Session ) return @:privateAccess server.worlds.lazyRecords.exists(s.uid);
		function unmark() @:privateAccess server.worlds.dirtyRecords = new Map();
		// todo lo mandado hasta aqui ya se ha tratado
		function sync( c : TestClient ) if( !synced(c) ) check("mapa: el servidor contesta", false);
		function join( name : String, n : Int ) : { c : TestClient, s : GameServer.Session, rec : Dynamic } {
			var c = add(new TestClient(name, secret(n)));
			c.tcp(55220);
			until(() -> c.welcome != null);
			if( c.firstTime == true ) c.client.send(CNewGame(false));
			var rec : Dynamic = null;
			until(() -> { for( m in c.msgs ) switch( m ) { case SRecord(d): rec = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: } rec != null; }, 30);
			return { c : c, s : sess(c), rec : rec };
		}
		function cut( j : { c : TestClient, s : GameServer.Session, rec : Dynamic } ) {
			@:privateAccess j.c.client.channel.transport.close("cable cut");
			until(() -> j.s.state == SClosed);
		}
		// el mapa de una partida (en memoria, la recibida o la de la base) y el de un CMap, para compararlos
		function mapStr( u : Dynamic ) : String {
			if( u == null ) return "sin partida";
			var sh : Dynamic = u.ship, ro : Dynamic = u.robot, pos : Array<Int> = u.pos;
			return "pos " + (pos == null ? "-" : pos.join(",")) + " nave " + (sh == null ? "-" : sh.x + "," + sh.y + (sh.sys == null ? "" : "@" + sh.sys))
				+ " robot " + (ro == null ? "-" : ro.x + "," + ro.y) + " recorrido " + (u.traveled == null ? 0. : u.traveled);
		}
		function said( m : NetMap ) : String
			return mapStr({ pos : m.pos, ship : m.ship == null ? null : { x : m.ship.x, y : m.ship.y, sys : m.ship.sys < 0 ? null : m.ship.sys }, robot : m.robot, traveled : m.traveled });
		function motherStr( p : Dynamic ) : String return p == null ? "fuera" : p.x + "," + p.y + "," + p.z + " yaw " + p.yaw + " pitch " + p.pitch;
		function savedMap( uid : String ) : String {
			var row = server.db.getPlayer(uid);
			return row == null || row.record == "" ? "sin partida" : mapStr(haxe.Json.parse(row.record).uni);
		}
		function cmap( pos : Array<Int>, sx : Float, sy : Float, sys : Int, rx : Float, ry : Float, traveled : Float ) : NetMap
			return { pos : pos, ship : { x : sx, y : sy, sys : sys }, robot : { x : rx, y : ry }, traveled : traveled, mother : null };
		// solo el sitio dentro de la nodriza (GalaxyApp.mpMother): lo demas sin decir
		function cmother( x : Float, y : Float, z : Float, yaw : Float, traveled : Float ) : NetMap
			return { pos : [], ship : null, robot : null, traveled : traveled, mother : { x : x, y : y, z : z, yaw : yaw, pitch : -0.5 } };
		// lo que la nave de s puede recorrer de una vez como mucho (ServerMap.travel, con TRAVEL_HOLD s acumulados)
		function holdOf( s : GameServer.Session ) : Float
			return @:privateAccess (ServerMap.MAP_PX * ServerMap.TRAVEL_MARGIN * Hangar.mapSpeed(Hangar.currentShip(s.record)) * ServerMap.TRAVEL_HOLD + ServerMap.TRAVEL_SLACK);
		// como si hubiera pasado mucho tiempo desde su ultimo CMap: lo que puede recorrer, a tope
		function longAgo( s : GameServer.Session ) ServerMap.track(s).at -= 1000;

		// 1) partida nueva, en el espacio: lo que dice el juego va a su partida, sin escribirla aun en la base
		var j = join("Mia", 600);
		check("mapa: partida nueva en el espacio", j.rec != null && j.rec.uni.space == true, mapStr(j.rec == null ? null : j.rec.uni));
		var uid = j.s.uid, uni = j.s.record.uni;
		var d = ExpData.ExpOffline.make(uni.seed, uni.start, null, null, null, uni.gone);
		var s0 = ExpData.ExpOffline.system(d, 0), s2 = ExpData.ExpOffline.system(d, 2);
		var t0 = uni.traveled == null ? 0. : uni.traveled, stat0 = server.stats.count("ship");
		sync(j.c);
		@:privateAccess server.worlds.commit();
		unmark();
		var before = savedMap(uid);
		var m = cmap([1, 2], 1150.5, 1020.25, 2, 700.5, 820.75, t0 + 300);
		longAgo(j.s);
		j.c.client.send(CMap(m));
		sync(j.c);
		check("mapa: en el sistema 2, con la nave y el robot donde dice", mapStr(j.s.record.uni) == said(m), mapStr(j.s.record.uni) + " / " + said(m));
		check("mapa: lo recorrido, tambien en la Administracion", server.stats.count("ship") == stat0 + 300, "" + (server.stats.count("ship") - stat0));
		until(() -> false, 1.2);
		check("mapa: la partida no se marca con cada CMap (espera: lazyRecord)", !marked(j.s) && lazy(j.s));
		check("mapa: ni se escribe aun en la base", savedMap(uid) == before, savedMap(uid));

		// 2) sale al sector y entra en otro sistema: lo ultimo
		m = cmap([0, s0.x, s0.y], 700.5, 820.5, -1, 702.5, 818.5, t0 + 450);
		longAgo(j.s);
		j.c.client.send(CMap(m));
		sync(j.c);
		check("mapa: en el sector, junto al sistema 0", mapStr(j.s.record.uni) == said(m), mapStr(j.s.record.uni));
		var good = cmap([1, 2], 1100.5, 1300.5, 2, 690.5, 810.5, t0 + 600);
		longAgo(j.s);
		j.c.client.send(CMap(good));
		sync(j.c);
		check("mapa: de nuevo en el sistema 2", mapStr(j.s.record.uni) == said(good), mapStr(j.s.record.uni));

		// 3) lo que no es de su mapa: el mensaje entero se ignora
		var t = t0 + 600;
		var bad : Array<{ why : String, m : NetMap }> = [
			{ why : "un sistema que no existe", m : cmap([1, 999], 1100.5, 1300.5, 2, 690.5, 810.5, t + 10) },
			{ why : "una casilla fuera del sector", m : cmap([0, d.sector.width, 10], 1100.5, 1300.5, -1, 690.5, 810.5, t + 10) },
			{ why : "un planeta que no existe", m : cmap([2, 99999], 1100.5, 1300.5, 2, 690.5, 810.5, t + 10) },
			{ why : "una posicion de otro tipo", m : cmap([3, 1], 1100.5, 1300.5, 2, 690.5, 810.5, t + 10) },
			{ why : "la nave lejos del sector", m : cmap([0, s0.x, s0.y], 1e6, 300.5, -1, 690.5, 810.5, t + 10) },
			{ why : "la nave en un sistema que no existe", m : cmap([1, 2], 1100.5, 1300.5, 77, 690.5, 810.5, t + 10) },
			{ why : "la nave lejos del sistema", m : cmap([1, 2], 1100.5, 9000.5, 2, 690.5, 810.5, t + 10) },
			{ why : "el robot fuera del sector", m : cmap([1, 2], 1100.5, 1300.5, 2, 690.5, -5000, t + 10) },
			{ why : "un sistema de otro jugador sin ninguno en su mapa", m : cmap([1, ExpData.ExpOffline.FOREIGN_FIRST + 5], 1100.5, 1300.5, ExpData.ExpOffline.FOREIGN_FIRST + 5, 690.5, 810.5, t + 10) },
		];
		for( b in bad ) {
			until(() -> false, 0.3);
			j.c.client.send(CMap(b.m));
			sync(j.c);
			check("mapa: " + b.why + ", ignorado", mapStr(j.s.record.uni) == said(good), mapStr(j.s.record.uni));
		}

		// 4) lo recorrido: solo sube, y como mucho lo que su nave puede recorrer
		var hold = holdOf(j.s), stat1 = server.stats.count("ship");
		longAgo(j.s);
		m = cmap([1, 2], 1100.5, 1300.5, 2, 690.5, 810.5, t + 1e9);
		j.c.client.send(CMap(m));
		sync(j.c);
		var got = j.s.record.uni.traveled - t;
		check("mapa: un salto enorme de lo recorrido cuenta solo lo que la nave puede recorrer", Math.abs(got - hold) < 0.01
			&& Math.abs(server.stats.count("ship") - stat1 - hold) < 0.01, got + " / " + hold);
		var t1 = j.s.record.uni.traveled;
		m = cmap([1, 2], 1100.5, 1300.5, 2, 690.5, 810.5, 5);
		j.c.client.send(CMap(m));
		sync(j.c);
		check("mapa: lo recorrido no baja", j.s.record.uni.traveled == t1, "" + j.s.record.uni.traveled);
		longAgo(j.s);
		m = cmap([1, 2], 1100.5, 1300.5, 2, 690.5, 810.5, 125);
		j.c.client.send(CMap(m));
		sync(j.c);
		check("mapa: y sigue desde lo ultimo que dijo el juego", j.s.record.uni.traveled == t1 + 120, "" + (j.s.record.uni.traveled - t1));

		// 5) unos pocos por segundo: los demas se ignoran
		until(() -> false, 2.5);
		longAgo(j.s);
		var t2 = j.s.record.uni.traveled;
		for( i in 0...20 ) j.c.client.send(CMap(cmap([1, 2], 1100.5, 1300.5, 2, 690.5, 810.5, 125 + i + 1)));
		sync(j.c);
		var n = j.s.record.uni.traveled - t2;
		check("mapa: de 20 seguidos, solo unos pocos", n >= 8 && n <= 10 && !j.c.closed, "" + n);
		// lo que se puede mandar vuelve con el tiempo
		until(() -> false, 2.5);

		// 6) el sitio de la nodriza fuera de ella: el mensaje entero se ignora
		var kept = mapStr(j.s.record.uni), tr = j.s.record.uni.traveled;
		var out = cmap([1, 2], 1000.5, 1000.5, 2, 600.5, 700.5, tr + 10);
		out.mother = { x : 50.5, y : 60.5, z : 20, yaw : 1, pitch : 0 };
		j.c.client.send(CMap(out));
		sync(j.c);
		check("mapa: el sitio de la nodriza sin estar en ella, ignorado entero", mapStr(j.s.record.uni) == kept && j.s.record.inMother == null,
			mapStr(j.s.record.uni) + " " + motherStr(j.s.record.inMother));

		// 7) en la nodriza llegando del mapa, si (y el sitio de dentro); en el hangar, no
		j.c.client.send(CWhere(WMother));
		m = cmap([1, 3], 1000.5, 1000.5, 3, 650.5, 790.5, 125 + n + 50);
		j.c.client.send(CMap(m));
		sync(j.c);
		var inMother = mapStr(j.s.record.uni);
		check("mapa: CMap antes de acoplarse, en la nodriza", inMother.indexOf("pos 1,3 nave 1000.5,1000.5@3") == 0, inMother);
		check("mapa: al entrar en la nodriza, al teletransportador", j.s.record.inMother != null && j.s.record.inMother.x == -1, motherStr(j.s.record.inMother));
		unmark();
		@:privateAccess server.worlds.lazyRecords.remove(uid);
		j.c.client.send(CMap(cmother(40.5, 70.25, 21, 2.5, 125 + n + 50)));
		sync(j.c);
		check("mapa: dentro, el sitio que dice el juego, sin cambiar el mapa", motherStr(j.s.record.inMother) == "40.5,70.25,21 yaw 2.5 pitch -0.5"
			&& mapStr(j.s.record.uni) == inMother, motherStr(j.s.record.inMother) + " " + mapStr(j.s.record.uni));
		check("mapa: el sitio de dentro, sin marcar la partida (lazyRecord)", !marked(j.s) && lazy(j.s));
		for( bad in [cmother(-1, 70, 21, 0, 125 + n + 50), cmother(40, 70, 5000, 0, 125 + n + 50), cmother(1e6, 70, 21, 0, 125 + n + 50)] ) {
			until(() -> false, 0.3);
			j.c.client.send(CMap(bad));
			sync(j.c);
			check("mapa: un sitio en la nodriza fuera de su mundo (" + motherStr(bad.mother) + "), ignorado", motherStr(j.s.record.inMother) == "40.5,70.25,21 yaw 2.5 pitch -0.5",
				motherStr(j.s.record.inMother));
		}
		j.c.client.send(CWhere(WHangar));
		j.c.client.send(CMap(cmap([1, 4], 1000.5, 1000.5, 4, 650.5, 790.5, 125 + n + 60)));
		sync(j.c);
		check("mapa: en el hangar, ignorado", mapStr(j.s.record.uni) == inMother, mapStr(j.s.record.uni));
		j.c.client.send(CMap(cmother(30.5, 30.5, 21, 0, 125 + n + 60)));
		sync(j.c);
		check("mapa: el sitio de la nodriza desde el hangar, ignorado", j.s.record.inMother == null, motherStr(j.s.record.inMother));
		j.c.client.send(CWhere(WNone));
		sync(j.c);

		// 8) al cabo de LAZY_SAVE s se escribe en la base
		var l = @:privateAccess server.worlds.lazyRecords.get(uid);
		if( l != null ) l.since -= 31;
		check("mapa: al cabo de un rato, en la base", until(() -> savedMap(uid) == mapStr(j.s.record.uni), 3), savedMap(uid) + " / " + mapStr(j.s.record.uni));

		// 9) cortada la conexion: al volver, el mismo sitio en el mapa
		m = cmap([1, 4], 1050.5, 980.5, 4, 640.5, 780.5, 125 + n + 80);
		j.c.client.send(CMap(m));
		sync(j.c);
		var last = mapStr(j.s.record.uni);
		check("mapa: en el sistema 4", last.indexOf("pos 1,4 nave 1050.5,980.5@4") == 0, last);
		check("mapa: aun sin escribir", savedMap(uid) != last, savedMap(uid));
		cut(j);
		check("mapa: cortada la conexion, en la base", savedMap(uid) == last, savedMap(uid));
		j = join("Mia", 600);
		check("mapa: al volver, el mismo sitio en el mapa", mapStr(j.rec.uni) == last, mapStr(j.rec.uni) + " / " + last);

		// 10) en un planeta: lo pone el servidor al aterrizar, y un CMap no lo cambia
		check("mapa: aterriza en su planeta", lands(j.c) == true);
		var landed = mapStr(j.s.record.uni);
		check("mapa: al aterrizar, junto a su planeta y sin nave en el mapa", landed.indexOf("pos 2," + TutoSetup.PLANET + " nave - ") == 0, landed);
		j.c.client.send(CMap(cmap([1, 4], 1050.5, 980.5, 4, 640.5, 780.5, j.s.record.uni.traveled + 10)));
		sync(j.c);
		check("mapa: en un planeta, ignorado", mapStr(j.s.record.uni) == landed, mapStr(j.s.record.uni));

		// 11) los sistemas de otros jugadores de su mapa: con uno abierto para ella, se puede estar en el
		var p = join("Pia", 601);
		check("mapa: Pia aterriza en su planeta", lands(p.c) == true);
		p.c.client.send(CInvite(TutoSetup.PLANET, j.c.id));
		check("mapa: Mia ve el sistema de Pia en su mapa", until(() -> ServerMap.track(j.s).foreign == 1), "" + ServerMap.track(j.s).foreign);
		j.c.client.send(CTakeoff);
		until(() -> j.s.instance == null);
		var fsys = ExpData.ExpOffline.FOREIGN_FIRST + 17;
		m = cmap([1, fsys], 1000.5, 1000.5, fsys, 640.5, 780.5, j.s.record.uni.traveled + 10);
		j.c.client.send(CMap(m));
		sync(j.c);
		check("mapa: en el sistema de otro jugador", mapStr(j.s.record.uni).indexOf("pos 1," + fsys + " nave 1000.5,1000.5@" + fsys) == 0, mapStr(j.s.record.uni));

		// 12) Rejoindre: el servidor la pone en el sector de su galaxia, como el juego (dentro de un sistema: junto a el, sin la nave)
		m = cmap([1, 2], 1100.5, 1300.5, 2, 640.5, 780.5, j.s.record.uni.traveled + 10);
		j.c.client.send(CMap(m));
		sync(j.c);
		var r = staffJoins(j.c, p.c.id);
		check("mapa: Rejoindre a Pia", r.ok == true, Std.string(r));
		check("mapa: desde un sistema, en el sector junto a el y sin la nave", mapStr(j.s.record.uni).indexOf("pos 0," + s2.x + "," + s2.y + " nave - ") == 0, mapStr(j.s.record.uni));
		j.c.client.send(CMap(cmap([1, 3], 1100.5, 1300.5, 3, 640.5, 780.5, j.s.record.uni.traveled + 10)));
		sync(j.c);
		check("mapa: en el planeta de Pia, un CMap ignorado", mapStr(j.s.record.uni).indexOf("pos 0," + s2.x + "," + s2.y + " nave - ") == 0, mapStr(j.s.record.uni));
		j.c.client.send(CTakeoff);
		until(() -> j.s.instance == null);
		m = cmap([0, 12, 13], 400.5, 430.5, -1, 640.5, 780.5, j.s.record.uni.traveled + 10);
		j.c.client.send(CMap(m));
		sync(j.c);
		r = staffJoins(j.c, p.c.id);
		check("mapa: desde el sector, alli mismo y con su nave", r.ok == true && mapStr(j.s.record.uni).indexOf("pos 0,12,13 nave 400.5,430.5 ") == 0, mapStr(j.s.record.uni));
		j.c.client.send(CTakeoff);
		until(() -> j.s.instance == null);

		// 13) un numero que no es finito: el protocolo lo rechaza (fuera), y al volver, lo de antes
		m = cmap([0, 12, 13], 410.5, 440.5, -1, 640.5, 780.5, j.s.record.uni.traveled + 10);
		j.c.client.send(CMap(m));
		sync(j.c);
		last = mapStr(j.s.record.uni);
		j.c.client.send(CMap(cmap([0, 12, 13], Math.NaN, 440.5, -1, 640.5, 780.5, j.s.record.uni.traveled + 20)));
		check("mapa: NaN, fuera", until(() -> j.s.state == SClosed), j.c.lastEvent());
		j = join("Mia", 600);
		check("mapa: NaN no se ha tomado, y lo de antes sigue", mapStr(j.rec.uni) == last, mapStr(j.rec.uni) + " / " + last);
		server.stop();
		clients = [];
	}

	/**
	 * La vida en el servidor (CLife, ServerLife): la que dice el juego en su planeta va a su partida, entre 0 y la de su cuerpo; en el
	 * hangar, la nodriza o el espacio, muerto por el anti-triche o de mas de unas pocas por segundo, nada. Llena al morir (CDeath,
	 * CDied) y al pasar a supervivencia; las bombas le quitan lo suyo. No se
	 * escribe en la base con cada CLife (lazyRecord): si al cabo de LAZY_SAVE s y al salir, y al volver es la misma
	 */
	static function lifeTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55221);
		clients = [];
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		function marked( s : GameServer.Session ) return @:privateAccess server.worlds.dirtyRecords.exists(s.uid);
		function lazy( s : GameServer.Session ) return @:privateAccess server.worlds.lazyRecords.exists(s.uid);
		function unmark() @:privateAccess server.worlds.dirtyRecords = new Map();
		function sync( c : TestClient ) if( !synced(c) ) check("vida: el servidor contesta", false);
		function join( name : String, n : Int ) : { c : TestClient, s : GameServer.Session, rec : Dynamic } {
			var c = add(new TestClient(name, secret(n)));
			c.tcp(55221);
			until(() -> c.welcome != null);
			if( c.firstTime == true ) c.client.send(CNewGame(false));
			var rec : Dynamic = null;
			until(() -> { for( m in c.msgs ) switch( m ) { case SRecord(d): rec = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: } rec != null; }, 30);
			var s = sess(c);
			if( rec != null && rec.uni.space != true ) until(() -> s.instance != null && s.instance.ready(), 30);
			return { c : c, s : s, rec : rec };
		}
		function cut( j : { c : TestClient, s : GameServer.Session, rec : Dynamic } ) {
			@:privateAccess j.c.client.channel.transport.close("cable cut");
			until(() -> j.s.state == SClosed);
		}
		function savedLife( uid : String ) : Dynamic {
			var row = server.db.getPlayer(uid);
			return row == null || row.record == "" ? null : haxe.Json.parse(row.record).life;
		}
		// dice v y espera a que el servidor lo haya tratado: la vida que tiene
		function life( j : { c : TestClient, s : GameServer.Session, rec : Dynamic }, v : Int ) : Null<Float> {
			j.c.client.send(CLife(v));
			sync(j.c);
			return j.s.record.life;
		}
		function rested() until(() -> false, 2.2);

		// 1) en su planeta: la que dice el juego, sin escribir la partida cada vez
		var j = join("Lea", 610);
		// la primera (propietaria del servidor) entra en creativo: en supervivencia, como cualquiera
		j.c.client.send(CSetMode(false));
		sync(j.c);
		check("vida: en supervivencia", !j.s.creative);
		check("vida: aterriza en su planeta", lands(j.c) == true && until(() -> j.s.instance != null && j.s.instance.ready(), 30));
		var uid = j.s.uid, max = HeroStats.of(j.s.record).lifeMax;
		sync(j.c);
		@:privateAccess server.worlds.commit();
		unmark();
		var before = savedLife(uid);
		check("vida: CLife(40), 40", life(j, 40) == 40, "" + j.s.record.life);
		until(() -> false, 1.2);
		check("vida: la partida no se marca con cada CLife (espera: lazyRecord)", !marked(j.s) && lazy(j.s));
		check("vida: ni se escribe aun en la base", savedLife(uid) == before, "" + savedLife(uid));
		check("vida: CLife(500), la de su cuerpo", life(j, 500) == max, "" + j.s.record.life);
		check("vida: CLife(0), 0", life(j, 0) == 0, "" + j.s.record.life);

		// 2) unas pocas por segundo: las demas se ignoran
		rested();
		for( i in 0...20 ) j.c.client.send(CLife(i + 1));
		sync(j.c);
		var n = j.s.record.life;
		check("vida: de 20 seguidas, solo unas pocas", n >= 8 && n <= 10 && !j.c.closed, "" + n);
		rested();

		// 3) en el hangar y muerto por el anti-triche: nada
		check("vida: CLife(40) otra vez", life(j, 40) == 40);
		j.c.client.send(CWhere(WHangar));
		check("vida: en el hangar, ignorada", life(j, 70) == 40, "" + j.s.record.life);
		j.c.client.send(CWhere(WNone));
		sync(j.c);
		j.s.cheat = new ServerAnticheat.CheatTrack();
		j.s.cheat.dead = true;
		check("vida: muerto por el anti-triche, ignorada", life(j, 55) == 40, "" + j.s.record.life);
		j.s.cheat.dead = false;

		// 4) una bomba: el servidor quita lo suyo (lo mismo que dice SHit)
		var w = j.s.instance.world, sp = w.spawnPoint();
		var bx = Std.int(sp.x), by = Std.int(sp.y), bz = w.topCollide(bx, by);
		j.c.client.send(CState({ id : 0, x : bx + 6.5, y : by + 0.5, z : bz + 0., yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		until(() -> j.s.pos != null && Math.abs(j.s.pos.x - (bx + 6.5)) < 0.01);
		check("vida: CLife(100)", life(j, 100) == 100);
		var from = j.c.msgs.length;
		@:privateAccess server.worlds.items.explode(j.s.instance, bx, by, bz);
		var dmg = -1.;
		until(() -> { for( i in from...j.c.msgs.length ) switch( j.c.msgs[i] ) { case SHit(d): dmg = d; default: } dmg >= 0; });
		check("vida: una bomba a 6 bloques le quita lo que dice SHit", dmg > 0 && j.s.record.life == 100 - dmg, dmg + " / " + j.s.record.life);

		// 5) morir y Mayus+K: llena; a supervivencia: llena
		check("vida: CLife(30)", life(j, 30) == 30);
		j.c.client.send(CDeath(true));
		sync(j.c);
		check("vida: Mayus+K (CDeath), llena", j.s.record.life == max, "" + j.s.record.life);
		check("vida: CLife(25)", life(j, 25) == 25);
		j.c.client.send(CDied(DLava));
		sync(j.c);
		check("vida: muerto (CDied), llena", j.s.record.life == max, "" + j.s.record.life);
		check("vida: CLife(20)", life(j, 20) == 20);
		j.c.client.send(CSetMode(false));
		sync(j.c);
		check("vida: ya en supervivencia, CSetMode(false) no la llena", j.s.record.life == 20, "" + j.s.record.life);
		j.c.client.send(CSetMode(true));
		sync(j.c);
		check("vida: en creativo", j.s.creative);
		j.c.client.send(CSetMode(false));
		sync(j.c);
		check("vida: de creativo a supervivencia, llena", !j.s.creative && j.s.record.life == max, "" + j.s.record.life);

		// 6) al cabo de LAZY_SAVE s, en la base; cortada la conexion, la ultima que dijo el juego
		rested();
		check("vida: CLife(40) una vez mas", life(j, 40) == 40);
		var l = @:privateAccess server.worlds.lazyRecords.get(uid);
		if( l != null ) l.since -= 31;
		check("vida: al cabo de un rato, en la base", until(() -> savedLife(uid) == 40, 3), "" + savedLife(uid));
		check("vida: CLife(33)", life(j, 33) == 33);
		check("vida: aun sin escribir", savedLife(uid) == 40, "" + savedLife(uid));
		cut(j);
		check("vida: cortada la conexion, en la base", savedLife(uid) == 33, "" + savedLife(uid));
		j = join("Lea", 610);
		check("vida: al volver, la misma", j.rec != null && j.rec.life == 33, j.rec == null ? "sin partida" : "" + j.rec.life);

		// 7) en el espacio y en la nodriza llegando del mapa: nada
		j.c.client.send(CTakeoff);
		until(() -> j.s.instance == null);
		check("vida: en el espacio, ignorada", life(j, 60) == 33, "" + j.s.record.life);
		j.c.client.send(CWhere(WMother));
		check("vida: en la nodriza, ignorada", life(j, 61) == 33, "" + j.s.record.life);
		j.c.client.send(CWhere(WNone));
		sync(j.c);
		server.stop();
		clients = [];
	}

	/**
	 * Tutorial en el servidor: pone lo del tutorial en su planeta (y dice donde), el envio de la ESCorp se da una sola vez al
	 * acabarlo, y pasarlo deja la partida como sin el.
	 */
	static function tutoTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55092);
		clients = [];
		var t = add(new TestClient("Ida", secret(70)));
		t.tcp(55092);
		until(() -> t.welcome != null);
		t.client.send(CSetMode(false));
		t.client.send(CNewGame(true));
		until(() -> t.has(m -> m.match(SRecord(_))) && lastInv(t) != null);
		var ts = @:privateAccess server.sessionById(t.id);
		check("tutorial: partida nueva con tutorial", ts.record.tuto != null);
		// como en solo (Space.canLand), en el tutorial solo se aterriza en su planeta
		var other = -1;
		for( sy in ExpData.ExpOffline.make(ts.record.uni.seed, ts.record.uni.start).systems ) for( p in sy.planets ) if( other < 0 && p.id != TutoSetup.PLANET ) other = p.id;
		t.client.send(CLand("", other));
		check("tutorial: no se aterriza en otro planeta", until(() -> t.has(m -> m.match(SPlanetLost("mp.land.denied"))))
			&& ts.instance == null && server.db.getPlanet(ts.uid + ":" + other) == null && !Licenses.has(ts.record.uni, other));
		t.client.send(CLand("", TutoSetup.PLANET));
		check("tutorial: el servidor pone sus bloques y dice donde", until(() -> t.has(m -> m.match(SPatch("tuto", _))), 30) && ts.record.tuto.spots != null
			&& ts.instance.world.block(ts.record.tuto.spots[0], ts.record.tuto.spots[1], ts.record.tuto.spots[2]) == Block.get(BYellowCrystalLight));
		hostileTutoSpots(t, ts);
		t.client.send(CEcon(1, EDeliver, "", 0));
		until(() -> t.has(m -> m.match(SInventory(1, _))));
		// el paso lo lleva CTuto (tutoStepTest)
		check("tutorial: el paso y los sitios, los del servidor", ts.record.tuto.step == 0 && ts.record.tuto.spots != null);
		var c0 = ts.record.credits == null ? 0 : ts.record.credits;
		t.client.send(CEcon(2, EEndTutorial, "", 0));
		until(() -> t.has(m -> m.match(SInventory(2, _))));
		var c1 = ts.record.credits;
		check("tutorial: al acabarlo, el envio de la ESCorp", ts.record.tuto == null && c1 == c0 + Market.START_CREDITS && ts.record.uni.main != null);
		t.client.send(CEcon(3, EEndTutorial, "", 0));
		until(() -> t.has(m -> m.match(SInventory(3, _))));
		t.client.send(CTuto(0));
		t.client.send(CEcon(4, EEndTutorial, "", 0));
		until(() -> t.has(m -> m.match(SInventory(4, _))));
		check("tutorial: el envio una sola vez, y no se vuelve a empezar", ts.record.credits == c1 && ts.record.tuto == null);
		var u = add(new TestClient("Ugo", secret(71)));
		u.tcp(55092);
		until(() -> u.welcome != null);
		u.client.send(CNewGame(true));
		until(() -> u.has(m -> m.match(SRecord(_))));
		var us = @:privateAccess server.sessionById(u.id);
		var records = Lambda.count(u.msgs, m -> m.match(SRecord(_)));
		u.client.send(CEcon(1, ESkipTutorial, "", 0));
		check("tutorial: pasarlo deja la partida como sin el (y se manda de nuevo)", until(() -> Lambda.count(u.msgs, m -> m.match(SRecord(_))) > records)
			&& us.record.tuto == null && us.record.credits == Market.START_CREDITS && us.record.uni.space == true);
		server.stop();
	}

	/**
	 * El paso del tutorial en el servidor (CTuto, ServerWorlds.tutoStep): el que dice el juego se guarda en la partida, con y sin
	 * tutorial solo se toma lo que cabe, sin cambio no se marca la partida, no acaba el tutorial ni toca sus sitios, y de mas de unos
	 * pocos por segundo se ignoran. Cortada la conexion, el paso queda en la base.
	 */
	static function tutoStepTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55190);
		clients = [];
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		function marked( s : GameServer.Session ) return @:privateAccess server.worlds.dirtyRecords.exists(s.uid);
		function unmark() @:privateAccess server.worlds.dirtyRecords = new Map();
		function join( name : String, n : Int, tuto : Bool ) : { c : TestClient, s : GameServer.Session, rec : Dynamic } {
			var c = add(new TestClient(name, secret(n)));
			c.tcp(55190);
			until(() -> c.welcome != null);
			if( c.firstTime == true ) c.client.send(CNewGame(tuto));
			var rec : Dynamic = null;
			until(() -> { for( m in c.msgs ) switch( m ) { case SRecord(d): rec = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: } rec != null; }, 30);
			return { c : c, s : sess(c), rec : rec };
		}
		function step( rec : Dynamic ) : Dynamic return rec == null || rec.tuto == null ? null : rec.tuto.step;

		// el paso del hangar (Tutorial.HANGAR; Tutorial no esta en el programa de pruebas)
		var hangar = 10;

		// 1) con tutorial, aterrizado: el paso que dice el juego se guarda, y sus sitios quedan
		var t = join("Teo", 520, true);
		check("paso del tutorial: partida nueva, en el paso 0", t.s.record.tuto != null && t.s.record.tuto.step == 0 && step(t.rec) == 0);
		t.c.client.send(CLand("", TutoSetup.PLANET));
		check("paso del tutorial: aterriza y el servidor pone sus bloques", until(() -> t.c.has(m -> m.match(SPatch("tuto", _))), 30) && t.s.record.tuto.spots != null);
		var spots = t.s.record.tuto.spots.join(",");
		t.c.client.send(CTuto(3));
		check("paso del tutorial: CTuto(3), el paso 3", until(() -> t.s.record.tuto.step == 3), "" + t.s.record.tuto.step);
		check("paso del tutorial: sus sitios, intactos", t.s.record.tuto.spots.join(",") == spots);

		// 2) la partida se marca solo si el paso cambia (commit la reescribe entera)
		synced(t.c);
		unmark();
		t.c.client.send(CTuto(3));
		synced(t.c);
		check("paso del tutorial: el mismo paso, la partida sin marcar", !marked(t.s) && t.s.record.tuto.step == 3);
		t.c.client.send(CTuto(4));
		check("paso del tutorial: otro paso, la partida marcada", until(() -> t.s.record.tuto.step == 4) && marked(t.s));

		// 3) hacia atras tambien (el hangar: COMPUTER, HANGAR, LEAVE y vuelta), y en el limite
		t.c.client.send(CTuto(hangar));
		check("paso del tutorial: el hangar, el paso " + hangar, until(() -> t.s.record.tuto.step == hangar));
		t.c.client.send(CTuto(2));
		check("paso del tutorial: hacia atras", until(() -> t.s.record.tuto.step == 2));
		t.c.client.send(CTuto(TutoSetup.STEP_MAX));
		check("paso del tutorial: el ultimo paso, " + TutoSetup.STEP_MAX, until(() -> t.s.record.tuto.step == TutoSetup.STEP_MAX));

		// 4) un paso que no existe: fuera de limites al leerlo (la conexion se corta, como con cualquier campo) y, si llegara, ignorado
		var bad = 0;
		for( v in [-1, TutoSetup.STEP_MAX + 1, 1 << 20] ) {
			t.s.tutoRate = new Handshake.TokenBucket(100, 100);
			@:privateAccess server.worlds.handle(t.s, CTuto(v));
			if( t.s.record.tuto.step != TutoSetup.STEP_MAX ) bad++;
		}
		check("paso del tutorial: uno fuera de limites, ignorado", bad == 0 && t.s.record.tuto != null, "" + t.s.record.tuto.step);
		var cut = false;
		try Msg.decodeClient(Msg.encodeClient(CTuto(TutoSetup.STEP_MAX + 1))) catch( e : NetReader.NetError ) cut = true;
		var ok = false;
		try ok = Msg.decodeClient(Msg.encodeClient(CTuto(TutoSetup.STEP_MAX))).match(CTuto(TutoSetup.STEP_MAX)) catch( e : Dynamic ) {}
		check("paso del tutorial: al leerlo, 0..STEP_MAX", cut && ok);
		check("paso del tutorial: no cuenta como actividad (ServerIdle)", !@:privateAccess ServerIdle.counts(CTuto(3)));

		// 5) cortada la conexion: el paso queda en la base y en la partida que se manda de nuevo
		t.c.client.send(CTuto(7));
		until(() -> t.s.record.tuto.step == 7);
		var uid = t.s.uid;
		@:privateAccess t.c.client.channel.transport.close("cable cut");
		until(() -> t.s.state == SClosed);
		function inBase() : Dynamic {
			var row = server.db.getPlayer(uid);
			var o : Dynamic = row == null || row.record == "" ? null : haxe.Json.parse(row.record);
			return step(o);
		}
		check("paso del tutorial: cortada la conexion, el paso 7 en la base", until(() -> inBase() == 7, 6), "" + inBase());
		var t2 = join("Teo", 520, true);
		check("paso del tutorial: de vuelta, el paso 7 en su partida", step(t2.rec) == 7 && t2.s.record.tuto.step == 7 && t2.s.record.tuto.spots != null, "" + step(t2.rec));
		t2.c.client.send(CTuto(9));
		until(() -> t2.s.record.tuto.step == 9);
		t2.c.client.close();
		until(() -> t2.s.state == SClosed);
		check("paso del tutorial: salida normal, el paso 9 en la base", until(() -> inBase() == 9, 6), "" + inBase());

		// 6) de mas de unos pocos por segundo, los demas se ignoran (no esperan)
		var r = join("Teo", 520, true);
		for( i in 1...13 ) r.c.client.send(CTuto(i));
		synced(r.c);
		var got = r.s.record.tuto.step;
		check("paso del tutorial: una rafaga, los de mas se ignoran", got >= 8 && got < 12, "" + got);
		var held = r.s.record.tuto.step;
		r.s.tutoRate = new Handshake.TokenBucket(4, 8);
		r.c.client.send(CTuto(13));
		check("paso del tutorial: con fichas, vuelve a tomarse", until(() -> r.s.record.tuto.step == 13) && held != 13);

		// 7) acabar el tutorial es de CEcon, y despues CTuto no lo vuelve a empezar
		var spotsEnd = r.s.record.tuto.spots.join(",");
		r.c.client.send(CTuto(2));
		synced(r.c);
		check("paso del tutorial: no lo acaba (con el, otro paso)", r.s.record.tuto != null && r.s.record.tuto.spots.join(",") == spotsEnd);
		r.c.client.send(CEcon(1, EEndTutorial, "", 0));
		check("paso del tutorial: CEcon lo acaba", until(() -> r.c.has(m -> m.match(SInventory(1, _)))) && r.s.record.tuto == null);
		unmark();
		r.s.tutoRate = new Handshake.TokenBucket(4, 8);
		r.c.client.send(CTuto(3));
		synced(r.c);
		check("paso del tutorial: acabado, CTuto no lo vuelve a empezar ni marca la partida", r.s.record.tuto == null && !marked(r.s));

		// 8) sin tutorial desde el principio: ignorado
		var u = join("Uma", 521, false);
		check("paso del tutorial: partida sin tutorial", u.s.record.tuto == null);
		unmark();
		u.c.client.send(CTuto(5));
		synced(u.c);
		check("paso del tutorial: sin tutorial, CTuto no hace nada", u.s.record.tuto == null && !marked(u.s) && u.s.state == SPlay);

		// 10) un paso fuera de limites de un cliente de verdad: se le corta la conexion (RProtocol), sin tocar a los demas
		var w = join("Walt", 522, true);
		var raw = Msg.encodeClient(CTuto(TutoSetup.STEP_MAX));
		raw.set(raw.length - 1, 0x7F);
		@:privateAccess w.c.client.channel.send(raw);
		check("paso del tutorial: un paso que no existe, la conexion cortada", until(() -> w.c.kicked == RProtocol || w.s.state == SClosed, 6), w.c.lastEvent());
		check("paso del tutorial: los demas siguen", t2.s.state == SClosed && r.s.state == SPlay && u.s.state == SPlay);
		server.stop();
		clients = [];
	}

	/**
	 * Los sitios del tutorial que manda un servidor (SPatch "tuto") como los toma el juego (GalaxyApp.applyPatch con el tamano de
	 * SPlanetData: NetSanitize.tutoSpots). Los del servidor de verdad, tal cual; los de uno hostil (celdas fuera del mundo, un
	 * texto, una lista cortada, un bloque que no existe), nada: antes el juego los leia fuera de su mundo en cada imagen
	 */
	static function hostileTutoSpots( t : TestClient, ts : GameServer.Session ) {
		var biome = null, size = 0;
		for( m in t.msgs ) switch( m ) { case SPlanetData(_, _, b, sz, _, _, _, _, _, _): biome = b; size = sz; default: }
		var side = NetSanitize.worldCells(size, biome);
		function taken( json : String ) : Null<Array<Int>> {
			var v : Dynamic = try haxe.Json.parse(json) catch( e : Dynamic ) null;
			var spots : Dynamic = Reflect.isObject(v) ? Reflect.field(v, "spots") : null;
			return spots == null ? null : NetSanitize.tutoSpots(spots, side);
		}
		var real = null;
		for( m in t.msgs ) switch( m ) { case SPatch("tuto", j): real = taken(j); default: }
		check("tutorial: el juego toma los sitios que pone el servidor", real != null && real.join(",") == ts.record.tuto.spots.join(","));
		var yellow = Type.enumIndex(BYellowCrystalLight), n0 = patchCount(t, "tuto");
		var hostile = [
			'{"step":3,"spots":[100000,0,5,' + yellow + ']}',
			'{"step":3,"spots":[0,' + side + ',5,' + yellow + ']}',
			'{"step":3,"spots":[-3,4,5,' + yellow + ']}',
			'{"step":3,"spots":[3,4,' + WorldData.HEIGHT + ',' + yellow + ']}',
			'{"step":3,"spots":"' + side + '"}',
			'{"step":3,"spots":{"x":3}}',
			'{"step":3,"spots":[3,4,5]}',
			'{"step":3,"spots":[3,4,5,' + (1 << 20) + ']}',
			'{"step":3,"spots":[3.5,4,5,' + yellow + ']}',
			'{"step":3,"spots":[' + ts.record.tuto.spots.join(",") + ',' + side + ',0,5,' + yellow + ']}',
		];
		for( h in hostile ) ts.send(SPatch("tuto", h));
		until(() -> patchCount(t, "tuto") >= n0 + hostile.length);
		var got = [for( m in t.msgs ) switch( m ) { case SPatch("tuto", j): j; default: null; }].filter(j -> j != null).slice(n0);
		var bad = [for( i in 0...hostile.length ) if( i >= got.length || taken(got[i]) != null ) hostile[i]];
		check("tutorial: los sitios de un servidor hostil no se toman", got.length == hostile.length && bad.length == 0, bad.join(" "));
	}

	/** un valor JSON leido, sin los campos a null y con los campos en orden: dos iguales para el juego dan el mismo texto */
	static function canon( v : Dynamic ) : String {
		if( v == null ) return "null";
		if( Std.isOfType(v, Array) ) return "[" + [for( x in (v : Array<Dynamic>) ) canon(x)].join(",") + "]";
		if( Std.isOfType(v, String) || !Reflect.isObject(v) ) return haxe.Json.stringify(v);
		var fields = [for( f in Reflect.fields(v) ) if( Reflect.field(v, f) != null ) f];
		fields.sort(Reflect.compare);
		return "{" + [for( f in fields ) f + ":" + canon(Reflect.field(v, f))].join(",") + "}";
	}

	/**
	 * Los campos de la partida que manda el servidor (SPatch) como los toma el juego (GalaxyApp.applyPatch: NetSanitize.chests,
	 * storage, market, special, escorp, mainPlanet, licenses) y la partida entera (SRecord: SaveData.parse y NetSanitize.sanitizeRecord),
	 * pasados por la red. Los del servidor de verdad (ServerEcon.sendFields, GameServer, ServerShip, ServerWorlds), tal cual; los de
	 * uno hostil (otro tipo, numeros negativos, listas sin fin), nada, sin lanzar: antes HashLink lanzaba al tomarlos y el juego se
	 * cerraba, o se quedaba parado (mejoras por encima de su tope, miles de abandonos o de sistemas desaparecidos)
	 */
	static function hostilePatchTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55185);
		clients = [];
		var p = add(new TestClient("Parche", secret(240)));
		p.tcp(55185);
		until(() -> p.welcome != null);
		p.client.send(CSetMode(false));
		p.client.send(CNewGame(false));
		until(() -> p.has(m -> m.match(SRecord(_))) && lastInv(p) != null);
		var ps = @:privateAccess server.sessionById(p.id);
		check("parches: partida nueva", ps != null && ps.record != null && ps.record.uni != null);
		var readers : Map<String, Dynamic -> Dynamic> = [
			"chests" => NetSanitize.chests, "storage" => NetSanitize.storage, "market" => NetSanitize.market, "special" => NetSanitize.special,
			"escorp" => NetSanitize.escorp, "main" => NetSanitize.mainPlanet, "licenses" => NetSanitize.licenses, "contracts" => NetSanitize.contracts,
		];
		// los que llegan desde n0, como los lee el juego: [clave, json, leido o null, excepcion]
		function taken( n0 : Int ) : Array<{ key : String, json : String, got : Dynamic, error : String }> {
			var out = [];
			for( i in n0...p.msgs.length ) switch( p.msgs[i] ) {
				case SPatch(k, j) if( readers.exists(k) ):
					var r = null, err = null;
					try r = readers.get(k)(haxe.Json.parse(j)) catch( e : Dynamic ) err = Std.string(e);
					out.push({ key : k, json : j, got : r, error : err });
				default:
			}
			return out;
		}

		// 1) los del servidor de verdad, con algo en cada campo
		var r = ps.record, u = r.uni;
		r.market = { time : 5, items : [{ key : "b" + Block.get(BRock).index, bought : 1.5, sold : 0. }] };
		r.special = { given : 3, done : false };
		var cslot = Contracts.slot();
		r.contracts = { slot : cslot, done : [1], abandoned : [], active : [{ block : "BRock", n : 50, reward : 20, given : 4, slot : cslot, index : 0 }] };
		r.upgrades = [EscorpUpgrades.ANOMALY_DETECTOR];
		r.upgradeLevels = new haxe.DynamicAccess<Int>();
		r.upgradeLevels.set(EscorpUpgrades.STORAGE_SLOTS, 2);
		r.upgradeLevels.set(EscorpUpgrades.BUOY, 4);
		r.upgradesOff = [];
		r.chests = [{ key : ShipChests.key(1, 2, 3), t : [{ k : Block.get(BRock).index, n : 5 }, null, null, null] }];
		StorageData.ensure(r).t[1] = { k : Block.get(BSoil).index, n : 7 };
		r.storage.charges = [{ c : 1, n : 2 }];
		u.mainTime = 1234.5;
		u.mainChanges = 1;
		if( u.abandoned == null ) u.abandoned = [];
		if( u.gone == null ) u.gone = [];
		var n0 = p.msgs.length;
		for( op in [EBuy, EDeliver, EGiveSpecial, EUpgrade, EEndTutorial, EMainPlanet] ) @:privateAccess server.worlds.econ.sendFields(ps, op);
		ps.send(SPatch("chests", ShipChests.toJson(r.chests)));
		ps.send(SPatch("storage", haxe.Json.stringify(StorageData.ensure(r))));
		ps.send(SPatch("licenses", haxe.Json.stringify({ licenses : u.licenses, main : u.main, abandoned : u.abandoned, gone : u.gone })));
		var real = 10;
		until(() -> taken(n0).length >= real);
		var got = taken(n0);
		var keys = [for( g in got ) g.key];
		var differ = [for( g in got ) if( g.error != null || g.got == null || canon(haxe.Json.parse(g.json)) != canon(haxe.Json.parse(haxe.Json.stringify(g.got))) ) g.key + " " + g.json];
		check("parches: los del servidor de verdad se toman tal cual", got.length == real && differ.length == 0 && keys.indexOf("chests") >= 0
			&& keys.indexOf("storage") >= 0 && keys.indexOf("market") >= 0 && keys.indexOf("special") >= 0 && keys.indexOf("escorp") >= 0
			&& keys.indexOf("main") >= 0 && keys.indexOf("licenses") >= 0 && keys.indexOf("contracts") >= 0, got.length + " " + keys.join(",") + " " + differ.join(" | "));

		// 2) los de un servidor hostil: nada (las cantinas: ninguna) y sin lanzar
		var ship = ShipChests.key(1, 2, 3);
		var far = [for( i in 0...140000 ) 100000 + i].join(","), chain = [for( i in 0...NetSanitize.GONE_MAX + 1 ) i == 0 ? 0 : ExpData.ExpOffline.SYSTEMS + i - 1].join(",");
		var hostile = [
			["chests", '[1]'], ["chests", '[{"key":"' + ship + '","t":[5]}]'], ["chests", '[{"key":"' + ship + '","t":[{"k":"x","n":1}]}]'], ["chests", '5'],
			["storage", '5'], ["storage", '{"t":"abc","charges":[]}'], ["storage", '{"t":[5],"charges":[]}'], ["storage", '{"t":[],"charges":[5]}'],
			["storage", '{"t":[],"charges":{"length":2000000000}}'],
			["market", '5'], ["market", '{"time":"x","items":[]}'], ["market", '{"time":0,"items":"x"}'], ["market", '{"time":0,"items":[5]}'],
			["special", '5'], ["special", '{"given":"x","done":false}'], ["contracts", '5'], ["contracts", '{"slot":"x","done":[]}'],
			["escorp", '{"upgrades":"x"}'], ["escorp", '{"levels":{"storage_slots":"x"}}'], ["escorp", '{"keepMain":"x"}'], ["escorp", '7'],
			["main", '5'], ["main", '{"main":"x"}'], ["main", '{"main":0,"mainTime":"x"}'], ["main", '{"main":-3}'],
			["licenses", '5'], ["licenses", '{"licenses":"x"}'], ["licenses", '{"licenses":["x"]}'], ["licenses", '{"abandoned":"x"}'],
			["licenses", '{"abandoned":{"length":1000000000}}'], ["licenses", '{"licenses":[-7],"main":0}'], ["licenses", '{"licenses":[0],"gone":[' + chain + ']}'],
		];
		n0 = p.msgs.length;
		for( h in hostile ) ps.send(SPatch(h[0], h[1]));
		until(() -> taken(n0).length >= hostile.length);
		got = taken(n0);
		var bad = [for( g in got ) if( g.error != null || (g.key == "chests" ? g.got != null && (g.got : Array<Dynamic>).length != 0 : g.got != null) ) g.key + " " + g.json.substr(0, 60)];
		check("parches: los de un servidor hostil no se toman", got.length == hostile.length && bad.length == 0, got.length + " " + bad.join(" | "));
		// las mejoras: solo el nivel fuera de su tope; los abandonos: una lista de numeros (solo se abandonan los del mapa: GalaxyApp)
		n0 = p.msgs.length;
		ps.send(SPatch("escorp", '{"upgrades":[],"levels":{"storage_slots":30000000,"buoy":4},"off":[],"keepMain":null}'));
		ps.send(SPatch("licenses", '{"licenses":[0],"main":0,"abandoned":[' + far + '],"gone":[]}'));
		// contratos en curso: como mucho los de un tablero (el panel hacia una linea por cada uno y se quedaba parado)
		ps.send(SPatch("contracts", '{"slot":' + cslot + ',"done":[],"abandoned":[],"active":['
			+ [for( i in 0...12000 ) '{"block":"BRock","n":50,"reward":20,"given":1,"slot":' + cslot + ',"index":' + (i % 3) + '}'].join(",") + ']}'));
		until(() -> taken(n0).length >= 3);
		got = taken(n0);
		check("parches: mejora por encima de su tope a 0, los demas niveles, abandonos y contratos en curso de un tablero", got.length == 3 && got[0].got != null
			&& !(got[0].got.levels : haxe.DynamicAccess<Int>).exists("storage_slots") && (got[0].got.levels : haxe.DynamicAccess<Int>).get("buoy") == 4
			&& got[1].got != null && (got[1].got.abandoned : Array<Int>).length == 140000
			&& got[2].got != null && (got[2].got.active : Array<Dynamic>).length == Contracts.config.count);

		// 3) una partida entera de un servidor hostil (SRecord), como la lee el juego: sin lo que no cabe en sus mensajes
		var fake : Dynamic = haxe.Json.parse(haxe.Json.stringify(r));
		fake.inv.t = [for( _ in 0...100000 ) null];
		fake.upgradeLevels = { storage_slots : 30000000 };
		fake.uni.gone = [for( i in 0...2000 ) i == 0 ? 0 : ExpData.ExpOffline.SYSTEMS + i - 1];
		fake.uni.licenses = [0, -7];
		fake.pz = 1e9;
		var n1 = p.msgs.length;
		ps.send(SRecord(NetZip.packString(haxe.Json.stringify(fake))));
		var rec : SaveData.SaveInfo = null, ok = false;
		until(() -> {
			for( i in n1...p.msgs.length ) switch( p.msgs[i] ) {
				case SRecord(d):
					rec = SaveData.parse(haxe.Json.parse(NetZip.unpackString(d, 64 << 20)), "multijoueur");
					ok = rec != null && NetSanitize.sanitizeRecord(rec);
				default:
			}
			rec != null;
		});
		check("parches: partida hostil (SRecord) acotada", ok && rec.inv.t.length == NetSanitize.SLOTS_MAX && !rec.upgradeLevels.exists("storage_slots")
			&& rec.uni.gone.length == 0 && rec.uni.licenses.join(",") == "0" && rec.px == -1 && rec.pz == -1);
		server.stop();
	}

	static function lastChest( c : TestClient ) : { ver : Int, t : Array<Null<{ k : Int, n : Int }>> } {
		var r = null;
		for( m in c.msgs ) switch( m ) { case SChest(_, _, _, ver, t, busy) if( busy == "" ): r = { ver : ver, t : t }; default: }
		return r;
	}

	/**
	 * Endurance (M8): robots en el planeta de uno, con 120 rocas y una cantina para todos, tiran, recogen (a la vez lo mismo),
	 * ordenan, mueven entre inventario y cantina, se desconectan y vuelven, al azar y sin esperar respuestas. Al final, el grand
	 * livre: rocas de los inventarios + la cantina + los sueltos y contenedores = 120, y ninguna pila vacia ni por encima de su
	 * maximo. Asi se ve que ni las carreras ni los mensajes viejos o repetidos crean o pierden nada.
	 */
	static function soakTest( dir : String, secs : Float, nbots : Int ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55091);
		clients = [];
		var rock = Block.get(BRock);
		var bots = [for( i in 0...nbots ) add(new TestClient("Bot" + i, secret(80 + i)))];
		for( b in bots ) b.tcp(55091);
		until(() -> Lambda.foreach(bots, b -> b.welcome != null), 10);
		// el propietario es el primero que llega (se conectan a la vez: no siempre Bot0) y empieza en creativo, donde tirar vacia
		// la casilla sin soltar nada (ServerItems.throwSlot): con el, las rocas que tiraba desaparecian y la cuenta fallaba
		for( b in bots ) if( b.role == Owner ) b.client.send(CSetMode(false));
		var survival = until(() -> Lambda.foreach(bots, b -> @:privateAccess server.sessionById(b.id).creative == false), 5);
		check("endurance: todos en supervivencia (tambien el propietario)", survival,
			[for( b in bots ) b.name + (b.role == Owner ? "(propietario)" : "") + (@:privateAccess server.sessionById(b.id).creative ? "=creativo" : "")].join(" "));
		for( b in bots ) b.client.send(CNewGame(false));
		until(() -> Lambda.foreach(bots, b -> b.has(m -> m.match(SRecord(_)))), 20);
		var pid = TutoSetup.PLANET;
		var owner = @:privateAccess server.sessionById(bots[0].id);
		var pub = server.db.pubOf(owner.uid);
		bots[0].client.send(CLand("", pid));
		var inst : PlanetInstance = null;
		until(() -> { inst = owner.instance; inst != null && inst.ready(); }, 40);
		// el planeta existe en el servidor desde el aterrizaje: ahora se abre
		for( i in 1...nbots ) bots[0].client.send(CInvite(pid, bots[i].id));
		until(() -> false, 0.3);
		for( i in 1...nbots ) bots[i].client.send(CLand(pub, pid));
		until(() -> Lambda.foreach(bots, b -> @:privateAccess server.sessionById(b.id).instance == inst), 20);
		var w = inst.world;
		var sp = w.spawnPoint();
		var st = { id : 0, x : sp.x, y : sp.y, z : sp.z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. };
		var cx = Std.int(sp.x) + 2, cy = Std.int(sp.y);
		var cz = w.topCollide(cx, cy);
		w.setBlock(cx, cy, cz, Block.get(BChest));
		var seqs = [for( _ in 0...nbots ) 1000];
		for( b in bots ) {
			b.client.send(CState(st));
			server.worlds.items.devGive(@:privateAccess server.sessionById(b.id), rock, 20);
		}
		var given = until(() -> Lambda.foreach(bots, b -> count(lastInv(b), rock.index) == 20), 10);
		check("endurance: cada robot empieza con 20 rocas en el planeta", given && Lambda.foreach(bots, b -> @:privateAccess server.sessionById(b.id).instance == inst),
			[for( b in bots ) b.name + "=" + count(lastInv(b), rock.index) + (@:privateAccess server.sessionById(b.id).instance == inst ? "" : "(fuera)")].join(" "));
		var actions = 0, reconnects = 0;
		var t0 = haxe.Timer.stamp();
		while( haxe.Timer.stamp() - t0 < secs ) {
			for( i in 0...nbots ) {
				var b = bots[i];
				var inv = lastInv(b);
				if( inv == null ) continue;
				var r = Math.random();
				var seq = ++seqs[i];
				if( r < 0.22 ) {
					var slots = [for( k in 0...inv.t.length ) if( inv.t[k] != null ) k + 1];
					if( slots.length > 0 ) {
						var s = slots[Std.random(slots.length)];
						b.client.send(CThrow(seq, s, 1 + Std.random(inv.t[s - 1].n)));
					}
				} else if( r < 0.5 ) {
					var ids = [for( id in loots(b).keys() ) id];
					if( ids.length > 0 ) b.client.send(CPick(seq, ids[Std.random(ids.length)]));
				} else if( r < 0.62 ) {
					var t = [for( s in inv.t ) s == null ? null : { k : s.k, n : s.n }];
					for( k in 0...t.length ) {
						var j = Std.random(t.length), x = t[k];
						t[k] = t[j];
						t[j] = x;
					}
					b.client.send(CInvLayout(seq, { t : t, charges : inv.charges }));
				} else if( r < 0.85 ) {
					var c = lastChest(b);
					if( c == null || Math.random() < 0.3 ) b.client.send(CChestOpen(cx, cy, cz));
					else {
						// pasar una pila de un lado al otro (sobre lo ultimo que sabe: si ya no vale, el servidor lo rechaza)
						var nc = [for( s in c.t ) s == null ? null : { k : s.k, n : s.n }];
						var ni = [for( s in inv.t ) s == null ? null : { k : s.k, n : s.n }];
						var from = Math.random() < 0.5 ? nc : ni, to = from == nc ? ni : nc;
						var fs = [for( k in 0...from.length ) if( from[k] != null ) k], ts = [for( k in 0...to.length ) if( to[k] == null ) k];
						if( fs.length > 0 && ts.length > 0 ) {
							var a = fs[Std.random(fs.length)], z = ts[Std.random(ts.length)];
							to[z] = from[a];
							from[a] = null;
							b.client.send(CChestMove(cx, cy, cz, c.ver, nc, { t : ni, charges : inv.charges }));
						}
						if( Math.random() < 0.2 ) b.client.send(CChestClose);
					}
				} else if( r < 0.87 ) {
					// se va y vuelve (lo que tenia pedido se pierde o llega tarde)
					b.client.close();
					clients.remove(b);
					var nb = add(new TestClient("Bot" + i, secret(80 + i)));
					nb.tcp(55091);
					bots[i] = nb;
					reconnects++;
					until(() -> nb.welcome != null, 5);
					nb.client.send(CLand(i == 0 ? "" : pub, pid));
					until(() -> @:privateAccess server.sessionById(nb.id) != null && @:privateAccess server.sessionById(nb.id).instance == inst, 5);
					nb.client.send(CState(st));
				}
				actions++;
			}
			until(() -> false, 0.01);
		}
		for( b in bots ) b.client.send(CChestClose);
		until(() -> false, 2);
		// el grand livre, en el servidor
		var total = 0, bad = [];
		inline function slotsOk( t : Array<Null<{ k : Int, n : Int }>>, where : String ) {
			for( s in t ) if( s != null ) {
				if( s.n <= 0 || s.n > Block.all[s.k].getMax(9999) ) bad.push(where + " " + s.k + "x" + s.n);
				if( s.k == rock.index ) total += s.n;
			}
		}
		for( b in bots ) {
			var s = @:privateAccess server.sessionById(b.id);
			if( s != null && s.record != null ) slotsOk(s.record.inv.t, "inv " + s.display);
		}
		for( k => c in inst.items.chests ) slotsOk(c, "cantina " + k);
		for( d in inst.items.drops ) {
			if( d.loot != null ) slotsOk(d.loot.t, "contenedor");
			else if( d.b == rock ) total += d.n;
		}
		if( total != 20 * nbots ) Sys.println("  cantinas " + [for( k => c in inst.items.chests ) k + ":" + count({ t : c, charges : [] }, rock.index)].join(",") + " sueltos " + [for( d in inst.items.drops ) d.b.k + "x" + d.n].join(","));
		check("endurance: " + actions + " acciones de " + nbots + " robots (" + reconnects + " reconexiones) en " + Std.int(secs) + " s, ni se crea ni se pierde nada",
			total == 20 * nbots && bad.length == 0, "rocas " + total + " de " + (20 * nbots) + (bad.length > 0 ? ", pilas raras: " + bad.join(", ") : ""));
		server.stop();
	}

	/**
	 * Kubes del editor del servidor: los .kube de su carpeta se leen sin el juego, se mandan en bruto a cada jugador al entrar
	 * (validos, del tamano exacto), sus bloques existen en el servidor (se pueden poner) y cada kube guarda su numero al volver a
	 * arrancar aunque se quite otro; un kube malformado se rechaza al leer el mensaje.
	 */
	/**
	 * Los bloques de los kubes del servidor (KubeCore.blocksFor) tienen los mismos indices en el servidor y en cada juego: un bloque
	 * de remplazo (SaveNames, una partida con bloques que esta version no conoce) va detras de los MAX kubes, que siguen seguidos
	 */
	/**
	 * La lista de planetas de la base (ServerDb.allPlanets) los da todos (antes, uno solo: cada request de HashLink cierra la
	 * anterior): con las 4 licencias de la aventura en planetas guardados, un jugador que no es gestionnaire no escanea otro.
	 */
	static function planetListTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55088);
		clients = [];
		// el primero es el propietario (todos los derechos: sin limite de licencias); la prueba va con el segundo
		var own = add(new TestClient("Otto", secret(90)));
		own.tcp(55088);
		until(() -> own.welcome != null);
		var l = add(new TestClient("Lia", secret(91)));
		l.tcp(55088);
		until(() -> l.welcome != null);
		l.client.send(CNewGame(false));
		until(() -> l.has(m -> m.match(SRecord(_))));
		var ls = @:privateAccess server.sessionById(l.id);
		server.db.begin();
		for( k in 0...Licenses.MAX ) server.db.putPlanet({ gkey : ls.uid + ":" + (900000 + k), owner : ls.uid, galaxy : ls.uid, pid : 900000 + k,
			seed : 1, biome : "BIMoon", size : 1, gen : gen.Generator.VERSION, shipAt : "", access : "" });
		server.db.commit();
		check("planetas: la base los da todos", server.db.allPlanets().length == Licenses.MAX, "" + server.db.allPlanets().length);
		l.client.send(CLand("", TutoSetup.PLANET));
		check("planetas: con las " + Licenses.MAX + " licencias usadas no se escanea otro", until(() -> l.has(m -> m.match(SPlanetLost("mp.land.denied"))))
			&& ls.instance == null);
		server.stop();
		clients = [];
	}

	/**
	 * Donde estan los demas en la lista de jugadores (NetPlayer.place, GameServer.placeFor): lo mismo para todos, sin "?" ni de
	 * quien es el planeta. Espacio, hangar y nave nodriza (estos dos los dice el cliente con CWhere) y en un planeta su bioma; solo
	 * quien tiene el planeta en su galaxia ve cual es ("|planeta", para GalaxyApp.playersOn)
	 */
	static function placesTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55086);
		clients = [];
		var a = add(new TestClient("Ana", secret(110)));
		a.tcp(55086);
		until(() -> a.welcome != null);
		var b = add(new TestClient("Ben", secret(111)));
		b.tcp(55086);
		until(() -> b.welcome != null);
		for( c in [a, b] ) {
			c.client.send(CNewGame(false));
			until(() -> c.has(m -> m.match(SRecord(_))));
		}
		check("lugares: en el espacio al empezar", until(() -> seenPlace(a, b.id) == "" && seenPlace(b, a.id) == ""), seenPlace(a, b.id));
		var pid = TutoSetup.PLANET;
		check("lugares: Ben aterriza en su planeta", lands(b) == true);
		var biome = @:privateAccess server.sessionById(b.id).instance.row.biome;
		check("lugares: Ana ve el tipo del planeta de Ben, no de quien es ni cual", until(() -> seenPlace(a, b.id) == biome), seenPlace(a, b.id));
		check("lugares: Ben ve en que planeta de su galaxia esta", until(() -> seenPlace(b, b.id) == biome + "|" + pid), seenPlace(b, b.id));
		b.client.send(CWhere(WHangar));
		check("lugares: Ben en el hangar (CWhere)", until(() -> seenPlace(a, b.id) == "H" && seenPlace(b, b.id) == "H|" + pid), seenPlace(a, b.id));
		var joins = joinsOf(a, b.id);
		b.client.send(CWhere(WHangar));
		until(() -> false, 0.3);
		check("lugares: el mismo CWhere otra vez no se manda a todos", joinsOf(a, b.id) == joins);
		b.client.send(CWhere(WNone));
		check("lugares: Ben sale del hangar a su planeta", until(() -> seenPlace(a, b.id) == biome), seenPlace(a, b.id));
		b.client.send(CTakeoff);
		check("lugares: Ben despega", until(() -> seenPlace(a, b.id) == "" && seenPlace(b, b.id) == ""), seenPlace(a, b.id));
		b.client.send(CWhere(WMother));
		check("lugares: Ben en la nave nodriza (CWhere)", until(() -> seenPlace(a, b.id) == "M" && seenPlace(b, b.id) == "M"), seenPlace(a, b.id));
		b.client.send(CWhere(WNone));
		check("lugares: Ben sale de la nodriza al espacio", until(() -> seenPlace(a, b.id) == ""), seenPlace(a, b.id));
		// Ben en el planeta de Ana (sin pasar por los accesos): Ana ve cual de los suyos es, Ben solo el tipo
		check("lugares: Ana aterriza en su planeta", lands(a) == true);
		var row = @:privateAccess server.sessionById(a.id).instance.row;
		@:privateAccess server.worlds.enterRow(server.sessionById(b.id), row);
		check("lugares: Ana ve a Ben en su planeta (playersOn)", until(() -> seenPlace(a, b.id) == row.biome + "|" + row.pid), seenPlace(a, b.id));
		check("lugares: Ben no ve cual es el planeta de Ana", until(() -> seenPlace(b, a.id) == row.biome && seenPlace(b, b.id) == row.biome), seenPlace(b, a.id));
		b.client.send(CWhere(WHangar));
		check("lugares: desde el hangar sigue en el planeta de Ana", until(() -> seenPlace(a, b.id) == "H|" + row.pid && seenPlace(b, b.id) == "H"), seenPlace(a, b.id));
		var w = new NetWriter();
		w.byte(Type.enumIndex(CWhere(WNone)));
		w.uint(ClientPlace.MAX + 1);
		check("lugares: CWhere fuera de rango rechazado", rejects(() -> Msg.decodeClient(w.getBytes())));
		server.stop();
		clients = [];
	}

	/**
	 * c pide Rejoindre al jugador target (CStaffJoin): ok con el planeta (SPlanetData; rights, sus derechos alli; spot, el sitio a pie
	 * junto a el que ha llegado antes, SJoinSpot), no con SPlanetLost (reason)
	 */
	static function staffJoins( c : TestClient, target : Int ) : StaffJoinResult {
		var from = c.msgs.length;
		c.client.send(CStaffJoin(target));
		var r : StaffJoinResult = { ok : null, rights : -1, reason : "", spot : null, early : false };
		until(() -> {
			for( i in from...c.msgs.length ) switch( c.msgs[i] ) {
				case SJoinSpot(x, y, z, yaw): r.spot = { x : x, y : y, z : z, yaw : yaw }; r.early = r.ok == null;
				case SPlanetData(_, _, _, _, _, _, _, _, _, rights): r.ok = true; r.rights = rights;
				case SPlanetLost(reason): r.ok = false; r.reason = reason;
				default:
			}
			r.ok != null;
		}, 10);
		return r;
	}

	/** el ultimo SJoinSpot que le ha llegado a c desde el mensaje from (null: ninguno) */
	static function joinSpotSince( c : TestClient, from : Int ) : JoinSpotSeen {
		var r : JoinSpotSeen = null;
		for( i in from...c.msgs.length ) switch( c.msgs[i] ) { case SJoinSpot(x, y, z, yaw): r = { x : x, y : y, z : z, yaw : yaw }; default: }
		return r;
	}

	/** distancia en el plano con la vuelta del planeta */
	static function planeDist( size : Int, ax : Float, ay : Float, bx : Float, by : Float ) : Float {
		inline function d( u : Float, v : Float ) {
			var r = Math.abs(u - v) % size;
			return r > size * 0.5 ? size - r : r;
		}
		var dx = d(ax, bx), dy = d(ay, by);
		return Math.sqrt(dx * dx + dy * dy);
	}

	/**
	 * suelo seco cerca de (x0, y0) (en espiral): la columna y las de alrededor (5x5) con aire en los pies y la cabeza, suelo firme sin
	 * liquido ni dano y la misma altura (1 de diferencia como mucho). El punto de aparicion del planeta de las pruebas esta en un mar
	 * poco profundo: alli el unico sitio es en el agua
	 */
	static function dryGround( w : WorldData, x0 : Int, y0 : Int ) : { x : Int, y : Int, z : Int } {
		var size = w.size;
		for( r in 0...80 )
			for( dy in -r...r + 1 )
				for( dx in -r...r + 1 ) {
					if( Math.abs(dx) != r && Math.abs(dy) != r ) continue;
					var x = (((x0 + dx) % size) + size) % size, y = (((y0 + dy) % size) + size) % size;
					var z = w.topCollide(x, y);
					var ok = true;
					for( ey in -2...3 )
						for( ex in -2...3 ) {
							var zz = w.topCollide(x + ex, y + ey);
							var g = w.block(x + ex, y + ey, zz - 1);
							if( Math.abs(zz - z) > 1 || w.block(x + ex, y + ey, zz) != null || w.block(x + ex, y + ey, zz + 1) != null || g == null
								|| g.hasFlag(BFLiquid) || DeathCause.damageOf(g) > 0 ) ok = false;
						}
					if( ok ) return { x : x, y : y, z : z };
				}
		return null;
	}

	/**
	 * Rejoindre: sp es un buen sitio a pie junto a (x, y, z) en w: a 1.5..6 bloques (no encima), a 4 de altura como mucho, el cuerpo
	 * fuera de los bloques, suelo firme debajo, sin liquido ni nada que haga dano, y mirando hacia alli. Mirado aqui sin StaffSpot
	 */
	static function goodSpot( w : WorldData, sp : JoinSpotSeen, x : Float, y : Float, z : Float ) : Bool {
		var why = spotIssue(w, sp, x, y, z);
		if( why != "" ) Sys.println("     sitio: " + why);
		return why == "";
	}

	/** lo que le falta a sp para ser un buen sitio junto a (x, y, z) (goodSpot); "" si nada */
	static function spotIssue( w : WorldData, sp : JoinSpotSeen, x : Float, y : Float, z : Float ) : String {
		if( sp == null ) return "ninguno";
		var size = w.size;
		var ix = Math.floor(sp.x), iy = Math.floor(sp.y), iz = Math.floor(sp.z);
		var floor = w.block(ix, iy, iz - 1), feet = w.block(ix, iy, iz), head = w.block(ix, iy, iz + 1);
		inline function bad( b : Block ) return b != null && (b.hasFlag(BFLiquid) || b.hasFlag(BFIsLava) || DeathCause.damageOf(b) > 0);
		var h = planeDist(size, sp.x, sp.y, x, y);
		// mira hacia el: el angulo entre su yaw y la direccion hacia (x, y)
		inline function wrapD( v : Float ) { v %= size; return v > size * 0.5 ? v - size : v < -size * 0.5 ? v + size : v; }
		var dx = wrapD(x - sp.x), dy = wrapD(y - sp.y);
		var facing = (Math.cos(sp.yaw) * dx + Math.sin(sp.yaw) * dy) / Math.max(0.001, Math.sqrt(dx * dx + dy * dy));
		return !(h >= 1.5 && h <= 6) ? "a " + h + " en el plano"
			: Math.abs(sp.z - z) > 4 ? "a " + (sp.z - z) + " de altura"
			: !(sp.x >= 0 && sp.x < size && sp.y >= 0 && sp.y < size) ? "fuera del mundo"
			: floor == null || !floor.collide ? "sin suelo"
			: bad(floor) || bad(feet) || bad(head) ? "liquido o dano (" + [for( b in [floor, feet, head] ) b == null ? "-" : Std.string(b.k)].join(" / ") + ")"
			: w.collidePoint(sp.x, sp.y, sp.z + 0.1) || w.collidePoint(sp.x, sp.y, sp.z + 1.0) || w.collidePoint(sp.x, sp.y, sp.z + 1.7) ? "dentro de un bloque"
			: facing <= 0.95 ? "no mira hacia alli (" + facing + ")"
			: !eyesMeet(w, sp.x, sp.y, sp.z, x, y, z) ? "no se ven (algo entre los dos)"
			: "";
	}

	/** de los ojos (1.5 sobre los pies) de quien esta en a a los de quien esta en b no hay nada con colision (cada 0.1 bloques) */
	static function eyesMeet( w : WorldData, ax : Float, ay : Float, az : Float, bx : Float, by : Float, bz : Float ) : Bool {
		var size = w.size;
		inline function wrapD( v : Float ) { v %= size; return v > size * 0.5 ? v - size : v < -size * 0.5 ? v + size : v; }
		var dx = wrapD(bx - ax), dy = wrapD(by - ay), dz = bz - az;
		var n = Math.ceil(Math.sqrt(dx * dx + dy * dy + dz * dz) / 0.1);
		for( i in 1...n ) {
			var t = i / n;
			var x = ax + dx * t, y = ay + dy * t;
			if( w.collidePoint(((x % size) + size) % size, ((y % size) + size) % size, az + 1.5 + dz * t) ) return false;
		}
		return true;
	}

	/**
	 * Rejoindre (CStaffJoin): un moderador va al planeta de un jugador sin tener acceso y solo mira; un administrador, con todo (rompe);
	 * en uno de su galaxia, como su propietario. No: un jugador, ni a quien esta en el espacio o en el hangar (el que lo pide vuelve al
	 * espacio: su juego ya habia dejado donde estaba). Deja el planeta en el que estaba; el equipo que ha venido se queda aunque el
	 * propietario cambie los accesos y, destituido, sale. Al despegar, en el espacio, y su partida tambien (no en el planeta del otro)
	 */
	static function staffJoinTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55100);
		clients = [];
		// el primero es el administrador (propietario del servidor)
		var ad = add(new TestClient("Ada", secret(120)));
		var mo = add(new TestClient("Moe", secret(121)));
		var pl = add(new TestClient("Pia", secret(122)));
		var jo = add(new TestClient("Jon", secret(123)));
		for( c in [ad, mo, pl, jo] ) {
			c.tcp(55100);
			until(() -> c.welcome != null);
			c.client.send(CNewGame(false));
			until(() -> c.has(m -> m.match(SRecord(_))));
		}
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		ad.client.send(CAdmin(APromote, mo.id, ""));
		check("rejoindre: Ada administradora, Moe moderador", until(() -> sess(mo).role == Manager) && sess(ad).role == Owner && sess(jo).role == Player);
		// Pia en el espacio: no
		var r = staffJoins(ad, pl.id);
		check("rejoindre: a quien esta en el espacio, no (y vuelve al espacio)", r.ok == false && r.reason == "mp.goto.gone" && sess(ad).instance == null, Std.string(r));
		check("rejoindre: Pia aterriza en su planeta", lands(pl) == true);
		var pinst = sess(pl).instance;
		check("rejoindre: su planeta se genera", until(() -> pinst.ready(), 30));
		var pid = pinst.row.pid;
		var w = pinst.world;
		var sp = w.spawnPoint();
		var tx = Std.int(sp.x), ty = Std.int(sp.y), tz = w.topCollide(tx, ty) - 1;
		var tb = w.block(tx, ty, tz);
		function st( x : Float, y : Float, z : Float ) : NetState
			return { id : 0, x : x, y : y, z : z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. };
		// donde anda Pia y donde esta el rayo de su nave: en suelo seco
		var dry = dryGround(w, tx, ty), beam = dry == null ? null : dryGround(w, dry.x + 7, dry.y + 3);
		check("rejoindre: suelo seco en su planeta", dry != null && beam != null);
		// un jugador: no, y vuelve al espacio desde su planeta
		check("rejoindre: Jon aterriza en su planeta", lands(jo) == true);
		r = staffJoins(jo, pl.id);
		check("rejoindre: un jugador no puede", r.ok == false && r.reason == "mp.admin.denied" && sess(jo).instance == null && pinst.players.indexOf(sess(jo)) < 0, Std.string(r));
		// Pia a bordo de su nave, con su rayo en (bx, by) (CShipOffset: la nave, sin la entrada): se llega al pie del rayo, por donde baja
		var entry = ShipData.load(ShipData.current(sess(pl).record)).entry;
		var bx = beam.x, by = beam.y, bz = beam.z;
		pl.client.send(CShipOffset(bx - entry.x, by - entry.y));
		pl.client.send(CState(st(bx + 1.5, by + 0.5, WorldData.SHIP_Z + 1)));
		until(() -> sess(pl).pos != null && sess(pl).pos.z > WorldData.SHIP_Z);
		r = staffJoins(mo, pl.id);
		check("rejoindre: Pia en su nave, el moderador llega a pie al pie de su rayo", r.ok == true && r.early && goodSpot(w, r.spot, bx + 0.5, by + 0.5, bz),
			Std.string(r) + " rayo " + bx + "," + by + "," + bz);
		// Pia en su hangar (desde su nave en el planeta): igual, junto a su nave, donde vuelve
		pl.client.send(CWhere(WHangar));
		until(() -> sess(pl).clientPlace == WHangar);
		r = staffJoins(mo, pl.id);
		check("rejoindre: Pia en el hangar, el moderador llega junto a su nave", r.ok == true && sess(mo).instance == pinst
			&& goodSpot(w, r.spot, bx + 0.5, by + 0.5, bz), Std.string(r));
		pl.client.send(CWhere(WNone));
		until(() -> sess(pl).clientPlace == WNone);
		// Pia baja a pie: alli la buscan
		pl.client.send(CState(st(dry.x + 0.5, dry.y + 0.5, dry.z)));
		until(() -> sess(pl).pos != null && sess(pl).pos.z < WorldData.SHIP_Z);
		// el moderador sin acceso: solo mira
		r = staffJoins(mo, pl.id);
		var ms = sess(mo);
		check("rejoindre: el moderador va al planeta de Pia, de visita", r.ok == true && r.rights == (REnter : Int) | (RVisitor : Int)
			&& ms.instance == pinst && pinst.players.indexOf(ms) >= 0 && ms.staffJoin == pinst.key, Std.string(r));
		check("rejoindre: llega a pie junto a Pia, mirandola (antes que el terreno)", r.early && goodSpot(w, r.spot, dry.x + 0.5, dry.y + 0.5, dry.z), Std.string(r));
		check("rejoindre: Pia lo ve en su planeta", until(() -> seenPlace(pl, mo.id) == pinst.row.biome + "|" + pid), seenPlace(pl, mo.id));
		check("rejoindre: su partida sigue en su galaxia (en el espacio)", ms.record.uni.space == true);
		mo.client.send(CState({ id : 0, x : tx + 0.5, y : ty + 0.5, z : tz + 1, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		until(() -> false, 0.2);
		mo.client.send(CBreak(70, tx, ty, tz, tb.index));
		check("rejoindre: el moderador no rompe", until(() -> result(mo, 70) != null) && result(mo, 70) == false && w.block(tx, ty, tz) == tb);
		// el propietario cambia los accesos: el moderador se queda (rightsIn)
		var lost = noticeLost(mo);
		pl.client.send(CAccess(pid, false));
		until(() -> pl.has(m -> m.match(SAccess(_, _, _))));
		until(() -> false, 0.3);
		check("rejoindre: cambiar los accesos no lo echa", ms.instance == pinst && ms.rights == (REnter : Int) | (RVisitor : Int) && noticeLost(mo) == lost);
		// despega: al espacio, y su partida tambien
		mo.client.send(CTakeoff);
		check("rejoindre: al despegar, en el espacio", until(() -> ms.instance == null && seenPlace(pl, mo.id) == "") && ms.staffJoin == null
			&& ms.record.uni.space == true && pinst.players.indexOf(ms) < 0, seenPlace(pl, mo.id));
		// el administrador (desde su planeta: lo deja) con todo
		check("rejoindre: Ada aterriza en su planeta", lands(ad) == true);
		var as = sess(ad), ainst = as.instance;
		r = staffJoins(ad, pl.id);
		check("rejoindre: el administrador va al planeta de Pia, con todo (como un invitado)", r.ok == true && r.rights == Rights.EXPLORER
			&& as.instance == pinst && ainst.players.indexOf(as) < 0 && as.record.uni.space == true, Std.string(r));
		check("rejoindre: el administrador tambien llega junto a Pia", goodSpot(w, r.spot, dry.x + 0.5, dry.y + 0.5, dry.z), Std.string(r));
		ad.client.send(CState({ id : 0, x : tx + 0.5, y : ty + 0.5, z : tz + 1, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		until(() -> false, 0.2);
		ad.client.send(CBreak(71, tx, ty, tz, tb.index));
		check("rejoindre: el administrador rompe", until(() -> result(ad, 71) != null) && result(ad, 71) == true && w.block(tx, ty, tz) != tb);
		// otra vez el moderador; destituido, sale
		r = staffJoins(mo, pl.id);
		check("rejoindre: el moderador vuelve", r.ok == true && ms.instance == pinst, Std.string(r));
		lost = noticeLost(mo);
		ad.client.send(CAdmin(ADemote, mo.id, ""));
		check("rejoindre: destituido, sale del planeta", until(() -> noticeLost(mo) > lost && ms.instance == null) && ms.role == Player);
		// en uno de su galaxia (Pia en el planeta de Ada): como su propietario
		ad.client.send(CTakeoff);
		until(() -> as.instance == null);
		@:privateAccess server.worlds.enterRow(sess(pl), ainst.row);
		r = staffJoins(ad, pl.id);
		check("rejoindre: en un planeta de su galaxia, como su propietario", r.ok == true && r.rights == Rights.ALL && as.instance == ainst
			&& as.record.uni.space != true && as.record.uni.planetId == ainst.row.pid, Std.string(r));
		server.stop();
		clients = [];
	}

	/**
	 * Rejoindre, el sitio a pie (StaffSpot, SJoinSpot): en una cueva, en la misma cueva (no en la superficie); encerrado sin sitio,
	 * en su nave como antes, y si al llegar el jugador ya tiene sitio, alli. Si el jugador se va lejos mientras carga el planeta, al
	 * llegar otra vez junto a el; el anti-triche no cuenta ni corrige nada de eso. Un administrador invisible llega igual, sin verse
	 */
	static function staffJoinSpotTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55114);
		clients = [];
		var ad = add(new TestClient("Ada", secret(140)));
		var mo = add(new TestClient("Moe", secret(141)));
		var pl = add(new TestClient("Pia", secret(142)));
		for( c in [ad, mo, pl] ) {
			c.tcp(55114);
			until(() -> c.welcome != null);
			c.client.send(CNewGame(false));
			until(() -> c.has(m -> m.match(SRecord(_))));
		}
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		ad.client.send(CAdmin(APromote, mo.id, ""));
		until(() -> sess(mo).role == Manager);
		// Moe en aventura: el anti-triche le mira
		if( sess(mo).creative ) {
			mo.client.send(CSetMode(false));
			until(() -> !sess(mo).creative);
		}
		check("sitio: Pia aterriza en su planeta", lands(pl) == true);
		var pinst = sess(pl).instance;
		check("sitio: su planeta se genera", until(() -> pinst.ready(), 30));
		var w = pinst.world, size = w.size;
		var ms = sess(mo), ps = sess(pl);
		function st( x : Float, y : Float, z : Float ) : NetState
			return { id : 0, x : x, y : y, z : z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. };
		// Pia se pone en (x, y, z) (sin el anti-triche: no es lo que se mira)
		function piaAt( x : Float, y : Float, z : Float ) {
			var on = server.cheat.enabled;
			server.cheat.enabled = false;
			pl.client.send(CState(st(x, y, z)));
			until(() -> ps.pos != null && Math.abs(ps.pos.x - x) < 0.01 && Math.abs(ps.pos.y - y) < 0.01 && Math.abs(ps.pos.z - z) < 0.01);
			server.cheat.enabled = on;
		}
		// A y B: suelo seco, lejos el uno del otro (mas que ServerWorlds.REJOIN)
		var sp = w.spawnPoint();
		var da = dryGround(w, Std.int(sp.x), Std.int(sp.y));
		var db = da == null ? null : dryGround(w, da.x + 2, da.y + 14);
		check("sitio: suelo seco en A y B, lejos", da != null && db != null && planeDist(size, da.x, da.y, db.x, db.y) > 8);
		var ax = da.x, ay = da.y, az = da.z;

		// una cueva: una sala de 5x5x3 dentro de roca, 12 bloques bajo la superficie; y un agujero de 1x1x2 encerrado al lado
		var rock = Block.get(BRock);
		var cx = (ax + 12) % size, cy = ay, top = w.topCollide(cx, cy);
		var floorZ = top - 12;
		for( dx in -4...5 ) for( dy in -4...5 ) for( z in floorZ - 2...floorZ + 6 ) w.setBlock(cx + dx, cy + dy, z, rock);
		for( dx in -2...3 ) for( dy in -2...3 ) for( z in floorZ...floorZ + 3 ) w.setBlock(cx + dx, cy + dy, z, null);
		for( z in floorZ...floorZ + 2 ) w.setBlock(cx + 3, cy + 3, z, null);
		piaAt(cx + 0.5, cy + 0.5, floorZ);
		var r = staffJoins(mo, pl.id);
		var inRoom = r.spot != null && Math.floor(r.spot.z) == floorZ && planeDist(size, r.spot.x, r.spot.y, cx + 0.5, cy + 0.5) <= 3;
		check("sitio: en una cueva, en la misma sala (no en la superficie)", r.ok == true && inRoom && goodSpot(w, r.spot, cx + 0.5, cy + 0.5, floorZ),
			Std.string(r) + " sala " + cx + "," + cy + "," + floorZ);
		mo.client.send(CTakeoff);
		until(() -> ms.instance == null);

		// encerrada (1x1x2): sin sitio, en su nave como antes; al llegar Moe, Pia ya ha salido: entonces alli
		piaAt(cx + 3.5, cy + 3.5, floorZ);
		r = staffJoins(mo, pl.id);
		check("sitio: encerrada, sin sitio (en su nave, como antes)", r.ok == true && r.spot == null && ms.instance == pinst, Std.string(r));
		server.cheat.enabled = true;
		server.cheat.counts = new Map();
		piaAt(ax + 0.5, ay + 0.5, az);
		var from = mo.msgs.length;
		mo.client.send(CState(st(ax + 0.5, ay + 0.5, WorldData.SHIP_Z + 2)));
		check("sitio: al llegar (en su nave), a pie junto a Pia que ha salido", until(() -> joinSpotSince(mo, from) != null)
			&& goodSpot(w, joinSpotSince(mo, from), ax + 0.5, ay + 0.5, az), Std.string(joinSpotSince(mo, from)));
		var s2 = joinSpotSince(mo, from);
		if( s2 != null ) {
			mo.client.send(CState(st(s2.x, s2.y, s2.z)));
			until(() -> ms.pos != null && ms.pos.z < WorldData.SHIP_Z);
		}
		check("sitio: el anti-triche lo deja bajar alli", s2 != null && ms.pos != null && planeDist(size, ms.pos.x, ms.pos.y, s2.x, s2.y) < 0.01
			&& !mo.has(m -> m.match(SCorrect(_, _, _, _))), Std.string(ms.pos));
		mo.client.send(CTakeoff);
		until(() -> ms.instance == null);

		// Pia en A; se va a B (lejos) mientras Moe carga el planeta: al llegar Moe (en su sitio junto a A), otro junto a B
		var bx = db.x, by = db.y, bz = db.z;
		r = staffJoins(mo, pl.id);
		var s1 = r.spot;
		check("sitio: junto a Pia (A)", r.ok == true && goodSpot(w, s1, ax + 0.5, ay + 0.5, az), Std.string(r));
		piaAt(bx + 0.5, by + 0.5, bz);
		from = mo.msgs.length;
		if( s1 != null ) mo.client.send(CState(st(s1.x, s1.y, s1.z)));
		check("sitio: al llegar, otra vez junto a Pia, que se ha ido (B)", until(() -> joinSpotSince(mo, from) != null)
			&& goodSpot(w, joinSpotSince(mo, from), bx + 0.5, by + 0.5, bz), Std.string(joinSpotSince(mo, from)) + " B " + bx + "," + by + "," + bz);
		s2 = joinSpotSince(mo, from);
		// un estado de antes de aplicarlo (en camino): no cuenta; luego alli
		if( s1 != null ) mo.client.send(CState(st(s1.x + 0.2, s1.y, s1.z)));
		until(() -> false, 0.3);
		var before = ms.pos;
		if( s2 != null ) mo.client.send(CState(st(s2.x, s2.y, s2.z)));
		check("sitio: el anti-triche espera a que llegue alli y no cuenta nada", s1 != null && s2 != null && before != null
			&& planeDist(size, before.x, before.y, s1.x, s1.y) < 0.01
			&& until(() -> ms.pos != null && planeDist(size, ms.pos.x, ms.pos.y, s2.x, s2.y) < 0.01)
			&& Lambda.count([for( v in server.cheat.counts ) v], v -> v > 0) == 0 && !mo.has(m -> m.match(SCorrect(_, _, _, _))) && !mo.notice("ac.denied"),
			[for( k => v in server.cheat.counts ) k + " " + v].join(", ") + " " + Std.string(ms.pos));
		// el juego lo aplica tarde: pasado RESEND vale donde estaba (junto a B), y despues salta alli (junto a A): no cuenta (LATE)
		mo.client.send(CTakeoff);
		until(() -> ms.instance == null);
		r = staffJoins(mo, pl.id);
		var s3 = r.spot;
		piaAt(ax + 0.5, ay + 0.5, az);
		from = mo.msgs.length;
		if( s3 != null ) mo.client.send(CState(st(s3.x, s3.y, s3.z)));
		var moved = until(() -> joinSpotSince(mo, from) != null);
		var s4 = joinSpotSince(mo, from);
		for( _ in 0...10 ) {
			if( s3 != null ) mo.client.send(CState(st(s3.x, s3.y, s3.z)));
			until(() -> false, 0.2);
		}
		if( s4 != null ) mo.client.send(CState(st(s4.x, s4.y, s4.z)));
		check("sitio: lo aplica pasado RESEND (vale donde estaba) y salta despues alli: el anti-triche no cuenta nada", moved && s3 != null
			&& s4 != null && until(() -> ms.pos != null && planeDist(size, ms.pos.x, ms.pos.y, s4.x, s4.y) < 0.01)
			&& Lambda.count([for( v in server.cheat.counts ) v], v -> v > 0) == 0 && !mo.has(m -> m.match(SCorrect(_, _, _, _))),
			[for( k => v in server.cheat.counts ) k + " " + v].join(", ") + " " + Std.string(ms.pos));
		// Pia no se mueve: al llegar, nada mas
		mo.client.send(CTakeoff);
		until(() -> ms.instance == null);
		r = staffJoins(mo, pl.id);
		from = mo.msgs.length;
		if( r.spot != null ) mo.client.send(CState(st(r.spot.x, r.spot.y, r.spot.z)));
		until(() -> false, 0.4);
		check("sitio: Pia no se ha ido, no se le mueve al llegar", r.ok == true && r.spot != null && joinSpotSince(mo, from) == null
			&& ms.pos != null && planeDist(size, ms.pos.x, ms.pos.y, r.spot.x, r.spot.y) < 0.01, Std.string(r));
		server.cheat.enabled = false;

		// desde donde se la vea: en una plataforma en el cielo, Pia dentro de un muro de 2 de alto con una sola abertura, y delante una
		// zanja (sin suelo a 2 y 3 bloques): las celdas a 2 bloques solo estan detras del muro; se elige una a 4, por la abertura
		var hx = (ax + 20) % size, hy = ay, hz = 110;
		var high = 0;
		for( dx in -7...8 ) for( dy in -7...8 ) high = Std.int(Math.max(high, w.topCollide((hx + dx + size) % size, (hy + dy + size) % size)));
		check("sitio: el cielo libre para la plataforma", high < hz - 14, "" + high);
		for( dx in -6...7 ) for( dy in -6...7 ) w.setBlock(hx + dx, hy + dy, hz - 1, rock);
		for( dx in -1...2 ) for( dy in -1...2 ) if( (dx != 0 || dy != 0) && !(dx == 1 && dy == 0) ) for( z in hz...hz + 2 ) w.setBlock(hx + dx, hy + dy, z, rock);
		for( dx in 2...4 ) for( dy in -6...7 ) w.setBlock(hx + dx, hy + dy, hz - 1, null);
		piaAt(hx + 0.5, hy + 0.5, hz);
		mo.client.send(CTakeoff);
		until(() -> ms.instance == null);
		r = staffJoins(mo, pl.id);
		check("sitio: desde donde se la ve (por la abertura, a 4), no detras del muro a 2", r.ok == true && r.spot != null
			&& Math.floor(r.spot.x) == (hx + 4) % size && eyesMeet(w, r.spot.x, r.spot.y, r.spot.z, hx + 0.5, hy + 0.5, hz)
			&& Math.abs(r.spot.z - hz) < 0.1, Std.string(r) + " centro " + hx + "," + hy + "," + hz);
		piaAt(bx + 0.5, by + 0.5, bz);

		// un administrador invisible (en creativo) tambien llega junto a ella, y ella no lo ve
		var as = sess(ad);
		ad.client.send(CSetMode(true));
		until(() -> as.creative);
		ad.client.send(CHide(true));
		until(() -> as.hidden);
		pl.msgs = [];
		r = staffJoins(ad, pl.id);
		check("sitio: invisible, llega junto a Pia", r.ok == true && as.instance == pinst && goodSpot(w, r.spot, bx + 0.5, by + 0.5, bz), Std.string(r));
		if( r.spot != null ) ad.client.send(CState(st(r.spot.x, r.spot.y, r.spot.z)));
		until(() -> false, 0.4);
		check("sitio: Pia no lo ve llegar", statesOf(pl, ad.id) == 0 && seenPlace(pl, ad.id) != pinst.row.biome
			&& !pl.has(m -> switch( m ) { case STalk(id, _, _, _): id == ad.id; default: false; }));
		// un sitio fuera del mundo (servidor roto u hostil): el cliente no lo lee
		for( bad in [[-1., 5., 5.], [5., 5000., 5.], [5., 5., 600.]] ) {
			var nw = new NetWriter();
			nw.byte(Type.enumIndex(SJoinSpot(0, 0, 0, 0)));
			nw.float(bad[0]); nw.float(bad[1]); nw.float(bad[2]); nw.float(0);
			check("sitio: SJoinSpot fuera del mundo rechazado " + bad, rejects(() -> Msg.decodeServer(nw.getBytes())));
		}
		server.stop();
		clients = [];
	}

	/**
	 * c escribe /join name en el chat (CJoinByName): lo primero que contesta el servidor (una linea "cmd.*", SJoinGo o SJoinSpot) y,
	 * un momento despues, si tambien le ha llegado un terreno (no debe: /join no carga nada, va con Rejoindre)
	 */
	static function joinCmd( c : TestClient, name : String ) : JoinCmdResult {
		var from = c.msgs.length;
		c.client.send(CJoinByName(name));
		var r : JoinCmdResult = { notice : null, args : null, go : -1, spot : null, planet : false };
		function scan() {
			for( i in from...c.msgs.length ) switch( c.msgs[i] ) {
				case SNotice(k, a) if( StringTools.startsWith(k, "cmd.") && r.notice == null ): r.notice = k; r.args = a;
				case SJoinGo(t): r.go = t;
				case SJoinSpot(x, y, z, yaw): r.spot = { x : x, y : y, z : z, yaw : yaw };
				case SPlanetData(_, _, _, _, _, _, _, _, _, _): r.planet = true;
				default:
			}
		}
		until(() -> { scan(); r.notice != null || r.go >= 0 || r.spot != null; });
		until(() -> false, 0.2);
		scan();
		return r;
	}

	/**
	 * /join pseudo del chat (CJoinByName, ServerWorlds.joinByName): solo un administrador; a un moderador o un jugador el servidor
	 * contesta "cmd.adminonly" (el moderador sigue con Rejoindre). El pseudo sin mayusculas ni acentos; varios asi, la lista, salvo si
	 * uno lo lleva tal cual. Nadie conectado, uno mismo, el otro en el espacio, la nodriza o invisible (en ningun planeta) o el que lo
	 * pide en el hangar: una linea. En otro planeta, SJoinGo y despues Rejoindre (CStaffJoin) como siempre; en el mismo, a pie junto a
	 * el sin terreno (SJoinSpot) y sin que el anti-triche cuente nada; con el otro en su hangar, junto a su nave
	 */
	static function joinCommandTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55121);
		clients = [];
		var ad = add(new TestClient("Ada", secret(160)));
		var mo = add(new TestClient("Moe", secret(161)));
		var pl = add(new TestClient("Pia", secret(162)));
		var jo = add(new TestClient("Jon", secret(163)));
		var z1 = add(new TestClient("Zoé", secret(164)));
		var z2 = add(new TestClient("zoe", secret(165)));
		var le = add(new TestClient("Léa", secret(166)));
		for( c in [ad, mo, pl, jo, z1, z2, le] ) {
			c.tcp(55121);
			until(() -> c.welcome != null);
			c.client.send(CNewGame(false));
			until(() -> c.has(m -> m.match(SRecord(_))));
		}
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		ad.client.send(CAdmin(APromote, mo.id, ""));
		check("/join: Ada administradora, Moe moderador", until(() -> sess(mo).role == Manager) && sess(ad).role == Owner && sess(jo).role == Player);
		check("/join: los pseudos Zoé y zoe, los dos", sess(z1).display == "Zoé" && sess(z2).display == "zoe", sess(z1).display + " / " + sess(z2).display);
		// Ada en aventura: el anti-triche la mira
		if( sess(ad).creative ) {
			ad.client.send(CSetMode(false));
			until(() -> !sess(ad).creative);
		}
		check("/join: Pia aterriza en su planeta", lands(pl) == true);
		var pinst = sess(pl).instance;
		check("/join: su planeta se genera", until(() -> pinst.ready(), 30));

		// derechos
		var r = joinCmd(mo, "Pia");
		check("/join: un moderador no puede (linea)", r.notice == "cmd.adminonly" && r.go < 0 && r.spot == null && sess(mo).instance == null, Std.string(r));
		r = joinCmd(jo, "Pia");
		check("/join: un jugador no puede (linea)", r.notice == "cmd.adminonly" && r.go < 0 && r.spot == null, Std.string(r));
		// los que no se pueden: una linea y nada mas
		r = joinCmd(ad, "Nadie");
		check("/join: nadie conectado con ese pseudo", r.notice == "cmd.join.offline" && r.args[0] == "Nadie" && r.go < 0, Std.string(r));
		r = joinCmd(ad, "ada");
		check("/join: a uno mismo, no", r.notice == "cmd.join.self", Std.string(r));
		r = joinCmd(ad, "ZOE");
		check("/join: varios con ese pseudo sin mayusculas ni acentos: la lista", r.notice == "cmd.join.many" && r.args[0].indexOf("Zoé") >= 0
			&& r.args[0].indexOf("zoe") >= 0, Std.string(r));
		r = joinCmd(ad, "Zoé");
		check("/join: el que lo lleva tal cual (en el espacio: en ningun planeta)", r.notice == "cmd.join.noplanet" && r.args[0] == "Zoé", Std.string(r));
		for( n in ["LEA", "LÉA", "lea"] ) {
			r = joinCmd(ad, n);
			check("/join: sin mayusculas ni acentos (" + n + ": Léa)", r.notice == "cmd.join.noplanet" && r.args[0] == "Léa", Std.string(r));
		}
		le.client.send(CWhere(WMother));
		until(() -> sess(le).clientPlace == WMother);
		r = joinCmd(ad, "léa");
		check("/join: en la nave nodriza, en ningun planeta", r.notice == "cmd.join.noplanet", Std.string(r));
		sess(pl).hidden = true;
		r = joinCmd(ad, "pia");
		check("/join: invisible, como en el espacio (en ningun planeta)", r.notice == "cmd.join.noplanet" && r.go < 0, Std.string(r));
		sess(pl).hidden = false;
		ad.client.send(CWhere(WHangar));
		until(() -> sess(ad).clientPlace == WHangar);
		r = joinCmd(ad, "pia");
		check("/join: desde el hangar, no", r.notice == "cmd.join.notnow", Std.string(r));
		ad.client.send(CWhere(WNone));
		until(() -> sess(ad).clientPlace == WNone);

		// Pia en otro planeta (Ada en el espacio): SJoinGo, sin terreno; el juego va entonces con Rejoindre
		var w = pinst.world, size = w.size;
		var ps = sess(pl), as = sess(ad);
		function st( x : Float, y : Float, z : Float ) : NetState
			return { id : 0, x : x, y : y, z : z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. };
		function piaAt( x : Float, y : Float, z : Float ) {
			var on = server.cheat.enabled;
			server.cheat.enabled = false;
			pl.client.send(CState(st(x, y, z)));
			until(() -> ps.pos != null && Math.abs(ps.pos.x - x) < 0.01 && Math.abs(ps.pos.y - y) < 0.01 && Math.abs(ps.pos.z - z) < 0.01);
			server.cheat.enabled = on;
		}
		var sp = w.spawnPoint();
		var da = dryGround(w, Std.int(sp.x), Std.int(sp.y));
		var db = da == null ? null : dryGround(w, da.x + 2, da.y + 14);
		check("/join: suelo seco en A y B, lejos", da != null && db != null && planeDist(size, da.x, da.y, db.x, db.y) > 8);
		piaAt(da.x + 0.5, da.y + 0.5, da.z);
		r = joinCmd(ad, "pia");
		check("/join: en otro planeta, SJoinGo (sin terreno)", r.go == pl.id && r.notice == null && r.spot == null && !r.planet && as.instance == null, Std.string(r));
		var j = staffJoins(ad, r.go);
		check("/join: luego Rejoindre, junto a Pia", j.ok == true && as.instance == pinst && goodSpot(w, j.spot, da.x + 0.5, da.y + 0.5, da.z), Std.string(j));
		if( j.spot != null ) ad.client.send(CState(st(j.spot.x, j.spot.y, j.spot.z)));
		until(() -> as.pos != null && j.spot != null && planeDist(size, as.pos.x, as.pos.y, j.spot.x, j.spot.y) < 0.01);

		// en el mismo planeta: Pia se va a B; /join, a pie junto a ella sin cargar nada, y el anti-triche no cuenta el salto
		server.cheat.enabled = true;
		server.cheat.counts = new Map();
		piaAt(db.x + 0.5, db.y + 0.5, db.z);
		var lost = noticeLost(ad);
		r = joinCmd(ad, "Pia");
		check("/join: en el mismo planeta, a pie junto a Pia (B), sin terreno", r.spot != null && !r.planet && r.go < 0 && r.notice == null
			&& as.instance == pinst && noticeLost(ad) == lost && goodSpot(w, r.spot, db.x + 0.5, db.y + 0.5, db.z), Std.string(r));
		var s2 = r.spot;
		if( s2 != null ) ad.client.send(CState(st(s2.x, s2.y, s2.z)));
		check("/join: el anti-triche la deja alli y no cuenta nada", s2 != null
			&& until(() -> as.pos != null && planeDist(size, as.pos.x, as.pos.y, s2.x, s2.y) < 0.01)
			&& Lambda.count([for( v in server.cheat.counts ) v], v -> v > 0) == 0 && !ad.has(m -> m.match(SCorrect(_, _, _, _))) && !ad.notice("ac.denied"),
			[for( k => v in server.cheat.counts ) k + " " + v].join(", ") + " " + Std.string(as.pos));
		server.cheat.enabled = false;
		// Pia en su hangar (su nave sigue en el planeta): junto a su nave
		pl.client.send(CWhere(WHangar));
		until(() -> ps.clientPlace == WHangar);
		r = joinCmd(ad, "Pia");
		check("/join: Pia en su hangar, junto a su nave (mismo planeta)", r.spot != null && !r.planet && r.notice == null && as.instance == pinst, Std.string(r));
		server.stop();
		clients = [];
	}

	/** los SStates que le han llegado a c con el estado del jugador id */
	static function statesOf( c : TestClient, id : Int ) : Int {
		return Lambda.count(c.msgs, m -> switch( m ) { case SStates(l): Lambda.exists(l, st -> st.id == id); default: false; });
	}

	static function gonesOf( c : TestClient, id : Int ) : Int {
		return Lambda.count(c.msgs, m -> switch( m ) { case SGone(g): g == id; default: false; });
	}

	/** lo ultimo que el servidor le ha dicho a c de su invisibilidad (SHidden); null si nada */
	static function lastHidden( c : TestClient ) : Null<Bool> {
		var r : Null<Bool> = null;
		for( m in c.msgs ) switch( m ) { case SHidden(on): r = on; default: }
		return r;
	}

	/**
	 * Invisible (CHide): solo un administrador en creativo (no un moderador, ni fuera del creativo). Escondido en un planeta, los
	 * demas no reciben su estado (cono, nombre, laser, jetpack) ni SGone al irse, y lo ven en el espacio en la lista de jugadores;
	 * el si recibe el de los demas y el chat del planeta, y lo que rompe vale. Una cantina que tiene abierta la abre otro sin saber
	 * que esta alli. Al dejar el creativo vuelve a ser visible
	 */
	static function hiddenTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55101);
		clients = [];
		var ad = add(new TestClient("Ada", secret(130)));
		var mo = add(new TestClient("Moe", secret(131)));
		var pl = add(new TestClient("Pia", secret(132)));
		for( c in [ad, mo, pl] ) {
			c.tcp(55101);
			until(() -> c.welcome != null);
			c.client.send(CNewGame(false));
			until(() -> c.has(m -> m.match(SRecord(_))));
		}
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		var as = sess(ad);
		ad.client.send(CAdmin(APromote, mo.id, ""));
		ad.client.send(CAdmin(ACreative, mo.id, "1"));
		until(() -> sess(mo).role == Manager && sess(mo).has(GCreative));
		// un moderador en creativo: no
		mo.client.send(CSetMode(true));
		until(() -> sess(mo).creative);
		mo.client.send(CHide(true));
		check("invisible: un moderador no", until(() -> lastHidden(mo) == false) && mo.notice("mp.admin.adminonly") && !sess(mo).hidden);
		// el administrador fuera del creativo: no
		ad.client.send(CSetMode(false));
		until(() -> !as.creative);
		ad.client.send(CHide(true));
		check("invisible: fuera del creativo no", until(() -> lastHidden(ad) == false) && !as.hidden);
		ad.client.send(CSetMode(true));
		until(() -> as.creative);
		// Pia en su planeta, Ada va (Rejoindre); los dos se ven
		check("invisible: Pia aterriza en su planeta", lands(pl) == true);
		var pinst = sess(pl).instance;
		check("invisible: su planeta se genera", until(() -> pinst.ready(), 30));
		var pid = pinst.row.pid, biome = pinst.row.biome;
		var r = staffJoins(ad, pl.id);
		check("invisible: Ada va al planeta de Pia", r.ok == true && as.instance == pinst, Std.string(r));
		var w = pinst.world;
		var sp = w.spawnPoint();
		var tx = Std.int(sp.x), ty = Std.int(sp.y), tz = w.topCollide(tx, ty) - 1;
		function st( x : Float, flags : Int ) : NetState return { id : 0, x : x, y : ty + 0.5, z : tz + 1, yaw : 0., pitch : 0., flags : flags, charge : -1, hx : 0., hy : 0., hz : 0. };
		pl.client.send(CState(st(tx + 2.5, 0)));
		ad.client.send(CState(st(tx + 0.5, 0)));
		check("invisible: visible, Pia recibe su estado", until(() -> statesOf(pl, ad.id) > 0));
		ad.client.send(CHide(true));
		check("invisible: el administrador en creativo si", until(() -> lastHidden(ad) == true) && as.hidden);
		check("invisible: Pia deja de verlo (SGone)", until(() -> gonesOf(pl, ad.id) == 1));
		check("invisible: en la lista de los demas, en el espacio; en la suya, donde esta", until(() -> seenPlace(pl, ad.id) == "" && seenPlace(mo, ad.id) == ""
			&& seenPlace(ad, ad.id) == biome), seenPlace(pl, ad.id) + " / " + seenPlace(ad, ad.id));
		// se mueve con el laser y el jetpack: a Pia no le llega nada; a el, Pia si
		var seenBefore = statesOf(ad, pl.id);
		pl.msgs = [];
		ad.client.send(CState(st(tx + 1.5, (FLaser : Int) | (FJetpack : Int))));
		pl.client.send(CState(st(tx + 3.5, 0)));
		until(() -> false, 0.6);
		check("invisible: los demas no reciben su estado", statesOf(pl, ad.id) == 0);
		check("invisible: el recibe el de los demas", statesOf(ad, pl.id) > seenBefore);
		// lo que rompe vale y llega a los demas
		var tb = w.block(tx, ty, tz);
		var tkey = ((tx + ty * w.size) << WorldData.ZBITS) | tz;
		ad.client.send(CBreak(80, tx, ty, tz, tb.index));
		check("invisible: lo que rompe vale y Pia lo ve", until(() -> result(ad, 80) == true && pl.has(m -> switch( m ) {
			case SChanges(l): Lambda.exists(l, c -> c.key == tkey);
			default: false;
		})));
		// el chat del planeta le llega
		pl.client.send(CTalk(CPlanet, 0, "hola planeta"));
		check("invisible: el chat del planeta le llega", until(() -> ad.heard("hola planeta")));
		// una cantina que tiene abierta: Pia la abre (y a el se le cierra), sin el nombre de nadie
		var cx = tx + 2, cz = w.topCollide(tx + 2, ty);
		w.setBlock(cx, ty, cz, Block.get(BChest));
		ad.client.send(CChestOpen(cx, ty, cz));
		until(() -> ad.has(m -> switch( m ) { case SChest(x, _, _, v, _, b): x == cx && v >= 0 && b == ""; default: false; }));
		pl.client.send(CChestOpen(cx, ty, cz));
		check("invisible: Pia abre la cantina que el tenia abierta, sin saberlo", until(() -> pl.has(m -> switch( m ) {
			case SChest(x, _, _, v, _, b): x == cx && v >= 0 && b == "";
			default: false;
		}) && ad.has(m -> switch( m ) { case SChest(x, _, _, v, _, _): x == cx && v < 0; default: false; })) && !pl.has(m -> switch( m ) {
			case SChest(_, _, _, _, _, b): b != "";
			default: false;
		}));
		// se va y vuelve: ningun SGone, ningun estado
		var gones = gonesOf(pl, ad.id), states = statesOf(pl, ad.id);
		ad.client.send(CTakeoff);
		until(() -> as.instance == null);
		r = staffJoins(ad, pl.id);
		ad.client.send(CState(st(tx + 0.5, 0)));
		until(() -> false, 0.6);
		check("invisible: irse y volver no se nota", r.ok == true && as.instance == pinst && gonesOf(pl, ad.id) == gones && statesOf(pl, ad.id) == states
			&& seenPlace(pl, ad.id) == "", Std.string(r) + " SGone " + (gonesOf(pl, ad.id) - gones) + " SStates " + (statesOf(pl, ad.id) - states) + " lugar " + seenPlace(pl, ad.id));
		// deja el creativo: visible otra vez
		ad.client.send(CSetMode(false));
		check("invisible: al dejar el creativo, visible otra vez", until(() -> lastHidden(ad) == false) && !as.hidden);
		ad.client.send(CState(st(tx + 0.5, 0)));
		check("invisible: Pia vuelve a verlo (estado y lugar)", until(() -> statesOf(pl, ad.id) > 0 && seenPlace(pl, ad.id) == biome + "|" + pid), seenPlace(pl, ad.id));
		var w2 = new NetWriter();
		w2.byte(Type.enumIndex(CHide(true)));
		w2.byte(2);
		check("invisible: CHide con un booleano roto rechazado", rejects(() -> Msg.decodeClient(w2.getBytes())));
		server.stop();
		clients = [];
	}

	/** el detalle del ultimo SKicked de c (null: ninguno) */
	static function kickDetail( c : TestClient ) : String {
		var d : String = null;
		for( e in c.events ) switch( e ) { case EKicked(_, x): d = x; default: }
		return d;
	}

	/** cuantos avisos de inactividad (SNotice "mp.idle.warn") le han llegado a c, y los segundos del ultimo */
	static function idleWarns( c : TestClient ) : { n : Int, secs : String } {
		var r = { n : 0, secs : "" };
		for( m in c.msgs ) switch( m ) {
			case SNotice("mp.idle.warn", a): r.n++; r.secs = a.length > 0 ? a[0] : "";
			default:
		}
		return r;
	}

	/**
	 * Inactividad (ServerIdle) con un reloj falso, sin esperar los minutos: sale tras idleMinutes (15 por defecto) sin hacer nada,
	 * con un aviso un minuto antes; el ping y los estados repetidos no cuentan, ni subir y bajar en el sitio (flotar); moverse,
	 * mirar a otro lado, CActive (teclado, raton) y una accion si, y tras el aviso lo anulan. Sale guardado como en cualquier
	 * salida (inventario, planeta) y puede volver a entrar. La opcion (CAdmin AIdle): un gestionnaire, en el mundo de Eternaltwin
	 * solo un administrador; 0 = nunca; se guarda en serveur.json. El jugador del anfitrion (en memoria) nunca sale
	 */
	static function idleTest( dir : String ) {
		// el reloj de los tiempos del servidor (MonoClock: no salta con la hora del sistema) avanza como el tiempo de verdad
		var m0 = MonoClock.now(), s0 = haxe.Timer.stamp();
		Sys.sleep(0.25);
		var dm = MonoClock.now() - m0, ds = haxe.Timer.stamp() - s0;
		check("reloj: MonoClock avanza como el tiempo de verdad", dm >= 0.24 && Math.abs(dm - ds) < 0.02, dm + " / " + ds);
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		var fake = 1000.;
		server.idle.clock = () -> fake;
		// GALAXY55_IDLE_SECONDS (ensayo con dos juegos) no cuenta aqui: la opcion del servidor
		server.idle.testSeconds = null;
		server.listen("127.0.0.1", 55131);
		clients = [];
		check("inactividad: 15 min por defecto", server.files.options.idleMinutes == 15 && server.idle.limit() == 900, "" + server.idle.limit());
		var ad = add(new TestClient("Ada", secret(150)));
		var ia = add(new TestClient("Ida", secret(151)));
		var ak = add(new TestClient("Aki", secret(152)));
		for( c in [ad, ia, ak] ) {
			c.tcp(55131);
			until(() -> c.welcome != null);
			c.client.send(CNewGame(false));
			until(() -> c.has(m -> m.match(SRecord(_))));
		}
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		var iaUid = sess(ia).uid;
		check("inactividad: Ida aterriza", lands(ia) == true);
		check("inactividad: Aki aterriza", lands(ak) == true);
		var inst = sess(ia).instance, akInst = sess(ak).instance;
		check("inactividad: los planetas se generan", until(() -> inst.ready() && akInst.ready(), 30));
		var sp = inst.world.spawnPoint(), asp = akInst.world.spawnPoint();
		function st( p : { x : Float, y : Float, z : Float }, dx = 0., dz = 0., yaw = 0., pitch = 0. ) : NetState
			return { id : 0, x : p.x + dx, y : p.y, z : p.z + dz, yaw : yaw, pitch : pitch, flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. };
		// en el momento t (s desde el principio): lo que hace cada uno, y el servidor lo lee y mira quien sale
		var t0 = fake;
		function at( t : Float, ?act : Void -> Void ) {
			fake = t0 + t;
			if( act != null ) act();
			until(() -> false, 0.08);
		}
		ia.client.send(CState(st(sp)));
		ak.client.send(CState(st(asp)));
		until(() -> false, 0.1);
		var invBefore = slotsText(sess(ia).record.inv.t), keyBefore = inst.key;
		// Ida: solo el ping (cada 2 s, NetClient) y el mismo estado sin parar; Aki mira a otro lado cada 3 min; Ada pulsa una tecla
		var yaw = 0.;
		var t = 30.;
		while( t < 840 ) {
			var look = Std.int(t) % 180 == 0;
			at(t, function() {
				ia.client.send(CState(st(sp)));
				ia.client.send(CPing(t));
				if( look ) {
					yaw += 0.1;
					ak.client.send(CState(st(asp, 0, 0, yaw)));
				}
				ad.client.send(CActive);
			});
			t += 30;
		}
		check("inactividad: nadie sale antes de tiempo", ia.kicked == null && ak.kicked == null && ad.kicked == null, ia.lastEvent());
		check("inactividad: sin aviso antes del ultimo minuto", idleWarns(ia).n == 0 && idleWarns(ak).n == 0);
		at(841);
		var w = idleWarns(ia);
		check("inactividad: Ida avisada un minuto antes (el ping y los estados repetidos no cuentan)", w.n == 1 && w.secs == "59", w.n + " " + w.secs);
		check("inactividad: Aki (mira a otro lado) y Ada (una tecla) sin aviso", idleWarns(ak).n == 0 && idleWarns(ad).n == 0);
		at(870, function() ad.client.send(CActive));
		check("inactividad: un solo aviso", idleWarns(ia).n == 1);
		at(901, function() ad.client.send(CActive));
		check("inactividad: Ida sale a los 15 min (RIdle, con los segundos)", until(() -> ia.kicked == RIdle) && kickDetail(ia) == "900", ia.lastEvent() + " " + kickDetail(ia));
		check("inactividad: Ida ya no esta en el servidor", sess(ia) == null && !Lambda.exists(server.playing(), s -> s.uid == iaUid));
		check("inactividad: Aki y Ada siguen", ak.kicked == null && ad.kicked == null && sess(ak) != null && sess(ad) != null);
		check("inactividad: los demas ven que se va", until(() -> ad.has(m -> m.match(SUserLeave(_)))));
		check("inactividad: su partida guardada como al salir (inventario)", slotsText(savedInv(iaUid)) == invBefore, slotsText(savedInv(iaUid)) + " / " + invBefore);
		// vuelve a entrar: en su planeta, con lo que tenia
		var ib = add(new TestClient("Ida", secret(151)));
		ib.tcp(55131);
		check("inactividad: Ida vuelve a entrar", until(() -> ib.welcome != null) && ib.kicked == null && ib.refused == null, ib.lastEvent());
		check("inactividad: en su planeta", until(() -> ib.has(m -> switch( m ) { case SPlanetData(k, _, _, _, _, _, _, _, _, _): k == keyBefore; default: false; }), 10));
		check("inactividad: con su inventario", sess(ib) != null && slotsText(sess(ib).record.inv.t) == invBefore);
		ib.client.send(CBye);
		until(() -> sess(ib) == null);
		// Aki deja de hacer nada (su ultimo giro, en 720): aviso; sube y baja en el sitio (flotar): no cuenta; mira: lo anula
		var akLast = 720.;
		t = 900;
		while( t < akLast + 840 ) {
			var dz = (Std.int(t / 30) % 2) * 0.4;
			at(t, function() {
				ak.client.send(CState(st(asp, 0, dz, yaw)));
				ad.client.send(CActive);
			});
			t += 30;
		}
		at(akLast + 841, function() ad.client.send(CActive));
		check("inactividad: flotar no cuenta, Aki avisado", idleWarns(ak).n == 1 && ak.kicked == null);
		at(akLast + 860, function() ak.client.send(CState(st(asp, 0, 0, yaw, 0.05))));
		at(akLast + 905, function() ad.client.send(CActive));
		check("inactividad: mirar (arriba) tras el aviso lo anula", ak.kicked == null && sess(ak) != null);
		// moverse cuenta; un salto de sitio (aterrizar, reaparecer) no
		at(akLast + 1000, function() ak.client.send(CState(st(asp, 2))));
		at(akLast + 1000 + 600, function() {
			ak.client.send(CState(st(asp, 40)));
			ad.client.send(CActive);
		});
		at(akLast + 1000 + 841, function() ad.client.send(CActive));
		check("inactividad: moverse cuenta, un salto de sitio no", idleWarns(ak).n == 2 && ak.kicked == null, "" + idleWarns(ak).n);
		// una accion cuenta
		at(akLast + 1000 + 850, function() ak.client.send(CTalk(CWorld, 0, "sigo aqui")));
		at(akLast + 1000 + 905, function() ad.client.send(CActive));
		check("inactividad: hablar (una accion) cuenta", ak.kicked == null && sess(ak) != null);
		// solo CActive (el hangar, el mapa: lo que el servidor no ve)
		var base = akLast + 1000 + 850;
		for( k in 1...6 ) at(base + k * 200, function() {
			ak.client.send(CActive);
			ad.client.send(CActive);
		});
		check("inactividad: el teclado y el raton (CActive) cuentan", ak.kicked == null && idleWarns(ak).n == 2);
		// la opcion: un jugador no; el propietario si, y vale para todos al momento
		ak.client.send(CAdmin(AIdle, 0, "5"));
		check("inactividad: un jugador no cambia la opcion", until(() -> ak.notice("mp.admin.denied")) && server.files.options.idleMinutes == 15);
		ad.client.send(CAdmin(AIdle, 0, "5"));
		check("inactividad: el propietario la cambia (5 min)", until(() -> server.files.options.idleMinutes == 5) && server.idle.limit() == 300);
		check("inactividad: los gestionnaires ven la opcion", until(() -> ad.has(m -> switch( m ) { case SServerInfo(_, _, _, _, i, _): i == 5; default: false; })));
		check("inactividad: guardada en serveur.json", haxe.Json.parse(sys.io.File.getContent(dir + "/serveur.json")).idleMinutes == 5);
		for( bad in ["-1", "99999", "abc", ""] ) ad.client.send(CAdmin(AIdle, 0, bad));
		until(() -> false, 0.3);
		check("inactividad: valores fuera de limites rechazados", server.files.options.idleMinutes == 5);
		// al cambiarla, todos empiezan a contar de nuevo: nadie sale sin aviso
		var tc = fake - t0;
		at(tc + 241);
		check("inactividad: con 5 min, aviso a los 4", idleWarns(ak).n == 3 && ak.kicked == null, "" + idleWarns(ak).n);
		at(tc + 301);
		check("inactividad: con 5 min, sale a los 5", until(() -> ak.kicked == RIdle) && kickDetail(ak) == "300" && ad.kicked == RIdle, ak.lastEvent() + " " + ad.lastEvent());
		// 0 = nunca
		var ac = add(new TestClient("Ada", secret(150)));
		ac.tcp(55131);
		until(() -> ac.welcome != null);
		ac.client.send(CAdmin(AIdle, 0, "0"));
		check("inactividad: 0 = nunca", until(() -> server.files.options.idleMinutes == 0) && server.idle.limit() == 0);
		at(fake - t0 + 36000);
		check("inactividad: con 0, nadie sale en diez horas", ac.kicked == null && sess(ac) != null);
		ac.client.send(CAdmin(AIdle, 0, "15"));
		until(() -> server.files.options.idleMinutes == 15);
		// el jugador del anfitrion (en memoria) nunca sale: pararia su servidor para todos
		var lo = add(new TestClient("Host", secret(153)));
		lo.local(server.connectLocal());
		check("inactividad: el anfitrion entra en memoria", until(() -> lo.welcome != null));
		// (de 500 en 500 s: Ada, que pulsa una tecla, no pasa del limite entre dos pasos)
		for( _ in 0...2 ) at(fake - t0 + 500, function() ac.client.send(CActive));
		check("inactividad: el anfitrion nunca sale", lo.kicked == null && sess(lo) != null && idleWarns(lo).n == 0);
		// el mundo de Eternaltwin: el tiempo lo cambian los administradores, no los moderadores
		server.fixedOptions = true;
		var mo = add(new TestClient("Moe", secret(154)));
		mo.tcp(55131);
		until(() -> mo.welcome != null);
		ac.client.send(CAdmin(APromote, mo.id, ""));
		until(() -> sess(mo) != null && sess(mo).role == Manager);
		mo.client.send(CAdmin(AIdle, 0, "30"));
		check("inactividad (Eternaltwin): un moderador no la cambia", until(() -> mo.notice("mp.admin.adminonly")) && server.files.options.idleMinutes == 15);
		ac.client.send(CAdmin(AIdle, 0, "30"));
		check("inactividad (Eternaltwin): un administrador si", until(() -> server.files.options.idleMinutes == 30));
		// mensajes: CActive sin campos, SServerInfo con un tiempo de mas rechazado
		var wi = new NetWriter();
		wi.byte(Type.enumIndex(SServerInfo("", false, false, false, 0, [])));
		wi.string("s"); wi.bool(false); wi.bool(false); wi.bool(false); wi.uint(Msg.IDLE_MAX + 1); wi.uint(0);
		check("inactividad: SServerInfo con un tiempo de mas rechazado", rejects(() -> Msg.decodeServer(wi.getBytes())));
		server.stop();
		clients = [];
	}

	/**
	 * las opciones del servidor (contrasena, nombre, red local, deposito a la muerte, inactividad): en un servidor del PC solo las
	 * cambia el propietario, un moderador sigue echando, prohibiendo y readmitiendo. En el mundo de Eternaltwin (fixedOptions), como
	 * antes: nombre, contrasena, red local y deposito fijos para todos (sin aviso), la inactividad para los administradores
	 */
	static function serverOptionsTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55180);
		clients = [];
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		var ow = add(new TestClient("Olga", secret(170)));
		var mo = add(new TestClient("Mona", secret(171)));
		var pl = add(new TestClient("Pepe", secret(172)));
		for( c in [ow, mo, pl] ) {
			c.tcp(55180);
			until(() -> c.welcome != null);
		}
		check("opciones: Olga propietaria", ow.role == Owner);
		ow.client.send(CAdmin(APromote, mo.id, ""));
		check("opciones: Mona moderadora", until(() -> sess(mo) != null && sess(mo).role == Manager));
		var before = haxe.Json.stringify(server.files.options);
		function same() return haxe.Json.stringify(server.files.options) == before;
		// servidor del PC: un moderador no cambia ninguna opcion, con un aviso
		var ops : Array<{ op : AdminOp, arg : String, what : String }> = [
			{ op : APassword, arg : "pirata", what : "la contrasena" },
			{ op : AServerName, arg : "Servidor pirata", what : "el nombre" },
			{ op : ALanVisible, arg : "0", what : "la red local" },
			{ op : ADeathDrop, arg : "0", what : "el deposito a la muerte" },
			{ op : AIdle, arg : "5", what : "la inactividad" },
		];
		for( x in ops )
			check("opciones (PC): un moderador no cambia " + x.what, newNotice(mo, "mp.admin.adminonly", () -> mo.client.send(CAdmin(x.op, 0, x.arg)))
				&& same() && !server.files.hasPassword(), haxe.Json.stringify(server.files.options));
		check("opciones (PC): un jugador tampoco", newNotice(pl, "mp.admin.denied", () -> pl.client.send(CAdmin(AServerName, 0, "Otro"))) && same());
		// el moderador sigue echando, prohibiendo y readmitiendo
		var plUid = sess(pl).uid;
		mo.client.send(CAdmin(AKick, pl.id, ""));
		check("opciones (PC): el moderador echa", until(() -> pl.kicked == RKicked));
		mo.client.send(CAdminUid(ABan, plUid, ""));
		check("opciones (PC): el moderador prohibe", until(() -> server.files.banned.exists(plUid)));
		mo.client.send(CAdmin(AUnban, 0, plUid));
		check("opciones (PC): el moderador readmite", until(() -> !server.files.banned.exists(plUid)));
		// el propietario si, y el moderador ve como quedan
		ow.client.send(CAdmin(AServerName, 0, "Servidor de Olga"));
		ow.client.send(CAdmin(ALanVisible, 0, "0"));
		ow.client.send(CAdmin(ADeathDrop, 0, "0"));
		ow.client.send(CAdmin(AIdle, 0, "30"));
		ow.client.send(CAdmin(APassword, 0, "clave"));
		check("opciones (PC): el propietario las cambia todas", until(() -> server.files.hasPassword() && server.files.options.name == "Servidor de Olga"
			&& !server.files.options.lanVisible && !server.files.options.deathDrop && server.files.options.idleMinutes == 30), haxe.Json.stringify(server.files.options));
		check("opciones (PC): el moderador las ve", until(() -> mo.has(m -> switch( m ) {
			case SServerInfo(n, lan, dd, pw, idle, _): n == "Servidor de Olga" && !lan && !dd && pw && idle == 30;
			default: false;
		})));
		ow.client.send(CAdmin(APassword, 0, ""));
		check("opciones (PC): el propietario quita la contrasena", until(() -> !server.files.hasPassword()));
		// el mundo de Eternaltwin: lo de antes
		server.fixedOptions = true;
		before = haxe.Json.stringify(server.files.options);
		var n = noticeCount(mo, "mp.admin.adminonly"), done = noticeCount(ow, "mp.admin.done");
		for( c in [mo, ow] ) {
			c.client.send(CAdmin(APassword, 0, "pirata"));
			c.client.send(CAdmin(AServerName, 0, "Servidor pirata"));
			c.client.send(CAdmin(ALanVisible, 0, "1"));
			c.client.send(CAdmin(ADeathDrop, 0, "1"));
		}
		until(() -> false, 0.4);
		check("opciones (Eternaltwin): nombre, contrasena, red local y deposito fijos, sin aviso", same() && !server.files.hasPassword()
			&& noticeCount(mo, "mp.admin.adminonly") == n && noticeCount(ow, "mp.admin.done") == done, haxe.Json.stringify(server.files.options));
		check("opciones (Eternaltwin): un moderador no cambia la inactividad", newNotice(mo, "mp.admin.adminonly", () -> mo.client.send(CAdmin(AIdle, 0, "5")))
			&& server.files.options.idleMinutes == 30);
		ow.client.send(CAdmin(AIdle, 0, "45"));
		check("opciones (Eternaltwin): un administrador si", until(() -> server.files.options.idleMinutes == 45));
		server.stop();
		clients = [];
	}

	/** el ultimo SGifts que le ha llegado a c (null: ninguno) */
	static function lastGifts( c : TestClient ) : Array<NetGift> {
		var r : Array<NetGift> = null;
		for( m in c.msgs ) switch( m ) { case SGifts(l): r = l; default: }
		return r;
	}

	static function slotsText( t : Array<Null<{ k : Int, n : Int }>> ) : String return [for( x in t ) x == null || x.n <= 0 ? "-" : x.k + "x" + x.n].join(",");

	/** la partida de uid guardada en la base (no la de memoria) */
	static function savedInv( uid : String ) : Array<Null<{ k : Int, n : Int }>> {
		var info = SaveData.parse(haxe.Json.parse(server.db.getPlayer(uid).record), uid);
		return info.inv.t;
	}

	/** suma dos tablas de totales (ServerItems.totals) */
	static function addTotals( a : Map<Int, Int>, b : Map<Int, Int> ) : Map<Int, Int> {
		var m = new Map<Int, Int>();
		for( k => v in a ) m.set(k, v);
		for( k => v in b ) m.set(k, (m.exists(k) ? m.get(k) : 0) + v);
		return m;
	}

	/**
	 * Regalos (ServerGifts): un administrador manda 4 pilas de su inventario a un jugador conectado (le llegan al momento; su
	 * inventario y el regalo se guardan a la vez en la base); un jugador no manda; lo que no cuadra (crea bloques), a si mismo, a
	 * nadie, vacio, a un jugador en el tutorial o desconectado se rechaza sin tocar nada. Sin recogerlo, tras parar el servidor el
	 * jugador entra y lo tiene; con el inventario lleno (o con sitio para una parte) no recibe nada ni se pierde nada; con sitio, todo
	 * al inventario y la lista vacia; el mismo regalo no se recoge dos veces. Mas de Msg.GIFTS_MAX esperando, no. La tabla de bloques
	 * de la base cambiada: los regalos con los numeros nuevos
	 */
	static function giftsTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55104);
		clients = [];
		var ad = add(new TestClient("Ada", secret(140)));
		var bo = add(new TestClient("Bo", secret(141)));
		// Cy empieza con el tutorial
		var cy = add(new TestClient("Cy", secret(142)));
		for( c in [ad, bo, cy] ) {
			c.tcp(55104);
			until(() -> c.welcome != null);
			c.client.send(CNewGame(c != cy ? false : true));
			until(() -> c.has(m -> m.match(SRecord(_))));
		}
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		var as = sess(ad), bs = sess(bo);
		var adUid = as.uid, boUid = bs.uid;
		check("regalos: Ada administradora, Bo jugador", as.role == Owner && bs.role == Player);
		check("regalos: al entrar, la lista (vacia)", until(() -> lastGifts(ad) != null && lastGifts(bo) != null) && lastGifts(ad).length == 0 && lastGifts(bo).length == 0);
		var rock = Block.get(BRock), chest = Block.get(BChest), bomb = Block.get(BArtiBomb), heater = Block.get(BHeater), leaves = Block.get(BGreenLeaves);
		// un jugador no manda regalos (por ahora)
		var bt = bs.record.inv.t;
		for( i in 0...bt.length ) bt[i] = null;
		bt[0] = { k : rock.index, n : 5 };
		var bGift : Array<Null<{ k : Int, n : Int }>> = [{ k : rock.index, n : 5 }, null, null, null];
		var bRest : Array<Null<{ k : Int, n : Int }>> = [for( _ in bt ) null];
		check("regalos: un jugador no manda", newNotice(bo, "mp.admin.adminonly", () -> bo.client.send(CGiftSend(adUid, bGift, bRest)))
			&& bt[0] != null && bt[0].n == 5 && server.db.meta(ServerGifts.KEY + adUid) == null);
		// el inventario de Ada: cinco pilas; cuatro van en el regalo
		var at = as.record.inv.t;
		for( i in 0...at.length ) at[i] = null;
		at[0] = { k : rock.index, n : 20 };
		at[1] = { k : chest.index, n : 3 };
		at[2] = { k : bomb.index, n : 2 };
		at[3] = { k : heater.index, n : 4 };
		at[4] = { k : leaves.index, n : 7 };
		server.worlds.items.sendInv(as);
		var before = ServerItems.totals(at, null);
		var keep = slotsText(at);
		var gift : Array<Null<{ k : Int, n : Int }>> = [for( i in 0...4 ) { k : at[i].k, n : at[i].n }];
		var rest : Array<Null<{ k : Int, n : Int }>> = [for( i in 0...at.length ) i < 4 || at[i] == null ? null : { k : at[i].k, n : at[i].n }];
		var all : Array<Null<{ k : Int, n : Int }>> = [for( x in at ) x == null ? null : { k : x.k, n : x.n }];
		check("regalos: que crea bloques (el inventario se queda todo), rechazado", newNotice(ad, "gift.refused", () -> ad.client.send(CGiftSend(boUid, gift, all)))
			&& slotsText(at) == keep && server.db.meta(ServerGifts.KEY + boUid) == null);
		var more : Array<Null<{ k : Int, n : Int }>> = [{ k : rock.index, n : 21 }, null, null, null];
		var restMore : Array<Null<{ k : Int, n : Int }>> = [for( i in 0...at.length ) i == 0 || at[i] == null ? null : { k : at[i].k, n : at[i].n }];
		check("regalos: mas de lo que tiene, rechazado", newNotice(ad, "gift.refused", () -> ad.client.send(CGiftSend(boUid, more, restMore))) && slotsText(at) == keep);
		check("regalos: a si mismo, no", newNotice(ad, "gift.self", () -> ad.client.send(CGiftSend(adUid, gift, rest))) && slotsText(at) == keep);
		check("regalos: a nadie, no", newNotice(ad, "gift.nobody", () -> ad.client.send(CGiftSend("ffffffffffffffff", gift, rest))) && slotsText(at) == keep);
		check("regalos: vacio, no", newNotice(ad, "gift.empty", () -> ad.client.send(CGiftSend(boUid, [null, null, null, null], all))) && slotsText(at) == keep);
		// a un jugador en el tutorial (no puede abrir el Stockage) ni a uno desconectado, no
		var cyUid = sess(cy).uid;
		check("regalos: a un jugador en el tutorial, no", sess(cy).record.tuto != null
			&& newNotice(ad, "gift.tuto", () -> ad.client.send(CGiftSend(cyUid, gift, rest))) && slotsText(at) == keep && server.gifts.load(cyUid).l.length == 0);
		cy.client.close();
		check("regalos: Cy se va", until(() -> sess(cy) == null));
		check("regalos: a un jugador desconectado, no", newNotice(ad, "gift.offline", () -> ad.client.send(CGiftSend(cyUid, gift, rest)))
			&& slotsText(at) == keep && server.gifts.load(cyUid).l.length == 0);
		check("regalos: Ada manda 4 pilas a Bo, conectado", newNotice(ad, "gift.sent", () -> ad.client.send(CGiftSend(boUid, gift, rest))));
		check("regalos: a Bo le llega al momento", until(() -> lastGifts(bo).length == 1) && lastGifts(bo)[0].from == "Ada");
		var inv = lastInv(ad);
		check("regalos: las 4 pilas salen del inventario de Ada", count(inv, rock.index) == 0 && count(inv, chest.index) == 0 && count(inv, bomb.index) == 0
			&& count(inv, heater.index) == 0 && count(inv, leaves.index) == 7, inv == null ? "sin inventario" : slotsText(inv.t));
		var box = server.gifts.load(boUid);
		check("regalos: guardado para Bo, de Ada, con sus 4 pilas", box.l.length == 1 && box.l[0].from == adUid && box.l[0].name == "Ada"
			&& slotsText(box.l[0].items) == slotsText(gift), Std.string(box));
		check("regalos: nada creado ni perdido (Ada + regalo = Ada antes)", ServerItems.sameTotals(before, ServerItems.totals(at, null, ServerItems.totals(box.l[0].items, null))));
		check("regalos: el inventario de Ada ya esta en la base con el regalo (misma transaccion)", count({ t : savedInv(adUid), charges : [] }, rock.index) == 0
			&& count({ t : savedInv(adUid), charges : [] }, leaves.index) == 7);
		var giftId = box.l[0].id;
		// el servidor se para y vuelve: Bo entra y tiene su regalo
		server.stop();
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55105);
		clients = [];
		var bo2 = add(new TestClient("Bo", secret(141)));
		bo2.tcp(55105);
		check("regalos: Bo vuelve", until(() -> bo2.welcome != null && bo2.has(m -> m.match(SRecord(_)))), bo2.lastEvent());
		var l = null;
		check("regalos: al entrar, Bo tiene el regalo de Ada", until(() -> (l = lastGifts(bo2)) != null) && l.length == 1 && l[0].from == "Ada" && l[0].id == giftId
			&& slotsText(l[0].items) == slotsText(gift), Std.string(l));
		var bs2 = sess(bo2);
		var b2 = bs2.record.inv.t;
		// inventario lleno (otras hojas, pilas enteras): nada pasa, nada se pierde
		var full = leaves.getMax(bs2.record.inv.maxWeight);
		for( i in 0...b2.length ) b2[i] = { k : leaves.index, n : full };
		server.worlds.items.sendInv(bs2);
		var fullText = slotsText(b2);
		check("regalos: inventario lleno, no se recibe", newNotice(bo2, "gift.full", () -> bo2.client.send(CGiftClaim(giftId)))
			&& slotsText(b2) == fullText && server.gifts.load(boUid).l.length == 1);
		// sitio para una pila de las cuatro: tampoco (todo o nada)
		b2[9] = null;
		var oneText = slotsText(b2);
		check("regalos: sitio para una pila de cuatro, no se recibe nada", newNotice(bo2, "gift.full", () -> bo2.client.send(CGiftClaim(giftId)))
			&& slotsText(b2) == oneText && server.gifts.load(boUid).l.length == 1);
		// con sitio: todo al inventario y la lista vacia
		for( i in 0...b2.length ) b2[i] = null;
		server.worlds.items.sendInv(bs2);
		check("regalos: con sitio, Bo lo recibe", newNotice(bo2, "gift.got", () -> bo2.client.send(CGiftClaim(giftId))));
		inv = lastInv(bo2);
		check("regalos: las 4 pilas en el inventario de Bo", count(inv, rock.index) == 20 && count(inv, chest.index) == 3 && count(inv, bomb.index) == 2
			&& count(inv, heater.index) == 4, inv == null ? "sin inventario" : slotsText(inv.t));
		check("regalos: la lista de Bo, vacia (memoria, base y la suya)", until(() -> lastGifts(bo2).length == 0) && server.gifts.load(boUid).l.length == 0);
		check("regalos: el inventario de Bo ya esta en la base", count({ t : savedInv(boUid), charges : [] }, rock.index) == 20);
		check("regalos: Ada despues + Bo = Ada antes", ServerItems.sameTotals(before, addTotals(ServerItems.totals(savedInv(adUid), null), ServerItems.totals(b2, null))));
		// el mismo regalo otra vez: nada
		var got = slotsText(b2);
		var lists = Lambda.count(bo2.msgs, m -> m.match(SGifts(_)));
		bo2.client.send(CGiftClaim(giftId));
		check("regalos: el mismo regalo no se recoge dos veces", until(() -> Lambda.count(bo2.msgs, m -> m.match(SGifts(_))) > lists) && slotsText(b2) == got);
		// conectado: le llega al momento
		var ad2 = add(new TestClient("Ada", secret(140)));
		ad2.tcp(55105);
		check("regalos: Ada vuelve con lo que le quedaba", until(() -> ad2.welcome != null && count(lastInv(ad2), leaves.index) == 7) && count(lastInv(ad2), rock.index) == 0);
		var as2 = sess(ad2);
		var live : Array<Null<{ k : Int, n : Int }>> = [null, { k : leaves.index, n : 7 }, null, null];
		var liveRest : Array<Null<{ k : Int, n : Int }>> = [for( x in as2.record.inv.t ) x == null || x.k == leaves.index ? null : { k : x.k, n : x.n }];
		ad2.client.send(CGiftSend(boUid, live, liveRest));
		check("regalos: Bo conectado lo recibe al momento", until(() -> lastGifts(bo2).length == 1) && lastGifts(bo2)[0].from == "Ada"
			&& slotsText(lastGifts(bo2)[0].items) == slotsText(live) && count(lastInv(ad2), leaves.index) == 0);
		// demasiados esperando
		var many = { next : 100, l : [for( i in 0...Msg.GIFTS_MAX ) { id : 50 + i, from : adUid, name : "Ada", t : 0., items : [{ k : rock.index, n : 1 }, null, null, null] }] };
		server.db.begin();
		server.db.setMeta(ServerGifts.KEY + boUid, haxe.Json.stringify(many));
		server.db.commit();
		as2.record.inv.t[0] = { k : rock.index, n : 1 };
		var r1 : Array<Null<{ k : Int, n : Int }>> = [for( x in as2.record.inv.t ) null];
		check("regalos: mas de " + Msg.GIFTS_MAX + " esperando, no", newNotice(ad2, "gift.toomany", () -> ad2.client.send(CGiftSend(boUid, [{ k : rock.index, n : 1 }, null, null, null], r1)))
			&& as2.record.inv.t[0] != null && as2.record.inv.t[0].n == 1 && server.gifts.load(boUid).l.length == Msg.GIFTS_MAX);
		// la tabla de bloques cambiada (ServerDb.syncNames): las casillas de los regalos con los numeros nuevos
		var mapped = haxe.Json.parse(ServerNames.mapGifts(haxe.Json.stringify({ next : 2, l : [{ id : 1, from : adUid, name : "Ada", t : 0, items : [{ k : 3, n : 2 }, null, { k : 1, n : 5 }, null] }] }), [0, 0, 0, 7]));
		var mi : Array<Dynamic> = mapped.l[0].items;
		check("regalos: renumerados con la tabla de bloques", mi.length == 4 && mi[0].k == 7 && mi[0].n == 2 && mi[1] == null && mi[2] == null, haxe.Json.stringify(mapped));
		// "de %n%" con elision en frances (Lang.withName: Cadeau d'Alba); en espanol nada cambia
		var lc = Lang.cur;
		Lang.cur = 2;
		var fr = [for( n in ["Alba", "Bo", "Élodie", "Hugo", "Yann", "42"] ) Lang.withName("Cadeau de %n%", n)].join("|");
		Lang.cur = 0;
		var es = Lang.withName("Regalo de %n%", "Alba");
		Lang.cur = lc;
		check("regalos: elision de de en frances", fr == "Cadeau d'Alba|Cadeau de Bo|Cadeau d'Élodie|Cadeau d'Hugo|Cadeau d'Yann|Cadeau de 42" && es == "Regalo de Alba", fr + " / " + es);
		server.stop();
		clients = [];
	}

	/** lineas de llegada o salida del planeta (STalk del canal CServer, Msg.TALK_ARRIVE / TALK_DEPART) que le han llegado a c del jugador id */
	static function planetLines( c : TestClient, id : Int, what : String ) : Int {
		return Lambda.count(c.msgs, m -> switch( m ) { case STalk(f, _, ch, t): f == id && ch == (CServer : Int) && t == what; default: false; });
	}

	/** todas las de llegada o salida que le han llegado a c, de quien sea */
	static function allPlanetLines( c : TestClient ) : Int {
		return Lambda.count(c.msgs, m -> switch( m ) {
			case STalk(_, _, ch, t): ch == (CServer : Int) && (t == Msg.TALK_ARRIVE || t == Msg.TALK_DEPART);
			default: false;
		});
	}

	/**
	 * Llegadas y salidas del planeta en el chat (ServerWorlds.planetTalk): los que estan en el planeta reciben una linea gris
	 * cuando alguien llega (Rejoindre, aterriza invitado) o se va (despega), con su pseudo; ni el mismo, ni los de otro planeta,
	 * ni los del espacio. Al desconectarse, solo la linea de desconexion (SUserLeave). Un administrador invisible no se anuncia:
	 * ni al llegar o irse, ni al hacerse invisible o visible alli, ni al desconectarse
	 */
	static function planetLinesTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55102);
		clients = [];
		// el primero es el administrador (propietario del servidor)
		var ad = add(new TestClient("Ada", secret(140)));
		var pl = add(new TestClient("Pia", secret(141)));
		var jo = add(new TestClient("Jon", secret(142)));
		var sa = add(new TestClient("Sam", secret(143)));
		for( c in [ad, pl, jo, sa] ) {
			c.tcp(55102);
			until(() -> c.welcome != null);
			c.client.send(CNewGame(false));
			until(() -> c.has(m -> m.match(SRecord(_))));
		}
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		var as = sess(ad);
		check("llegadas: Pia aterriza en su planeta, Jon en el suyo (Sam en el espacio)", lands(pl) == true && lands(jo) == true);
		var pinst = sess(pl).instance;
		check("llegadas: el planeta de Pia se genera", until(() -> pinst.ready(), 30));
		var pid = pinst.row.pid, ppub = server.db.pubOf(sess(pl).uid);
		// Ada va (Rejoindre): a Pia le llega, con su pseudo; a Ada (ella misma), a Jon (otro planeta) y a Sam (espacio), nada
		var r = staffJoins(ad, pl.id);
		check("llegadas: Ada llega (Rejoindre): Pia lo ve", r.ok == true && until(() -> planetLines(pl, ad.id, Msg.TALK_ARRIVE) == 1), Std.string(r));
		check("llegadas: con su pseudo", pl.has(m -> switch( m ) { case STalk(f, n, _, t): f == ad.id && n == "Ada" && t == Msg.TALK_ARRIVE; default: false; }));
		until(() -> false, 0.3);
		check("llegadas: nada para Ada, Jon ni Sam", allPlanetLines(ad) == 0 && allPlanetLines(jo) == 0 && allPlanetLines(sa) == 0,
			allPlanetLines(ad) + " " + allPlanetLines(jo) + " " + allPlanetLines(sa));
		ad.client.send(CTakeoff);
		check("llegadas: Ada despega: Pia lo ve", until(() -> planetLines(pl, ad.id, Msg.TALK_DEPART) == 1));
		// Jon, invitado, deja su planeta (vacio) y aterriza en el de Pia
		pl.client.send(CInvite(pid, jo.id));
		until(() -> jo.notice("mp.invited"));
		jo.client.send(CLand(ppub, pid));
		check("llegadas: Jon aterriza invitado: Pia lo ve", until(() -> planetLines(pl, jo.id, Msg.TALK_ARRIVE) == 1 && sess(jo).instance == pinst));
		r = staffJoins(ad, pl.id);
		check("llegadas: Ada vuelve: Pia y Jon lo ven", r.ok == true && until(() -> planetLines(pl, ad.id, Msg.TALK_ARRIVE) == 2 && planetLines(jo, ad.id, Msg.TALK_ARRIVE) == 1));
		check("llegadas: Jon nada de si mismo", planetLines(jo, jo.id, Msg.TALK_ARRIVE) == 0 && planetLines(jo, jo.id, Msg.TALK_DEPART) == 0);
		jo.client.close();
		// al desconectarse, solo la linea de desconexion (SUserLeave), no tambien la de salida del planeta
		function gone( c : TestClient ) return c.has(m -> switch( m ) { case SUserLeave(id): id == jo.id; default: false; });
		check("llegadas: Jon se desconecta: Pia y Ada lo ven", until(() -> gone(pl) && gone(ad)));
		until(() -> false, 0.3);
		check("llegadas: Jon se desconecta: sin linea de salida del planeta", planetLines(pl, jo.id, Msg.TALK_DEPART) == 0 && planetLines(ad, jo.id, Msg.TALK_DEPART) == 0);
		// la regla del chat del servidor (ChatRules.PLANET): un administrador las quita para todos y vuelve a ponerlas
		ad.client.send(CAdmin(AChatRule, 0, "planet=0"));
		check("llegadas: el administrador las quita para todo el servidor", until(() -> server.chatLog.rule(ChatRules.PLANET) == 0));
		var n0 = allPlanetLines(pl);
		ad.client.send(CTakeoff);
		until(() -> as.instance == null);
		r = staffJoins(ad, pl.id);
		until(() -> false, 0.5);
		check("llegadas: quitadas, ni al irse ni al volver", r.ok == true && as.instance == pinst && allPlanetLines(pl) == n0, (allPlanetLines(pl) - n0) + " lineas");
		ad.client.send(CAdmin(AChatRule, 0, "planet=1"));
		check("llegadas: puestas otra vez", until(() -> server.chatLog.rule(ChatRules.PLANET) == 1));
		var departs = planetLines(pl, ad.id, Msg.TALK_DEPART), arrives = planetLines(pl, ad.id, Msg.TALK_ARRIVE);
		ad.client.send(CTakeoff);
		until(() -> as.instance == null);
		r = staffJoins(ad, pl.id);
		check("llegadas: puestas otra vez, Pia las ve", r.ok == true && until(() -> planetLines(pl, ad.id, Msg.TALK_DEPART) == departs + 1
			&& planetLines(pl, ad.id, Msg.TALK_ARRIVE) == arrives + 1));
		// sin lineas de conexion (regla ChatRules.JOINS a 0): al desconectarse, la de salida del planeta (si no, nadie veria que se va)
		var lo = add(new TestClient("Lou", secret(144)));
		lo.tcp(55102);
		until(() -> lo.welcome != null);
		lo.client.send(CNewGame(false));
		until(() -> lo.has(m -> m.match(SRecord(_))));
		pl.client.send(CInvite(pid, lo.id));
		until(() -> lo.notice("mp.invited"));
		lo.client.send(CLand(ppub, pid));
		check("llegadas: Lou aterriza invitado", until(() -> planetLines(pl, lo.id, Msg.TALK_ARRIVE) == 1 && planetLines(ad, lo.id, Msg.TALK_ARRIVE) == 1));
		ad.client.send(CAdmin(AChatRule, 0, "joins=0"));
		until(() -> server.chatLog.rule(ChatRules.JOINS) == 0);
		lo.client.close();
		check("llegadas: sin lineas de conexion, la de salida del planeta al desconectarse", until(() -> planetLines(pl, lo.id, Msg.TALK_DEPART) == 1
			&& planetLines(ad, lo.id, Msg.TALK_DEPART) == 1));
		ad.client.send(CAdmin(AChatRule, 0, "joins=1"));
		check("llegadas: lineas de conexion otra vez", until(() -> server.chatLog.rule(ChatRules.JOINS) == 1));
		// invisible: nada al hacerse invisible alli, al irse, al volver, al hacerse visible alli ni al desconectarse
		ad.client.send(CSetMode(true));
		until(() -> as.creative);
		var n = allPlanetLines(pl);
		ad.client.send(CHide(true));
		check("llegadas: Ada invisible alli", until(() -> lastHidden(ad) == true) && as.hidden && as.instance == pinst);
		ad.client.send(CTakeoff);
		until(() -> as.instance == null);
		r = staffJoins(ad, pl.id);
		until(() -> false, 0.5);
		check("llegadas: invisible, ni al irse ni al volver", r.ok == true && as.instance == pinst && allPlanetLines(pl) == n, (allPlanetLines(pl) - n) + " lineas");
		ad.client.send(CHide(false));
		until(() -> lastHidden(ad) == false);
		until(() -> false, 0.3);
		check("llegadas: visible otra vez alli, sin linea", !as.hidden && allPlanetLines(pl) == n, (allPlanetLines(pl) - n) + " lineas");
		ad.client.send(CHide(true));
		until(() -> lastHidden(ad) == true);
		ad.client.close();
		until(() -> pinst.players.indexOf(as) < 0);
		until(() -> false, 0.3);
		check("llegadas: invisible que se desconecta, sin linea", allPlanetLines(pl) == n, (allPlanetLines(pl) - n) + " lineas");
		check("llegadas: Sam, en el espacio, nada en todo el rato", allPlanetLines(sa) == 0);
		server.stop();
		clients = [];
	}

	/**
	 * La bajada del mar (WorldData.reduceWater) en el servidor, que guarda por trozos (ServerWorld.takeDirty): las celdas del mar
	 * cambiadas en la capa que se quita quedan en aire tambien en la base. Antes su trozo no se volvia a guardar y el agua volvia al
	 * cargar el planeta (reinicio del servidor, planeta vacio descargado), una capa por encima del mar, y corria como el mar al
	 * romper a su lado. Un planeta guardado asi por el servidor de antes la deja en aire al cargarlo
	 */
	static function seaDropSaveTest() {
		function make( seed : Int, edits : Array<Int> ) {
			var w = new PlanetInstance.ServerWorld(seed, "BIAutumn", 1, edits, null, gen.Generator.VERSION, []);
			while( !w.genStep(haxe.Timer.stamp(), 1000) ) {}
			// como PlanetInstance.finishGen
			w.indexSaved();
			w.changed = [];
			w.dirty = new Map();
			return w;
		}
		// una celda de tierra en el nivel del mar junto al mar, en la que el mar ha entrado (como al cavarla)
		var seed = 4242, w = null, cx = -1, cy = -1, lvl = 0;
		while( cx < 0 && seed < 4262 ) {
			w = make(seed, null);
			lvl = w.waterLevel();
			for( y in 0...w.size ) for( x in 0...w.size ) {
				if( cx >= 0 ) break;
				var b = w.block(x, y, lvl);
				if( b != null && b != w.seaBlock && w.solid(x, y, lvl) && w.block((x + 1) % w.size, y, lvl) == w.seaBlock ) {
					cx = x;
					cy = y;
				}
			}
			if( cx < 0 ) seed++;
		}
		if( cx < 0 ) {
			check("mar: un planeta con orilla", false);
			return;
		}
		var key = ((cx + cy * w.size) << WorldData.ZBITS) | lvl;
		w.setWater(cx, cy, lvl, w.seaBlock, 0);
		// la base: trozo -> pares, como ServerWorlds.saveInstance (vacio = se borra)
		var db = new Map<Int, Array<Int>>();
		function save() for( c => pairs in w.takeDirty() ) if( pairs.length == 0 ) db.remove(c) else db.set(c, pairs);
		save();
		w.reduceWater();
		// lo que hace PlanetInstance.tick al cambiar el nivel
		w.seaDirty();
		save();
		var flat = [for( pairs in db ) for( v in pairs ) v];
		var w2 = make(seed, flat);
		var got = w2.block(cx, cy, lvl);
		check("mar: tras la bajada, guardado por trozos, la celda del mar de la capa quitada sigue en aire al cargar",
			w2.waterLevel() == lvl - 1 && got == null, w2.waterLevel() + " " + (got == null ? "-" : "" + got.k));
		// la base que dejaba el servidor de antes: esa celda con el agua del mar
		var old = flat.copy(), i = 0, found = false;
		while( i + 1 < old.length ) {
			if( old[i] == key ) {
				old[i + 1] = w.seaBlock.index;
				found = true;
			}
			i += 2;
		}
		if( !found ) old = old.concat([key, w.seaBlock.index]);
		var w3 = make(seed, old);
		var got3 = w3.block(cx, cy, lvl);
		check("mar: el agua del mar guardada por encima de su nivel (servidor de antes) queda en aire al cargar", w3.waterLevel() == lvl - 1 && got3 == null,
			w3.waterLevel() + " " + (got3 == null ? "-" : "" + got3.k));
	}

	/**
	 * El planeta de otro jugador al que se ha ido (CLand con su galaxia) es como uno suyo: la partida lo apunta (uni.visit) con el
	 * sitio de alli, y al volver se entra en el, en el mismo sitio. Al despegar, o si ya no se puede entrar, en el espacio de su
	 * galaxia y en su nave (antes el sitio de alli quedaba en su partida en el espacio: al volver, el juego cargaba el planeta de la
	 * partida, a veces mas pequeno, con ese sitio, y en el navegador la carga se quedaba parada). En su propio planeta, como siempre
	 */
	static function foreignPlaceTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55124);
		clients = [];
		var pl = add(new TestClient("Pia", secret(150)));
		var se = add(new TestClient("Sek", secret(151)));
		for( c in [pl, se] ) {
			c.tcp(55124);
			until(() -> c.welcome != null);
			c.client.send(CNewGame(false));
			until(() -> c.has(m -> m.match(SRecord(_))));
		}
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		// c anda hasta (px, px, 40) (CState) y el servidor lo ve; su partida lo toma como en cada guardado (keepPlace)
		function save( c : TestClient, px : Float ) : Bool {
			var s = sess(c);
			c.client.send(CState({ id : 0, x : px, y : px, z : 40, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
			return until(() -> s.pos != null && s.pos.x == px && s.pos.z == 40) && server.worlds.keepPlace(s);
		}
		// Sek se va (leave) y vuelve a entrar (join: la partida que le llega, en JSON)
		var sek = se;
		function leave() {
			sek.client.close();
			var old = sek.id;
			until(() -> @:privateAccess server.sessionById(old) == null);
		}
		function join() : Dynamic {
			sek = add(new TestClient("Sek", secret(151)));
			sek.tcp(55124);
			var rec : Dynamic = null;
			until(() -> {
				for( m in sek.msgs ) switch( m ) {
					case SRecord(d): rec = haxe.Json.parse(NetZip.unpackString(d, 64 << 20));
					default:
				}
				rec != null;
			});
			return rec;
		}
		function reconnect() : Dynamic {
			leave();
			return join();
		}
		check("ajeno: Pia aterriza en su planeta", lands(pl) == true);
		var pinst = sess(pl).instance;
		check("ajeno: el planeta de Pia se genera", until(() -> pinst.ready(), 30));
		var pid = pinst.row.pid, ppub = server.db.pubOf(sess(pl).uid), gkey = pinst.row.gkey;
		pl.client.send(CInvite(pid, se.id));
		until(() -> se.notice("mp.invited"));
		var suid = sess(se).uid;
		se.client.send(CLand(ppub, pid));
		check("ajeno: Sek aterriza invitado en el de Pia", until(() -> sess(se).instance == pinst));
		check("ajeno: su partida apunta el planeta de Pia", sess(se).record.uni.visit == gkey && sess(se).record.uni.space != true);
		check("ajeno: Sek anda alli", save(se, 50.5));
		check("ajeno: el sitio de alli se guarda, como en los suyos", sess(se).record.px == 50.5 && sess(se).record.pz == 40, "" + sess(se).record.px);
		var rec = reconnect();
		var saved : Dynamic = haxe.Json.parse(server.db.getPlayer(suid).record);
		check("ajeno: guardada al salir con el planeta de Pia y su sitio", Std.string(saved.uni.visit) == gkey && saved.uni.space != true && (saved.px : Float) == 50.5,
			saved.uni.visit + " " + saved.uni.space + " " + saved.px);
		check("ajeno: al volver, en el planeta de Pia (su terreno detras)", rec.planetData == true && rec.foreignAt != null && Std.string(rec.foreignAt.pub) == ppub
			&& rec.foreignAt.pid == pid && until(() -> sek.has(m -> m.match(SPlanetData(_, _, _, _, _, _, _, _, _, _)))), Std.string(rec.foreignAt));
		check("ajeno: dentro del mismo planeta que Pia, en el mismo sitio", sess(sek).instance == pinst && (rec.px : Float) == 50.5 && sess(sek).record.px == 50.5,
			rec.px + "");
		// despega: al volver, en el espacio de su galaxia
		sek.client.send(CTakeoff);
		until(() -> sess(sek).instance == null);
		check("ajeno: al despegar, ya no apunta el planeta de Pia", sess(sek).record.uni.visit == null && sess(sek).record.uni.space == true);
		rec = reconnect();
		check("ajeno: despegado, al volver en el espacio", rec.planetData != true && rec.uni.space == true && sess(sek).instance == null);
		// vuelve a aterrizar alli, se va, y Pia le quita el acceso: al volver, en el espacio y en su nave (el sitio de alli no vale)
		sek.client.send(CLand(ppub, pid));
		until(() -> sess(sek).instance == pinst);
		save(sek, 45.5);
		leave();
		pl.client.send(CRemoveGuest(pid, server.db.pubOf(suid)));
		until(() -> false, 0.3);
		rec = join();
		check("ajeno: sin acceso, al volver en el espacio y en su nave", rec.planetData != true && rec.uni.space == true && (rec.px : Float) == -1
			&& sess(sek).instance == null && sess(sek).record.uni.visit == null, rec.px + " " + rec.uni.space);
		check("ajeno: en su planeta, el sitio de Pia se guarda", save(pl, 20.5) && sess(pl).record.px == 20.5, "" + sess(pl).record.px);
		server.stop();
		clients = [];
	}

	/** bienvenidas (STalk del canal CServer, Msg.TALK_WELCOME) del jugador id que le han llegado a c */
	static function welcomes( c : TestClient, id : Int ) : Int {
		return Lambda.count(c.msgs, m -> switch( m ) { case STalk(f, _, ch, t): f == id && ch == (CServer : Int) && t == Msg.TALK_WELCOME; default: false; });
	}

	/** todas las bienvenidas que le han llegado a c, de quien sea */
	static function allWelcomes( c : TestClient ) : Int {
		return Lambda.count(c.msgs, m -> switch( m ) { case STalk(_, _, ch, t): ch == (CServer : Int) && t == Msg.TALK_WELCOME; default: false; });
	}

	/**
	 * Bienvenida de los jugadores nuevos (ServerWorlds.welcomeNew, GameServer.welcome): una linea del chat para todos los conectados
	 * (el tambien) cuando un jugador nuevo acaba el tutorial, lo pasa o empieza sin el; nada al empezarlo. Una sola vez: ni al
	 * volver a entrar, ni tras volver a arrancar el servidor (la que espera en el tutorial sigue esperando). Nunca a uno que ya
	 * jugaba antes (sin nada guardado), ni a un administrador invisible (que si ve las de los demas), ni al jugador del anfitrion,
	 * ni con la regla del chat ChatRules.JOINS a 0
	 */
	static function welcomeTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55107);
		clients = [];
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		function join( c : TestClient, port : Int ) {
			c.tcp(port);
			until(() -> c.welcome != null);
		}
		function newGame( c : TestClient, tuto : Bool ) {
			c.client.send(CNewGame(tuto));
			until(() -> c.has(m -> m.match(SRecord(_))));
		}
		function meta( c : TestClient ) return server.db.meta(ServerDb.WELCOME_KEY + sess(c).uid);
		// Ada (la primera: administradora, en creativo) empieza con el tutorial y se hace invisible: al acabarlo, nadie sabe nada
		var ad = add(new TestClient("Ada", secret(150)));
		join(ad, 55107);
		var bo = add(new TestClient("Bob", secret(151)));
		join(bo, 55107);
		newGame(ad, true);
		ad.client.send(CHide(true));
		check("bienvenida: Ada invisible en el tutorial", until(() -> lastHidden(ad) == true) && sess(ad).record.tuto != null && meta(ad) == "1");
		ad.client.send(CEcon(1, EEndTutorial, "", 0));
		until(() -> ad.has(m -> m.match(SInventory(1, _))));
		until(() -> false, 0.3);
		check("bienvenida: invisible, al acabar el tutorial nadie la ve, y ya no la espera", sess(ad).record.tuto == null
			&& allWelcomes(ad) == 0 && allWelcomes(bo) == 0 && meta(ad) == "0");
		// Bob, sin tutorial: al empezar, para todos (el tambien; Ada, invisible, tambien la ve)
		newGame(bo, false);
		check("bienvenida: sin tutorial, al empezar, para todos (tambien el y la invisible)", until(() -> welcomes(bo, bo.id) == 1 && welcomes(ad, bo.id) == 1));
		check("bienvenida: con su pseudo", bo.has(m -> switch( m ) { case STalk(f, n, _, t): f == bo.id && n == "Bob" && t == Msg.TALK_WELCOME; default: false; }));
		// Ida, con el tutorial: nada al empezarlo; al acabarlo, una vez (otro EEndTutorial no da otra)
		var ida = add(new TestClient("Ida", secret(152)));
		join(ida, 55107);
		newGame(ida, true);
		until(() -> false, 0.3);
		check("bienvenida: con el tutorial, nada al empezar", sess(ida).record.tuto != null && welcomes(bo, ida.id) == 0 && welcomes(ida, ida.id) == 0);
		ida.client.send(CEcon(1, EEndTutorial, "", 0));
		check("bienvenida: al acabar el tutorial, para todos", until(() -> welcomes(ad, ida.id) == 1 && welcomes(bo, ida.id) == 1 && welcomes(ida, ida.id) == 1));
		ida.client.send(CEcon(2, EEndTutorial, "", 0));
		until(() -> ida.has(m -> m.match(SInventory(2, _))));
		until(() -> false, 0.3);
		check("bienvenida: una sola vez", welcomes(bo, ida.id) == 1 && welcomes(ida, ida.id) == 1);
		// Ugo pasa el tutorial
		var ug = add(new TestClient("Ugo", secret(153)));
		join(ug, 55107);
		newGame(ug, true);
		ug.client.send(CEcon(1, ESkipTutorial, "", 0));
		check("bienvenida: al pasar el tutorial", until(() -> welcomes(bo, ug.id) == 1 && welcomes(ug, ug.id) == 1) && sess(ug).record.tuto == null);
		// Ida vuelve a entrar (con su partida): nada, ni a ella ni a los demas
		var seen = allWelcomes(bo);
		ida.client.close();
		clients.remove(ida);
		until(() -> false, 0.2);
		var ida2 = add(new TestClient("Ida", secret(152)));
		join(ida2, 55107);
		until(() -> ida2.has(m -> m.match(SRecord(_))));
		ida2.client.send(CNewGame(false));
		until(() -> false, 0.5);
		check("bienvenida: al volver a entrar, nada (tampoco con otro CNewGame)", allWelcomes(bo) == seen && allWelcomes(ida2) == 0);
		// Ola ya jugaba antes de la bienvenida (con el tutorial empezado, nada guardado): al acabarlo, nada
		var ol = add(new TestClient("Ola", secret(154)));
		join(ol, 55107);
		newGame(ol, true);
		@:privateAccess (cast server.db.store : SqliteStore).cnx.request("DELETE FROM meta WHERE k = '" + ServerDb.WELCOME_KEY + sess(ol).uid + "'");
		ol.client.send(CEcon(1, EEndTutorial, "", 0));
		until(() -> ol.has(m -> m.match(SInventory(1, _))));
		until(() -> false, 0.3);
		check("bienvenida: un jugador de antes, nunca", meta(ol) == null && sess(ol).record.tuto == null && welcomes(bo, ol.id) == 0 && welcomes(ol, ol.id) == 0);
		// sin lineas de conexion (regla ChatRules.JOINS a 0): nada, y ya no la espera
		ad.client.send(CAdmin(AChatRule, 0, "joins=0"));
		until(() -> server.chatLog.rule(ChatRules.JOINS) == 0);
		var lo = add(new TestClient("Lou", secret(155)));
		join(lo, 55107);
		newGame(lo, false);
		until(() -> false, 0.3);
		check("bienvenida: sin lineas de conexion, nada", welcomes(bo, lo.id) == 0 && welcomes(lo, lo.id) == 0 && meta(lo) == "0");
		ad.client.send(CAdmin(AChatRule, 0, "joins=1"));
		until(() -> server.chatLog.rule(ChatRules.JOINS) == 1);
		// el jugador del anfitrion (en memoria): su partida en su propio servidor, nada
		var ho = add(new TestClient("Hal", secret(156)));
		ho.local(server.connectLocal());
		until(() -> ho.welcome != null);
		newGame(ho, false);
		until(() -> false, 0.3);
		check("bienvenida: el jugador del anfitrion, nada", welcomes(bo, ho.id) == 0 && welcomes(ho, ho.id) == 0);
		// Kim empieza el tutorial y el servidor vuelve a arrancar: la sigue esperando, una vez; los demas no la tienen otra vez
		var ki = add(new TestClient("Kim", secret(157)));
		join(ki, 55107);
		newGame(ki, true);
		check("bienvenida: Kim la espera", meta(ki) == "1");
		server.stop();
		for( c in clients ) c.client.close();
		clients = [];
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55117);
		var bo2 = add(new TestClient("Bob", secret(151)));
		join(bo2, 55117);
		var ki2 = add(new TestClient("Kim", secret(157)));
		join(ki2, 55117);
		until(() -> ki2.has(m -> m.match(SRecord(_))));
		var ug2 = add(new TestClient("Ugo", secret(153)));
		join(ug2, 55117);
		until(() -> false, 0.5);
		check("bienvenida: tras volver a arrancar, nada al entrar", allWelcomes(bo2) == 0 && allWelcomes(ki2) == 0 && allWelcomes(ug2) == 0);
		ki2.client.send(CEcon(1, EEndTutorial, "", 0));
		check("bienvenida: tras volver a arrancar, la que esperaba al acabar el tutorial", until(() -> welcomes(bo2, ki2.id) == 1 && welcomes(ki2, ki2.id) == 1
			&& welcomes(ug2, ki2.id) == 1));
		until(() -> false, 0.3);
		check("bienvenida: y solo esa", allWelcomes(bo2) == 1 && meta(ki2) == "0");
		server.stop();
		clients = [];
	}

	/**
	 * Cesiones (CTransfer): un jugador recibe como mucho un planeta cedido al dia (fecha del servidor, ServerStats.dayKey), se lo den
	 * uno u otros; a otro jugador si se cede. El dia queda en la base (meta ServerDb.TRANSFER_KEY + uid): sigue tras volver a
	 * arrancar el servidor, y al dia siguiente (aqui, el dia guardado envejecido) se puede otra vez
	 */
	/**
	 * Abandonar un planeta cedido, con su galaxia y su numero (CLeaveAccess de su propietario): aunque su galaxia tenga licencia
	 * de uno con el mismo numero y otro cedido de otra galaxia lo lleve tambien (CAbandon, solo con el numero, no sabria cual)
	 */
	static function receivedAbandonTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		var port = 55172;
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", port);
		clients = [];
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		function join( name : String, n : Int ) : TestClient {
			var c = add(new TestClient(name, secret(n)));
			c.tcp(port);
			until(() -> c.welcome != null);
			c.client.send(CNewGame(false));
			until(() -> c.has(m -> m.match(SRecord(_))));
			return c;
		}
		// planetas de la galaxia de c que no son el principal, con su fila (planetRow, sin generarlos)
		function planets( c : TestClient ) : Array<Int> {
			var s = sess(c), out = [];
			for( sy in ExpData.ExpOffline.make(s.record.uni.seed, s.record.uni.start).systems ) for( p in sy.planets )
				if( !Licenses.isMain(s.record.uni, p.id) && @:privateAccess server.worlds.planetRow(s, p.id) != null ) out.push(p.id);
			return out;
		}
		function ownerOf( galaxy : TestClient, pid : Int ) {
			var r = server.db.getPlanet(sess(galaxy).uid + ":" + pid);
			return r == null ? null : r.owner;
		}
		var ana = join("Ana", 220), ben = join("Ben", 221), cai = join("Cai", 222);
		var pc = planets(cai), x = -1;
		for( p in planets(ana) ) if( x < 0 && pc.indexOf(p) >= 0 ) x = p;
		check("cesiones, abandono: un numero de planeta en las dos galaxias", x >= 0);
		var bs = sess(ben);
		// Ben tiene licencia del suyo con ese numero
		if( !Licenses.has(bs.record.uni, x) ) bs.record.uni.licenses.push(x);
		ana.client.send(CTransfer(x, ben.id));
		until(() -> noticeCount(ben, "mp.transfer.got") == 1);
		// el dia siguiente para Ben (una cesion al dia), y otro con el mismo numero, de Cai
		server.db.begin();
		server.db.setMeta(ServerDb.TRANSFER_KEY + bs.uid, ServerStats.dayKey(Sys.time() - 86400));
		server.db.commit();
		cai.client.send(CTransfer(x, ben.id));
		until(() -> noticeCount(ben, "mp.transfer.got") == 2);
		check("cesiones, abandono: Ben tiene los dos cedidos y la licencia del suyo", ownerOf(ana, x) == bs.uid && ownerOf(cai, x) == bs.uid
			&& Licenses.has(bs.record.uni, x));
		ben.client.send(CLeaveAccess(server.db.pubOf(sess(ana).uid), x));
		check("cesiones, abandono: el de Ana, por su galaxia", until(() -> ben.notice("abandon.freed")) && ownerOf(ana, x) == null
			&& Licenses.isAbandoned(sess(ana).record.uni, x), ownerOf(ana, x));
		check("cesiones, abandono: el de Cai y la licencia de Ben siguen", ownerOf(cai, x) == bs.uid && Licenses.has(bs.record.uni, x));
		ben.client.send(CLeaveAccess(server.db.pubOf(sess(cai).uid), x));
		check("cesiones, abandono: y el de Cai", until(() -> ownerOf(cai, x) == null) && noticeCount(ben, "abandon.freed") == 2
			&& Licenses.has(bs.record.uni, x));
		server.stop();
		clients = [];
		deleteDir(dir);
	}

	static function transferTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		var port = 55143;
		function start() {
			server = new GameServer(dir);
			server.genBudgetMs = 50;
			server.listen("127.0.0.1", port);
			clients = [];
		}
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		function join( name : String, n : Int ) : TestClient {
			var c = add(new TestClient(name, secret(n)));
			c.tcp(port);
			until(() -> c.welcome != null);
			return c;
		}
		function newGame( c : TestClient ) {
			c.client.send(CNewGame(false));
			until(() -> c.has(m -> m.match(SRecord(_))));
		}
		// n planetas de la galaxia de c, sin pisar: planetRow les da su fila sin generarlos (ninguno es el principal)
		function planets( c : TestClient, n : Int ) : Array<Int> {
			var s = sess(c), out = [];
			for( sy in ExpData.ExpOffline.make(s.record.uni.seed, s.record.uni.start).systems ) for( p in sy.planets )
				if( out.length < n && !Licenses.isMain(s.record.uni, p.id) && @:privateAccess server.worlds.planetRow(s, p.id) != null ) out.push(p.id);
			return out;
		}
		function owner( galaxy : TestClient, pid : Int ) return server.db.getPlanet(sess(galaxy).uid + ":" + pid).owner;
		function day( c : TestClient ) return server.db.meta(ServerDb.TRANSFER_KEY + sess(c).uid);
		start();
		var ana = join("Ana", 160), ben = join("Ben", 161), xia = join("Xia", 162), yan = join("Yan", 163);
		for( c in [ana, ben, xia, yan] ) newGame(c);
		var pa = planets(ana, 2), pb = planets(ben, 3);
		check("cesiones: planetas que ceder", pa.length == 2 && pb.length == 3, pa + " " + pb);
		var today = ServerStats.dayKey(Sys.time());
		ana.client.send(CTransfer(pa[0], xia.id));
		check("cesiones: la primera del dia pasa", until(() -> xia.notice("mp.transfer.got")) && owner(ana, pa[0]) == sess(xia).uid
			&& day(xia) == today, day(xia));
		// otra a Xia el mismo dia: ni del mismo ni de otro. El que cede recibe el aviso y nada cambia
		check("cesiones: otra del mismo jugador, el mismo dia: no", newNotice(ana, "mp.transfer.daily", () -> ana.client.send(CTransfer(pa[1], xia.id)))
			&& owner(ana, pa[1]) == sess(ana).uid);
		check("cesiones: de otro jugador, el mismo dia: no", newNotice(ben, "mp.transfer.daily", () -> ben.client.send(CTransfer(pb[0], xia.id)))
			&& owner(ben, pb[0]) == sess(ben).uid && ben.has(m -> m.match(SNotice("mp.transfer.daily", ["Xia"])))
			&& noticeCount(xia, "mp.transfer.got") == 1 && !ben.notice("mp.transfer.done"));
		ben.client.send(CTransfer(pb[0], yan.id));
		check("cesiones: a otro jugador, si", until(() -> yan.notice("mp.transfer.got")) && owner(ben, pb[0]) == sess(yan).uid && day(yan) == today);
		// tras volver a arrancar el servidor sigue contado
		server.worlds.commit();
		server.stop();
		start();
		ana = join("Ana", 160);
		ben = join("Ben", 161);
		xia = join("Xia", 162);
		yan = join("Yan", 163);
		check("cesiones: tras volver a arrancar, el dia sigue en la base", day(xia) == today, day(xia));
		check("cesiones: tras volver a arrancar, sigue sin poder", newNotice(ben, "mp.transfer.daily", () -> ben.client.send(CTransfer(pb[1], xia.id)))
			&& owner(ben, pb[1]) == sess(ben).uid && !xia.notice("mp.transfer.got"));
		// al dia siguiente (el dia guardado, envejecido): otra vez
		server.db.begin();
		server.db.setMeta(ServerDb.TRANSFER_KEY + sess(xia).uid, ServerStats.dayKey(Sys.time() - 86400));
		server.db.commit();
		ben.client.send(CTransfer(pb[1], xia.id));
		check("cesiones: al dia siguiente, otra vez", until(() -> xia.notice("mp.transfer.got")) && owner(ben, pb[1]) == sess(xia).uid
			&& day(xia) == today, day(xia));
		server.stop();
		clients = [];
		deleteDir(dir);
	}

	/** anuncios de una anomalia muy rara (STalk del canal CServer, RareFind.talk) que le han llegado a c: del jugador from y de id */
	static function rareFinds( c : TestClient, from : Int, id : String ) : Int {
		return Lambda.count(c.msgs, m -> switch( m ) {
			case STalk(f, _, ch, t): var r = RareFind.parse(t); f == from && ch == (CServer : Int) && r != null && r.id == id;
			default: false;
		});
	}

	/** todos los anuncios de anomalias muy raras que le han llegado a c */
	static function allRareFinds( c : TestClient ) : Int {
		return Lambda.count(c.msgs, m -> switch( m ) { case STalk(_, _, ch, t): ch == (CServer : Int) && RareFind.parse(t) != null; default: false; });
	}

	/** las frases de cada anomalia muy rara (RareFind) en Lang, en los tres idiomas, con el pseudo una vez; y lo que lee el cliente */
	static function rareFindTextsTest() {
		var lang = Lang.cur, bad = [];
		for( l in 0...Lang.CODES.length ) {
			Lang.cur = l;
			for( k in RareFind.allKeys() ) {
				var t = Lang.t(k);
				if( t == k || t.split("%n%").length != 2 ) bad.push(Lang.CODES[l] + ":" + k);
			}
		}
		Lang.cur = lang;
		check("anomalias raras: todas las frases en los tres idiomas, con el pseudo", bad.length == 0, bad.join(" "));
		var r = RareFind.parse(RareFind.talk("pyramid", RareFind.LINES - 1));
		check("anomalias raras: el anuncio se lee", r != null && r.id == "pyramid" && r.line == RareFind.LINES - 1);
		check("anomalias raras: lo demas no es un anuncio", RareFind.parse(Msg.TALK_WELCOME) == null && RareFind.parse("find:crater:0") == null
			&& RareFind.parse("find:pyramid:" + RareFind.LINES) == null && RareFind.parse("find:pyramid") == null && RareFind.parse("find:pyramid:x") == null);
	}

	/**
	 * Anomalias muy raras (RareFind, ServerWorlds.moved, GameServer.rareFind): la primera vez que alguien entra en una, una linea
	 * para todos los conectados (el tambien, y los que estan en el espacio), con su pseudo; dos seguidas, las dos (sin espera).
	 * Nada en una anomalia comun, ni al volver a entrar, ni en creativo (no cuenta: el primero que entra despues la anuncia), ni
	 * para el segundo que entra, tampoco tras volver a arrancar el servidor
	 */
	static function rareFindTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55109);
		clients = [];
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		function go( c : TestClient, x : Float, y : Float ) {
			c.client.send(CState({ id : 0, x : x, y : y, z : 41., yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		}
		// anomalias de prueba en el planeta (en vez de las suyas, que salen donde quieren): una comun y tres raras, lejos unas de otras
		function fakeAnomalies( inst : PlanetInstance ) {
			var l = inst.world.anomalies();
			l.splice(0, l.length);
			for( a in [{ n : "crater", x : 10, y : 10 }, { n : "pyramid", x : 60, y : 10 }, { n : "robot", x : 10, y : 60 }, { n : "capsule", x : 60, y : 60 }] )
				l.push({ x : a.x, y : a.y, z : 40, n : a.n, id : a.n, box : [0, 0, 40, 3, 3, 43] });
		}
		function wait() until(() -> false, 0.3);
		// Ada (la primera: administradora, en creativo) y Pia en sus planetas; Sam en el espacio
		var ad = add(new TestClient("Ada", secret(160)));
		var pi = add(new TestClient("Pia", secret(161)));
		var sa = add(new TestClient("Sam", secret(162)));
		for( c in [ad, pi, sa] ) {
			c.tcp(55109);
			until(() -> c.welcome != null);
			c.client.send(CNewGame(false));
			until(() -> c.has(m -> m.match(SRecord(_))));
		}
		check("anomalias raras: Pia aterriza", lands(pi) == true);
		var inst = sess(pi).instance;
		check("anomalias raras: su planeta se genera", until(() -> inst.ready(), 30));
		fakeAnomalies(inst);
		go(pi, 11.5, 11.5);
		wait();
		check("anomalias raras: una comun, nada", allRareFinds(ad) + allRareFinds(pi) + allRareFinds(sa) == 0
			&& @:privateAccess server.stats.seen.exists(sess(pi).uid + "|" + inst.key + "|0"));
		go(pi, 61.5, 11.5);
		check("anomalias raras: Pia entra en la piramide: para todos, ella tambien", until(() -> rareFinds(ad, pi.id, "pyramid") == 1
			&& rareFinds(pi, pi.id, "pyramid") == 1 && rareFinds(sa, pi.id, "pyramid") == 1));
		check("anomalias raras: con su pseudo", sa.has(m -> switch( m ) { case STalk(f, n, _, t): f == pi.id && n == "Pia" && RareFind.parse(t) != null; default: false; }));
		go(pi, 100.5, 100.5);
		wait();
		go(pi, 61.5, 11.5);
		go(pi, 11.5, 61.5);
		check("anomalias raras: dos seguidas, las dos; volver a entrar, nada", until(() -> rareFinds(sa, pi.id, "robot") == 1 && rareFinds(pi, pi.id, "robot") == 1)
			&& rareFinds(sa, pi.id, "pyramid") == 1 && allRareFinds(sa) == 2);
		// Ada va (Rejoindre): en creativo la capsula no cuenta; en aventura, la piramide ya descubierta nada, la capsula si
		check("anomalias raras: Ada llega", staffJoins(ad, pi.id).ok == true && sess(ad).instance == inst && sess(ad).creative);
		go(ad, 61.5, 61.5);
		wait();
		check("anomalias raras: en creativo, nada", allRareFinds(sa) == 2);
		ad.client.send(CSetMode(false));
		until(() -> !sess(ad).creative);
		go(ad, 61.5, 11.5);
		wait();
		check("anomalias raras: la segunda en entrar, nada (sale en el Historial)", allRareFinds(sa) == 2
			&& @:privateAccess server.stats.seen.exists(sess(ad).uid + "|" + inst.key + "|1"));
		go(ad, 100.5, 100.5);
		wait();
		go(ad, 61.5, 61.5);
		check("anomalias raras: la capsula, que nadie habia descubierto (en creativo no cuenta)", until(() -> rareFinds(sa, ad.id, "capsule") == 1
			&& rareFinds(pi, ad.id, "capsule") == 1 && rareFinds(ad, ad.id, "capsule") == 1));
		// el servidor vuelve a arrancar: el robot de Pia sigue descubierto para Ada
		server.stop();
		for( c in clients ) c.client.close();
		clients = [];
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55119);
		var pi2 = add(new TestClient("Pia", secret(161)));
		var ad2 = add(new TestClient("Ada", secret(160)));
		for( c in [pi2, ad2] ) {
			c.tcp(55119);
			until(() -> c.welcome != null);
			until(() -> c.has(m -> m.match(SRecord(_))));
		}
		check("anomalias raras: tras volver a arrancar, Pia aterriza en su planeta", lands(pi2) == true && sess(pi2).instance.key == inst.key);
		var inst2 = sess(pi2).instance;
		until(() -> inst2.ready(), 30);
		fakeAnomalies(inst2);
		check("anomalias raras: tras volver a arrancar, Ada vuelve (en aventura)", staffJoins(ad2, pi2.id).ok == true && !sess(ad2).creative);
		go(ad2, 11.5, 61.5);
		wait();
		check("anomalias raras: tras volver a arrancar, el robot ya descubierto, nada", allRareFinds(pi2) + allRareFinds(ad2) == 0
			&& @:privateAccess server.stats.seen.exists(sess(ad2).uid + "|" + inst.key + "|2"));
		server.stop();
		clients = [];
	}

	/** SPlanetLost que le han llegado a c */
	static function noticeLost( c : TestClient ) : Int return Lambda.count(c.msgs, m -> m.match(SPlanetLost(_)));

	/** c pide el Chat de la Administracion (QChat, arg): la respuesta (SAdminChat) o null si no llega (o un aviso, notice) */
	static function chatQuery( c : TestClient, arg : String ) : { total : Int, list : Array<NetChatLine>, notice : String } {
		var from = c.msgs.length;
		c.client.send(CAdminQuery(QChat, arg));
		var r = null;
		until(() -> {
			for( i in from...c.msgs.length ) switch( c.msgs[i] ) {
				case SAdminChat(t, l): r = { total : t, list : l, notice : null };
				case SNotice(k, _) if( StringTools.startsWith(k, "mp.admin.") ): r = { total : -1, list : [], notice : k };
				default:
			}
			r != null;
		});
		return r;
	}

	static function chatMsgs( r : { total : Int, list : Array<NetChatLine>, notice : String } ) : String {
		return r == null ? "null" : r.notice != null ? r.notice : r.total + ": " + [for( l in r.list ) l.name + (l.to != "" ? ">" + l.to : "") + "[" + l.place + "] " + l.msg].join(" | ");
	}

	/**
	 * Administracion, Chat (QChat): el servidor guarda los mensajes del mundo y del planeta (con su tipo) y los privados (de quien a
	 * quien), con la hora y el papel de cada uno. Los publicos, moderadores y administradores; los privados, solo los administradores
	 * (a un moderador se le niegan) y nada a un jugador. Filtros por jugador (el que habla o al que va) y por texto (sin mayusculas ni
	 * acentos; el texto puede llevar "|"). Cada lista guarda unos miles y olvida lo mas viejo, y sigue ahi al volver a arrancar
	 */
	static function chatLogTest( dir : String ) {
		// el argumento de CAdminQuery (AdminArgs): cualquier valor llega igual y en cualquier orden; un "%" suelto se queda
		var argsOk = true;
		for( v in ["", "%", "|", "%7C", "%7c", "%25", "a|b%c", "50 %|% 7C", "é😀|%", "=|="] ) {
			var f = AdminArgs.parse("y=" + AdminArgs.value(v + "|") + "|x=1|v=" + AdminArgs.value(v));
			if( f.get("v") != v || f.get("y") != v + "|" || f.get("x") != "1" ) argsOk = false;
		}
		check("AdminArgs: los valores llegan enteros", argsOk);
		var fa = AdminArgs.parse("p=50%|s=%zz|=x|q");
		check("AdminArgs: un % suelto se queda; partes sin clave, nada", fa.get("p") == "50%" && fa.get("s") == "%zz" && !fa.exists("") && !fa.exists("q"));
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55103);
		clients = [];
		var ad = add(new TestClient("Ada", secret(140)));
		var mo = add(new TestClient("Moe", secret(141)));
		var pl = add(new TestClient("Pia", secret(142)));
		for( c in [ad, mo, pl] ) {
			c.tcp(55103);
			until(() -> c.welcome != null);
			c.client.send(CNewGame(false));
			until(() -> c.has(m -> m.match(SRecord(_))));
		}
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		ad.client.send(CAdmin(APromote, mo.id, ""));
		check("chat: Moe moderador", until(() -> sess(mo).role == Manager));
		ad.client.send(CTalk(CWorld, 0, "Bonjour le MONDE"));
		pl.client.send(CTalk(CPlanet, 0, "salut l'espace"));
		check("chat: los mensajes llegan", until(() -> mo.heard("Bonjour le MONDE") && pl.heard("salut l'espace")));
		check("chat: Pia aterriza en su planeta", lands(pl) == true);
		var biome = sess(pl).instance.row.biome;
		pl.client.send(CTalk(CPlanet, 0, "sur ma planète"));
		pl.client.send(CTalk(CPrivate, ad.id, "secret pour Ada"));
		check("chat: privado de Pia a Ada", until(() -> ad.heard("secret pour Ada")));
		mo.client.send(CTalk(CPrivate, pl.id, "chut a|b"));
		check("chat: privado de Moe a Pia", until(() -> pl.heard("chut a|b") && pl.heard("sur ma planète")));
		// un jugador: nada
		var r = chatQuery(pl, "c=p");
		check("chat: un jugador no lo ve", r != null && r.notice == "mp.admin.denied", chatMsgs(r));
		// el moderador: los publicos, del mas nuevo, con el tipo de planeta y el papel; los privados no
		r = chatQuery(mo, "c=p|p=|s=");
		check("chat: el moderador ve los publicos, del mas nuevo", r != null && r.total == 3 && r.list.length == 3 && r.list[0].msg == "sur ma planète"
			&& r.list[1].msg == "salut l'espace" && r.list[2].msg == "Bonjour le MONDE", chatMsgs(r));
		check("chat: canal, planeta (o el espacio) y papel de cada uno", r != null && r.list.length == 3 && r.list[0].chan == (CPlanet : Int) && r.list[0].place == biome
			&& r.list[1].chan == (CPlanet : Int) && r.list[1].place == "" && r.list[2].chan == (CWorld : Int) && r.list[2].role == (Owner : Int)
			&& r.list[0].role == (Player : Int) && r.list[0].name == "Pia" && r.list[0].to == "" && r.list[0].t > Sys.time() - 60, chatMsgs(r));
		r = chatQuery(mo, "c=v");
		check("chat: al moderador se le niegan los privados", r != null && r.notice == "mp.admin.adminonly", chatMsgs(r));
		// el administrador: los privados tambien, de quien a quien
		r = chatQuery(ad, "c=v");
		check("chat: el administrador ve los privados, del mas nuevo", r != null && r.total == 2 && r.list[0].msg == "chut a|b" && r.list[0].name == "Moe"
			&& r.list[0].role == (Manager : Int) && r.list[0].to == "Pia" && r.list[0].toRole == (Player : Int) && r.list[0].chan == (CPrivate : Int)
			&& r.list[1].msg == "secret pour Ada" && r.list[1].to == "Ada" && r.list[1].toRole == (Owner : Int), chatMsgs(r));
		r = chatQuery(ad, "c=p");
		check("chat: el administrador ve los publicos (sin los privados)", r != null && r.total == 3, chatMsgs(r));
		// filtros
		r = chatQuery(ad, "c=p|p=PI");
		check("chat: por jugador (el que habla)", r != null && r.total == 2 && r.list[0].name == "Pia" && r.list[1].name == "Pia", chatMsgs(r));
		r = chatQuery(ad, "c=v|p=ada");
		check("chat: por jugador (al que va un privado)", r != null && r.total == 1 && r.list[0].msg == "secret pour Ada", chatMsgs(r));
		r = chatQuery(mo, "c=p|s=monde");
		check("chat: por texto, sin mayusculas", r != null && r.total == 1 && r.list[0].msg == "Bonjour le MONDE", chatMsgs(r));
		r = chatQuery(mo, "c=p|s=PLANETE");
		check("chat: por texto, sin acentos", r != null && r.total == 1 && r.list[0].msg == "sur ma planète", chatMsgs(r));
		r = chatQuery(ad, "c=v|p=moe|s=" + AdminArgs.value("a|b"));
		check("chat: el texto buscado puede llevar |", r != null && r.total == 1 && r.list[0].msg == "chut a|b", chatMsgs(r));
		r = chatQuery(mo, "c=p|p=pia|s=monde");
		check("chat: jugador y texto juntos", r != null && r.total == 0 && r.list.length == 0, chatMsgs(r));
		chatRulesAndReplay(ad, mo, pl, biome);
		// "|" y "%" en el jugador y en el texto buscados (AdminArgs): llegan enteros, en cualquier orden (despues de los mensajes de
		// antes al entrar, chatRulesAndReplay: esta linea no es de nadie conectado)
		server.chatLog.add(CWorld, "Zo|é%", "0123456789abcdec", Player, "", "", "a 100% |ok|%7C");
		r = chatQuery(ad, "c=p|p=" + AdminArgs.value("O|E%") + "|s=" + AdminArgs.value("0% |ok|%7c"));
		check("chat: un jugador buscado con | y %", r != null && r.total == 1 && r.list[0].name == "Zo|é%" && r.list[0].msg == "a 100% |ok|%7C", chatMsgs(r));
		r = chatQuery(ad, "c=p|s=" + AdminArgs.value("|ok|%7C|") + "|p=" + AdminArgs.value("o|"));
		check("chat: el texto buscado entero (con | al final no esta)", r != null && r.total == 0, chatMsgs(r));
		// lo mas largo que se puede pedir (un pseudo y un texto llenos de "|", 3 caracteres cada uno): ni se corta ni echa al que pide
		r = chatQuery(ad, "c=v|o=p|p=" + AdminArgs.value(StringTools.rpad("", "|", Msg.NAME_MAX)) + "|s=" + AdminArgs.value(StringTools.rpad("", "|", Msg.ADMIN_SEARCH)));
		check("chat: la busqueda mas larga, escapada", r != null && r.total == 0 && ad.kicked == null, chatMsgs(r));
		// los 100 ultimos y el total; el resto se olvida pasado el tope
		var log = server.chatLog;
		var cap = ServerChatLog.BLOCK * ServerChatLog.SLOTS;
		for( i in 0...cap + 600 ) log.add(CWorld, "Bot", "0123456789abcdef", Player, "", "", "mensaje " + i);
		var kept = log.size(false);
		check("chat: los publicos tienen tope (y olvidan lo mas viejo)", kept <= cap && kept >= cap - ServerChatLog.BLOCK, "" + kept);
		r = chatQuery(ad, "c=p");
		check("chat: los 100 ultimos de todos", r != null && r.total == kept && r.list.length == Msg.ADMIN_CHAT && r.list[0].msg == "mensaje " + (cap + 599)
			&& r.list[99].msg == "mensaje " + (cap + 500), chatMsgs(r).substr(0, 200));
		r = chatQuery(ad, "c=p|s=monde");
		check("chat: lo mas viejo se ha olvidado", r != null && r.total == 0, chatMsgs(r));
		check("chat: los privados aparte (no se pierden)", log.size(true) == 3);
		// el orden, en el servidor y sobre todo lo guardado: por jugador salen los de Abe, aunque no esten entre los 100 mas nuevos
		for( i in 0...3 ) log.add(CPrivate, "Abe", "0123456789abcdee", Player, "", "", "abe " + i, "Ada", "fedcba9876543210", Owner);
		for( i in 0...150 ) log.add(CPrivate, "Zed", "0123456789abcded", Player, "", "", "zed " + i, "Ada", "fedcba9876543210", Owner);
		r = chatQuery(ad, "c=v|o=d");
		check("chat: por fecha, los 100 mas nuevos", r != null && r.total == 156 && r.list.length == Msg.ADMIN_CHAT && r.list[0].msg == "zed 149"
			&& r.list[99].msg == "zed 50", chatMsgs(r).substr(0, 200));
		r = chatQuery(ad, "c=v|o=p");
		check("chat: por jugador, de todo lo guardado (y los de cada uno del mas nuevo)", r != null && r.total == 156 && r.list.length == Msg.ADMIN_CHAT
			&& r.list[0].msg == "abe 2" && r.list[1].msg == "abe 1" && r.list[2].msg == "abe 0" && r.list[3].name != "Zed"
			&& r.list[6].msg == "zed 149" && r.list[99].msg == "zed 56" && Lambda.count(r.list, l -> l.name == "Zed") == 94, chatMsgs(r).substr(0, 300));
		r = chatQuery(ad, "c=v|o=p|p=e|s=1");
		check("chat: por jugador, con los filtros", r != null && r.total == 1 + 69 && r.list[0].msg == "abe 1" && r.list[1].msg == "zed 149"
			&& r.list[r.list.length - 1].name == "Zed", chatMsgs(r).substr(0, 200));
		for( i in 0...ServerChatLog.BLOCK * 2 + 10 ) log.add(CPrivate, "Bot", "0123456789abcdef", Player, "", "", "privado " + i, "Ada", "fedcba9876543210", Owner);
		log.flush();
		check("chat: en meta, solo SLOTS claves por lista", server.db.meta("chatlog:pub:" + (ServerChatLog.SLOTS - 1)) != null
			&& server.db.meta("chatlog:pub:" + ServerChatLog.SLOTS) == null && server.db.meta("chatlog:pub") != null);
		var pubBefore = log.size(false), privBefore = log.size(true);
		// sigue ahi al volver a arrancar
		server.stop();
		clients = [];
		server = new GameServer(dir);
		var log2 = server.chatLog;
		check("chat: al volver a arrancar, las mismas listas", log2.size(false) == pubBefore && log2.size(true) == privBefore,
			log2.size(false) + "/" + pubBefore + " " + log2.size(true) + "/" + privBefore);
		var q = log2.query(true, "", "");
		check("chat: al volver a arrancar, el mas nuevo primero (y de quien a quien)", q.total == privBefore && q.list[0].msg == "privado " + (ServerChatLog.BLOCK * 2 + 9)
			&& q.list[0].to == "Ada" && q.list[0].toRole == (Owner : Int) && q.list[q.list.length - 1].t > 0);
		q = log2.query(false, "pia", "");
		check("chat: al volver a arrancar, los filtros", q.total == 0 && log2.query(false, "bot", "mensaje " + (cap + 599)).total == 1);
		// lo que el servidor guarda roto no se lee (fromJson)
		check("chat: una fila rota no se lee", ServerChatLog.fromJson([1., 3, "a", "u", 0, "", "", "", 0, "m", ""]) == null
			&& ServerChatLog.fromJson([1., 0, "a", "u", 9, "", "", "", 0, "m", ""]) == null && ServerChatLog.fromJson("x") == null
			&& ServerChatLog.fromJson([1., 0, "a", "u", 0, "", "", "", 0, "m"]) == null && ServerChatLog.fromJson([1., 0, "a", "u", 0, "", "", "", 0, "m", ""]) != null);
		// las reglas siguen al volver a arrancar
		check("chat: al volver a arrancar, las mismas reglas", server.chatLog.rule(ChatRules.DEATH_GAP) == 10 && server.chatLog.rule(ChatRules.JOINS) == 0
			&& server.chatLog.rule(ChatRules.DEATHS) == 1);
		// al entrar otra vez (el servidor ha vuelto a arrancar): los ultimos del mundo y sus privados, y las reglas
		server.listen("127.0.0.1", 55103);
		var pl3 = add(new TestClient("Pia", secret(142)));
		pl3.tcp(55103);
		until(() -> pl3.welcome != null);
		var rp = replayed(pl3).filter(l -> l.chan != (CPlanet : Int));
		check("chat: tras volver a arrancar, los ultimos del mundo y sus privados", rp.length == ServerChatLog.REPLAY_WORLD + 2
			&& rp[rp.length - 1].msg == "mensaje " + (cap + 599) && Lambda.count(rp, l -> l.chan == (CPrivate : Int)) == 2
			&& !Lambda.exists(rp, l -> StringTools.startsWith(l.msg, "privado")), "" + rp.length);
		check("chat: tras volver a arrancar, las reglas al entrar", until(() -> rulesOf(pl3) != null) && ChatRules.get(rulesOf(pl3), ChatRules.JOINS) == 0
			&& ChatRules.get(rulesOf(pl3), ChatRules.DEATH_GAP) == 10);
		server.stop();
		clients = [];
	}

	/**
	 * El historial del chat se guarda poco despues de cada mensaje (ServerChatLog.tick, con el tiempo del servidor): SAVE_DELAY sin
	 * mensajes nuevos o, con mensajes seguidos, SAVE_MAX como mucho; no cada minuto. Sin parar el servidor (un cierre brusco), otra
	 * base abierta en el mismo archivo ya los tiene
	 */
	static function chatSaveTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		var path = dir + "/monde.sqlite";
		var db = new ServerDb(path);
		var log = new ServerChatLog(db);
		function saved( text : String ) : Bool {
			for( k in 0...ServerChatLog.SLOTS ) {
				var raw = db.meta("chatlog:pub:" + k);
				if( raw != null && raw.indexOf('"' + text + '"') >= 0 ) return true;
			}
			return false;
		}
		function say( text : String ) log.add(CWorld, "Ana", "0123456789abcdef", Player, "", "", text);
		say("hola 0");
		log.tick(0.5);
		check("chat guardado: no al momento", !saved("hola 0"));
		log.tick(1);
		say("hola 1");
		log.tick(ServerChatLog.SAVE_DELAY - 0.1);
		check("chat guardado: espera a que no haya mensajes nuevos", !saved("hola 0") && !saved("hola 1"));
		log.tick(0.2);
		check("chat guardado: poco despues del ultimo", saved("hola 0") && saved("hola 1"));
		// uno cada segundo: se guarda igual cada SAVE_MAX
		for( k in 0...12 ) {
			say("seguido " + k);
			log.tick(1);
		}
		check("chat guardado: con mensajes seguidos, como mucho SAVE_MAX", saved("seguido 9") && !saved("seguido 10"));
		log.tick(ServerChatLog.SAVE_DELAY);
		check("chat guardado: y el resto despues", saved("seguido 11"));
		// sin parar ni cerrar (un cierre brusco): otra base en el mismo archivo los lee todos
		var db2 = new ServerDb(path);
		var q = new ServerChatLog(db2).query(false, "", "");
		check("chat guardado: sin parar el servidor no se pierde nada", q.total == 14 && q.list[0].msg == "seguido 11", "" + q.total);
		db2.close();
		db.close();
	}

	/** los mensajes de antes que han llegado a c (SChatReplay), en orden */
	static function replayed( c : TestClient ) : Array<NetChatLine> {
		until(() -> c.has(m -> m.match(SChatReplay(_))), 2);
		var out = [];
		for( m in c.msgs ) switch( m ) { case SChatReplay(l): out = out.concat(l); default: }
		return out;
	}

	/** las ultimas reglas del chat que le han llegado a c (SChatRules); null si ninguna */
	static function rulesOf( c : TestClient ) : Array<NetStat> {
		var r = null;
		for( m in c.msgs ) switch( m ) { case SChatRules(l): r = l; default: }
		return r;
	}

	/**
	 * Reglas del chat (CAdmin AChatRule): solo un administrador (un moderador y un jugador no); valen al momento para todos (SChatRules)
	 * y en el servidor (sin avisos de muerte, un plazo); un valor que no existe no cambia nada. Los mensajes de antes al entrar: los
	 * ultimos del mundo y sus privados, nunca los de otros; al llegar a un planeta, los de ese planeta (no los del espacio)
	 */
	static function chatRulesAndReplay( ad : TestClient, mo : TestClient, pl : TestClient, biome : String ) {
		var log = server.chatLog;
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		check("chat: las reglas al entrar", rulesOf(ad) != null && ChatRules.get(rulesOf(ad), ChatRules.DEATHS) == 1 && ChatRules.get(rulesOf(ad), ChatRules.DEATH_GAP) == 5);
		mo.client.send(CAdmin(AChatRule, 0, "deaths=0"));
		pl.client.send(CAdmin(AChatRule, 0, "deaths=0"));
		check("chat: reglas, ni un moderador ni un jugador", until(() -> mo.notice("mp.admin.adminonly") && pl.notice("mp.admin.denied")) && log.rule(ChatRules.DEATHS) == 1);
		ad.client.send(CAdmin(AChatRule, 0, "deathgap=10"));
		check("chat: el administrador cambia una regla, llega a todos", until(() -> ChatRules.get(rulesOf(pl), ChatRules.DEATH_GAP) == 10
			&& ChatRules.get(rulesOf(mo), ChatRules.DEATH_GAP) == 10) && log.rule(ChatRules.DEATH_GAP) == 10);
		ad.client.send(CAdmin(AChatRule, 0, "deathgap=7"));
		ad.client.send(CAdmin(AChatRule, 0, "nada=1"));
		until(() -> false, 0.3);
		check("chat: un valor o una regla que no existe no cambia nada", log.rule(ChatRules.DEATH_GAP) == 10 && log.rule("nada") == 1 && rulesOf(ad).length == ChatRules.KEYS.length);
		// sin avisos de muerte: nadie sabe nada; con ellos, si
		ad.client.send(CAdmin(AChatRule, 0, "deaths=0"));
		until(() -> ChatRules.get(rulesOf(mo), ChatRules.DEATHS) == 0);
		var n = deathsHeard(mo).length;
		until(() -> false, 1.1);
		pl.client.send(CDied(DLava));
		until(() -> false, 0.5);
		check("chat: sin avisos de muerte, nada", deathsHeard(mo).length == n);
		ad.client.send(CAdmin(AChatRule, 0, "deaths=1"));
		until(() -> ChatRules.get(rulesOf(mo), ChatRules.DEATHS) == 1);
		pl.client.send(CDied(DLava));
		check("chat: con avisos de muerte, otra vez", until(() -> deathsHeard(mo).length > n));
		ad.client.send(CAdmin(AChatRule, 0, "joins=0"));
		check("chat: las entradas y salidas, quitadas para todos", until(() -> ChatRules.get(rulesOf(pl), ChatRules.JOINS) == 0) && log.rule(ChatRules.JOINS) == 0);
		// Ada manda un privado a Moe: Pia no lo ve nunca
		ad.client.send(CTalk(CPrivate, mo.id, "entre nous"));
		check("chat: privado de Ada a Moe", until(() -> mo.heard("entre nous")));
		// Pia vuelve a entrar: el mundo y sus privados (mandados y recibidos), no los de otros ni los de planetas
		pl.client.close();
		clients.remove(pl);
		var pl2 = add(new TestClient("Pia", secret(142)));
		pl2.tcp(55103);
		until(() -> pl2.welcome != null);
		// vuelve a su planeta (estaba en el): los de ese planeta llegan aparte
		var all = replayed(pl2);
		var rp = all.filter(l -> l.chan != (CPlanet : Int));
		var msgs = [for( l in rp ) l.msg];
		check("chat: al entrar, el mundo y sus privados, del mas viejo", msgs.join("/") == "Bonjour le MONDE/secret pour Ada/chut a|b", msgs.join(" / "));
		var planet = [for( l in all ) if( l.chan == (CPlanet : Int) ) l.msg];
		check("chat: de vuelta en su planeta, los de ese planeta (no los del espacio)", planet.join("/") == (sess(pl2).instance == null ? "" : "sur ma planète"),
			planet.join(" / "));
		check("chat: al entrar, de quien a quien y su papel", rp.length == 3 && rp[0].role == (Owner : Int) && rp[1].name == "Pia" && rp[1].to == "Ada"
			&& rp[1].toRole == (Owner : Int) && rp[2].name == "Moe" && rp[2].role == (Manager : Int) && rp[2].to == "Pia" && rp[0].t < rp[1].t);
		check("chat: al entrar, las reglas de ahora", until(() -> rulesOf(pl2) != null) && ChatRules.get(rulesOf(pl2), ChatRules.JOINS) == 0);
		var mo2 = add(new TestClient("Moe", secret(141)));
		mo.client.close();
		clients.remove(mo);
		until(() -> false, 0.2);
		mo2.tcp(55103);
		until(() -> mo2.welcome != null);
		msgs = [for( l in replayed(mo2) ) l.msg];
		check("chat: los privados solo a los dos", msgs.indexOf("entre nous") >= 0 && msgs.indexOf("chut a|b") >= 0 && msgs.indexOf("secret pour Ada") < 0, msgs.join(" / "));
		// al llegar a un planeta: los de ese planeta (no los del espacio)
		var from = ad.msgs.length;
		var r = staffJoins(ad, pl2.id);
		if( r.ok != true ) {
			// Pia en el espacio tras volver a entrar: aterriza otra vez
			lands(pl2);
			r = staffJoins(ad, pl2.id);
		}
		var got = [];
		until(() -> {
			got = [];
			for( i in from...ad.msgs.length ) switch( ad.msgs[i] ) { case SChatReplay(l): got = got.concat(l); default: }
			got.length > 0;
		});
		check("chat: al llegar a un planeta, los de ese planeta", r.ok == true && got.length == 1 && got[0].msg == "sur ma planète" && got[0].place == biome
			&& got[0].chan == (CPlanet : Int), Std.string(r) + " " + [for( l in got ) l.msg].join(" / "));
	}

	/** donde esta id en la lista de jugadores de c (lo ultimo que le ha llegado; null si nada) */
	static function seenPlace( c : TestClient, id : Int ) : String {
		var at : String = null;
		for( m in c.msgs ) switch( m ) {
			case SPlayers(l): for( p in l ) if( p.id == id ) at = p.place;
			case SUserJoin(p) if( p.id == id ): at = p.place;
			default:
		}
		return at;
	}

	static function joinsOf( c : TestClient, id : Int ) : Int {
		return Lambda.count(c.msgs, m -> switch( m ) { case SUserJoin(p): p.id == id; default: false; });
	}

	/** derechos (Grant) de c en la ultima lista de jugadores que le ha llegado (-1 sin lista) */
	/** los derechos de id en la lista de jugadores de c (lo ultimo que le ha llegado; -1 si nada) */
	/**
	 * Administracion en el mundo de prueba (w, propietario, en el planeta inst; st = su sitio): lo roto cuenta en Estadisticas y la
	 * primera entrada en una anomalia la ve el servidor (CState, no en creativo) y sale en el Historial
	 */
	static function adminWorldChecks( w : TestClient, inst : PlanetInstance, st : NetState ) {
		check("administracion: los bloques rotos cuentan", server.stats.count("break") >= 1, "" + server.stats.count("break"));
		var an = inst.world.anomalies();
		if( an.length > 0 ) {
			var wasCreative = @:privateAccess server.sessionById(w.id).creative;
			w.client.send(CSetMode(false));
			until(() -> !@:privateAccess server.sessionById(w.id).creative);
			var a = an[0];
			w.client.send(CState({ id : 0, x : a.x + 0.5, y : a.y + 0.5, z : a.z + 1., yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
			w.client.send(CAdminQuery(QHistory, ""));
			check("administracion: la anomalia descubierta sale en el Historial", until(() -> w.has(m -> switch( m ) {
				case SAdminHistory(t, l): t >= 1 && l.length > 0 && l[0].anomaly == a.n && l[0].name == "Wanda";
				default: false;
			})), w.lastEvent());
			w.client.send(CAdminQuery(QHistory, "a=nada"));
			check("administracion: el Historial filtra por anomalia", until(() -> w.has(m -> m.match(SAdminHistory(0, _)))));
			w.client.send(CState(st));
			if( wasCreative ) {
				w.client.send(CSetMode(true));
				until(() -> @:privateAccess server.sessionById(w.id).creative);
			}
		} else Sys.println("     (planeta de prueba sin anomalias: no se prueba el Historial)");
		w.client.send(CAdminQuery(QStats, ""));
		check("administracion: Estadisticas", until(() -> w.has(m -> switch( m ) {
			case SAdminStats(l): Lambda.exists(l, s -> s.k == "break" && s.v >= 1) && Lambda.exists(l, s -> s.k == "players.total" && s.v >= 1);
			default: false;
		})));
	}

	static function seenGrantsOf( c : TestClient, id : Int ) : Int {
		var g = -1;
		for( m in c.msgs ) switch( m ) {
			case SPlayers(l): for( p in l ) if( p.id == id ) g = p.grants;
			case SUserJoin(p) if( p.id == id ): g = p.grants;
			default:
			}
		return g;
	}

	static function seenGrants( c : TestClient ) : Int {
		var g = -1;
		for( m in c.msgs ) switch( m ) {
			case SPlayers(l): for( p in l ) if( p.id == c.id ) g = p.grants;
			case SUserJoin(p) if( p.id == c.id ): g = p.grants;
			default:
		}
		return g;
	}

	/** los avisos de muerte (DeathCause) que han llegado a c: "clave|pseudo" */
	static function deathsHeard( c : TestClient ) : Array<String> {
		var out = [];
		for( m in c.msgs )
			switch( m ) {
			case SNotice(k, a) if( DeathCause.isNotice(k) ): out.push(k + "|" + a.join(","));
			default:
			}
		return out;
	}

	/**
	 * Avisos de muerte (anadido del port): CDied llega a todos, el muerto tambien (para su chat), como SNotice
	 * "death.<causa>.otherN" con su pseudo, la misma frase para todos; una muerte por jugador cada ChatRules.DEATH_GAP (las de en
	 * medio no se cuentan, aunque vuelva a entrar); en creativo no se dice nada; una causa que no existe cierra la conexion al
	 * leerla (Msg.decodeClient)
	 */
	static function deathNotices( p : TestClient, q : TestClient ) {
		// la regla del chat en minutos (ChatRules.DEATH_GAP); aqui un "minuto" de 1,5 s
		var minute = ServerItems.GAP_MINUTE, gap = server.chatLog.rule(ChatRules.DEATH_GAP);
		ServerItems.GAP_MINUTE = 1.5;
		server.chatLog.setRule(ChatRules.DEATH_GAP, 1);
		var np = deathsHeard(p).length, nq = deathsHeard(q).length;
		p.client.send(CDied(DLava));
		check("muerte: CDied llega a todos", until(() -> deathsHeard(p).length > np && deathsHeard(q).length > nq));
		var lp = deathsHeard(p)[np], lq = deathsHeard(q)[nq];
		check("muerte: la misma frase de los demas para todos, con la causa y el pseudo", lp == lq && StringTools.startsWith(lp, "death.lava.other")
			&& StringTools.endsWith(lp, "|" + p.name), lp + " / " + lq);
		nq = deathsHeard(q).length;
		p.client.send(CDied(DFall));
		until(() -> false, 0.5);
		check("muerte: otra enseguida no se cuenta", deathsHeard(q).length == nq);
		until(() -> false, 1.2);
		p.client.send(CDied(DAcid));
		check("muerte: pasado el plazo, se cuenta otra vez", until(() -> deathsHeard(q).length > nq) && StringTools.startsWith(deathsHeard(q)[nq], "death.acid.other"));
		// por identidad: volver a entrar no deja contar otra antes de tiempo
		ServerItems.GAP_MINUTE = 60;
		server.chatLog.setRule(ChatRules.DEATH_GAP, 5);
		var r = add(new TestClient("Rita", secret(22)));
		r.tcp(55097);
		until(() -> r.welcome != null);
		r.client.send(CNewGame(false));
		until(() -> r.has(m -> m.match(SRecord(_))));
		nq = deathsHeard(q).length;
		r.client.send(CDied(DSand));
		check("muerte: la de un jugador nuevo se cuenta", until(() -> deathsHeard(q).length > nq) && StringTools.endsWith(deathsHeard(q)[nq], "|Rita"));
		r.client.close();
		clients.remove(r);
		var r2 = add(new TestClient("Rita", secret(22)));
		r2.tcp(55097);
		until(() -> r2.has(m -> m.match(SRecord(_))));
		nq = deathsHeard(q).length;
		r2.client.send(CDied(DSand));
		until(() -> false, 0.5);
		check("muerte: volver a entrar no deja contar otra antes de tiempo", deathsHeard(q).length == nq);
		r2.client.close();
		clients.remove(r2);
		server.chatLog.setRule(ChatRules.DEATH_GAP, 0);
		var seen = new Map<String, Bool>();
		for( i in 0...8 ) {
			nq = deathsHeard(q).length;
			q.client.send(CDied(DFall));
			until(() -> deathsHeard(q).length > nq, 2);
			if( deathsHeard(q).length > nq ) seen.set(deathsHeard(q)[nq], true);
			until(() -> false, 0.3);
		}
		check("muerte: las frases cambian al azar", Lambda.count(seen) >= 2, [for( k in seen.keys() ) k].join(" "));
		p.client.send(CSetMode(true));
		until(() -> p.has(m -> m.match(SMode(true))));
		nq = deathsHeard(q).length;
		p.client.send(CDied(DBomb));
		p.client.send(CSetMode(false));
		until(() -> p.has(m -> m.match(SMode(false))));
		until(() -> false, 0.3);
		check("muerte: en creativo no se cuenta", deathsHeard(q).length == nq);
		ServerItems.GAP_MINUTE = minute;
		server.chatLog.setRule(ChatRules.DEATH_GAP, gap);
		var w = new NetWriter();
		w.byte(Type.enumIndex(CDied(0)));
		w.uint(DeathCause.MAX + 1);
		check("muerte: causa que no existe rechazada al leer", rejects(() -> Msg.decodeClient(w.getBytes())));
	}

	/** las frases de cada causa de muerte (DeathCause) en Lang, en los tres idiomas: las de los demas con %n%, las propias sin el */
	static function deathTextsTest() {
		var lang = Lang.cur, bad = [];
		for( l in 0...Lang.CODES.length ) {
			Lang.cur = l;
			for( k in DeathCause.allKeys() ) {
				var t = Lang.t(k);
				if( t == k || t == "" || (t.indexOf("%n%") >= 0) != (k.split(".")[2].indexOf("other") == 0) ) bad.push(Lang.CODES[l] + ":" + k);
			}
		}
		Lang.cur = lang;
		check("muerte: todas las frases en los tres idiomas", bad.length == 0, bad.join(" "));
		check("muerte: causas por nombre", DeathCause.byName("lava") == DLava && DeathCause.byName("bomb") == DBomb && DeathCause.byName("x") == null);
	}

	static function noticeCount( c : TestClient, key : String ) : Int {
		return Lambda.count(c.msgs, m -> switch( m ) { case SNotice(k, _): k == key; default: false; });
	}

	/** hace send y espera a que llegue a c un aviso key mas */
	static function newNotice( c : TestClient, key : String, send : Void -> Void ) : Bool {
		var n = noticeCount(c, key);
		send();
		return until(() -> noticeCount(c, key) > n);
	}

	/** las licencias de uid llenas en la base (como planetListTest): otro planeta solo se escanea sin limite */
	static function fillLicenses( uid : String ) {
		server.db.begin();
		for( k in 0...Licenses.MAX ) server.db.putPlanet({ gkey : uid + ":" + (900000 + k), owner : uid, galaxy : uid, pid : 900000 + k,
			seed : 1, biome : "BIMoon", size : 1, gen : gen.Generator.VERSION, shipAt : "", access : "" });
		server.db.commit();
	}

	/** c aterriza en el planeta del tutorial: true si el servidor lo deja (SPlanetData), false sin licencia (mp.land.denied) */
	static function lands( c : TestClient ) : Null<Bool> {
		var from = c.msgs.length;
		c.client.send(CLand("", TutoSetup.PLANET));
		var r : Null<Bool> = null;
		until(() -> {
			for( i in from...c.msgs.length ) switch( c.msgs[i] ) {
				case SPlanetData(_, _, _, _, _, _, _, _, _, _): r = true;
				case SPlanetLost("mp.land.denied"): r = false;
				default:
			}
			r != null;
		}, 10);
		return r;
	}

	/**
	 * Partida solo compartida (Crear una partida, MultiSession.host): de aventura, nadie tiene creativo ni licencias sin limite,
	 * el anfitrion tampoco, ni dados en droits.txt; creativa, el anfitrion empieza como la jugaba (en creativo, o en supervivencia si
	 * la jugaba asi) y los derechos van como en un servidor dedicado
	 */
	static function sharedWorldTest( dir : String ) {
		function host( sub : String, adventure : Bool, creative : Bool, survival : Bool ) : TestClient {
			var d = dir + sub;
			deleteDir(d);
			sys.FileSystem.createDirectory(d);
			server = new GameServer(d);
			server.adventureWorld = adventure;
			var save = TutoSetup.newGame("Solo", 4242, false);
			if( creative ) save.creative = true;
			if( survival ) save.survival = true;
			server.hostSave = save;
			clients = [];
			var h = add(new TestClient("Hugo", secret(60)));
			h.local(server.connectLocal());
			until(() -> h.welcome != null && seenGrants(h) >= 0);
			return h;
		}
		function guest() : TestClient {
			var g = add(new TestClient("Gina", secret(61)));
			g.local(server.connectLocal());
			until(() -> g.welcome != null && seenGrants(g) >= 0);
			g.client.send(CNewGame(false));
			until(() -> g.has(m -> m.match(SRecord(_))));
			return g;
		}
		inline function uidOf( c : TestClient ) return @:privateAccess server.sessionById(c.id).uid;

		var h = host("_aventure", true, false, false);
		check("aventura compartida: el anfitrion es propietario, en supervivencia y sin derechos", h.role == Owner && h.creative == false && seenGrants(h) == 0,
			h.role + " " + h.creative + " " + seenGrants(h));
		h.client.send(CSetMode(true));
		until(() -> false, 0.3);
		check("aventura compartida: el anfitrion no pasa a creativo", !h.has(m -> m.match(SMode(true))) && !@:privateAccess server.sessionById(h.id).creative);
		var g = guest();
		h.client.send(CAdmin(APromote, g.id, ""));
		until(() -> g.has(m -> switch( m ) { case SUserJoin(p): p.id == g.id && p.role == (Manager : Int); default: false; }));
		check("aventura compartida: nadie da el creativo", newNotice(h, "mp.admin.nogrant", () -> h.client.send(CAdmin(ACreative, g.id, "1"))) && seenGrants(g) == 0);
		sys.io.File.saveContent(dir + "_aventure/droits.txt", uidOf(g) + " creative licenses # Gina\n");
		until(() -> false, 2.5);
		check("aventura compartida: droits.txt a mano no da nada", server.grantsOf(uidOf(g)) == 0 && seenGrants(g) == 0);
		g.client.send(CSetMode(true));
		until(() -> false, 0.3);
		check("aventura compartida: un gestionnaire no pasa a creativo", !g.has(m -> m.match(SMode(true))));
		fillLicenses(uidOf(h));
		check("aventura compartida: el anfitrion tiene el limite de licencias", lands(h) == false);
		server.stop();

		// el mundo de Eternaltwin (NodeServer: adventureGrants, fixedOptions): de aventura, pero los derechos dados (por un operador,
		// o en droits.txt) valen; el propietario no los tiene por serlo; nombre y deposito a la muerte fijos
		h = host("_eternaltwin", true, false, false);
		server.adventureGrants = true;
		server.fixedOptions = true;
		check("mundo de Eternaltwin: el propietario sin derechos", seenGrants(h) == 0 && server.grantsOf(uidOf(h)) == 0);
		g = guest();
		sys.io.File.saveContent(dir + "_eternaltwin/droits.txt", uidOf(g) + " creative licenses # Gina\n");
		check("mundo de Eternaltwin: los derechos dados valen", until(() -> seenGrants(g) == Grant.ALL, 4), "" + seenGrants(g));
		g.client.send(CSetMode(true));
		check("mundo de Eternaltwin: con el derecho pasa a creativo", until(() -> g.has(m -> m.match(SMode(true)))));
		fillLicenses(uidOf(g));
		check("mundo de Eternaltwin: con el derecho, sin limite de licencias", lands(g) == true);
		var sname = server.files.options.name;
		h.client.send(CAdmin(AServerName, 0, "Otro nombre"));
		h.client.send(CAdmin(ADeathDrop, 0, "0"));
		until(() -> false, 0.3);
		check("mundo de Eternaltwin: nombre y deposito a la muerte no se cambian en el juego", server.files.options.name == sname && server.files.options.deathDrop,
			server.files.options.name + " " + server.files.options.deathDrop);
		// prohibir y readmitir desde el juego: el prohibido sale en SServerInfo (a los gestionnaires) y AUnban lo readmite
		var gu = uidOf(g);
		h.client.send(CAdmin(ABan, g.id, ""));
		check("prohibir: el prohibido sale", until(() -> g.kicked == RBanned), g.lastEvent());
		check("prohibir: los gestionnaires lo ven en la lista de prohibidos", until(() -> h.has(m -> switch( m ) {
			case SServerInfo(_, _, _, _, _, b): Lambda.exists(b, x -> x.uid == gu && x.name != "");
			default: false;
		})));
		h.client.send(CAdmin(AUnban, 0, gu));
		check("readmitir: ya no esta prohibido", until(() -> !server.files.banned.exists(gu)));
		g = guest();
		check("readmitir: vuelve a entrar", g.welcome != null && g.kicked == null, g.lastEvent());
		// Administracion: los moderadores solo expulsan, prohiben y readmiten; los administradores cambian a un jugador desconectado
		// por su uid; Gestion de derechos lista a todos los que han entrado, con busqueda y filtros
		h.client.send(CAdmin(APromote, g.id, ""));
		until(() -> g.has(m -> switch( m ) { case SUserJoin(p): p.id == g.id && p.role == (Manager : Int); default: false; }));
		var mia = add(new TestClient("Mia", secret(63)));
		mia.local(server.connectLocal());
		until(() -> mia.welcome != null);
		mia.client.send(CNewGame(false));
		until(() -> mia.has(m -> m.match(SRecord(_))));
		var mu = uidOf(mia);
		check("administracion: un moderador no nombra", newNotice(g, "mp.admin.adminonly", () -> g.client.send(CAdminUid(APromote, mu, ""))));
		check("administracion: un moderador no da derechos", newNotice(g, "mp.admin.adminonly", () -> g.client.send(CAdminUid(ALicenseBonus, mu, "3"))));
		check("administracion: un moderador no toca a un administrador", newNotice(g, "mp.admin.owner", () -> g.client.send(CAdminUid(ABan, uidOf(h), ""))));
		g.client.send(CAdminUid(ABan, mu, ""));
		check("administracion: un moderador prohibe (por uid)", until(() -> mia.kicked == RBanned && server.files.banned.exists(mu)));
		g.client.send(CAdminUid(AUnban, mu, ""));
		check("administracion: y readmite", until(() -> !server.files.banned.exists(mu)));
		// Mia ya no esta: el administrador la nombra y le da licencias de mas sin que este conectada
		h.client.send(CAdminUid(APromote, mu, ""));
		check("administracion: nombrar a alguien desconectado", until(() -> server.files.managers.exists(mu)));
		h.client.send(CAdminUid(ALicenseBonus, mu, "7"));
		check("administracion: licencias de mas a alguien desconectado (en su partida)", until(() -> {
			var row = server.db.getPlayer(mu);
			row != null && row.record.indexOf('"licenseBonus":7') >= 0;
		}));
		function players( arg : String ) : Array<NetAdminPlayer> {
			var got : Array<NetAdminPlayer> = null;
			var from = h.msgs.length;
			h.client.send(CAdminQuery(QPlayers, arg));
			until(() -> {
				for( i in from...h.msgs.length ) switch( h.msgs[i] ) { case SAdminPlayers(_, l): got = l; default: }
				got != null;
			});
			return got == null ? [] : got;
		}
		var l = players("f=r|s=");
		var miaRow = Lambda.find(l, p -> p.uid == mu);
		check("administracion: Gestion de derechos lista a los desconectados", l.length == 3 && miaRow != null && !miaRow.online && miaRow.role == (Manager : Int)
			&& miaRow.bonus == 7 && Lambda.exists(l, p -> p.uid == uidOf(g) && p.online), [for( p in l ) p.name + (p.online ? "+" : "-") + p.role].join(" "));
		check("administracion: busqueda por nombre (sin mayusculas)", players("f=r|s=MI").length == 1 && players("f=r|s=zzz").length == 0);
		check("administracion: filtro equipo", players("f=t|s=").length == 3);
		// la busqueda con "|" y "%" (AdminArgs): llega entera
		var ty = add(new TestClient("Ty|ra%", secret(64)));
		ty.local(server.connectLocal());
		until(() -> ty.welcome != null);
		check("administracion: busqueda con | y % en el nombre", players("f=r|s=" + AdminArgs.value("Y|RA%")).length == 1
			&& players("s=" + AdminArgs.value("y|r") + "|f=r").length == 1 && players("f=r|s=" + AdminArgs.value("y|rb")).length == 0);
		server.stop();

		h = host("_creatif", false, true, false);
		check("creativa compartida: el anfitrion empieza en creativo con todos los derechos", h.creative == true && seenGrants(h) == Grant.ALL,
			h.creative + " " + seenGrants(h));
		g = guest();
		check("creativa compartida: el invitado en supervivencia, sin derechos", g.creative == false && seenGrants(g) == 0);
		g.client.send(CSetMode(true));
		until(() -> false, 0.3);
		check("creativa compartida: sin el derecho el invitado no pasa a creativo", !g.has(m -> m.match(SMode(true))));
		h.client.send(CAdmin(ACreative, g.id, "1"));
		check("creativa compartida: el anfitrion le da el creativo", until(() -> seenGrants(g) == (GCreative : Int)));
		g.client.send(CSetMode(true));
		check("creativa compartida: el invitado pasa a creativo", until(() -> g.has(m -> m.match(SMode(true)))));
		fillLicenses(uidOf(g));
		check("creativa compartida: sin el derecho, el limite de licencias", lands(g) == false);
		h.client.send(CAdmin(ALicenses, g.id, "1"));
		until(() -> seenGrants(g) == Grant.ALL);
		check("creativa compartida: con el derecho, sin limite", lands(g) == true);
		h.client.send(CAdmin(ACreative, g.id, "0"));
		check("creativa compartida: sin el derecho vuelve a supervivencia", until(() -> g.has(m -> m.match(SMode(false))) && seenGrants(g) == (GLicenses : Int)));
		server.stop();

		h = host("_survie", false, true, true);
		check("creativa jugada en supervivencia: el anfitrion empieza asi, con sus derechos", h.creative == false && seenGrants(h) == Grant.ALL,
			h.creative + " " + seenGrants(h));
		h.client.send(CSetMode(true));
		check("creativa jugada en supervivencia: el anfitrion pasa a creativo", until(() -> h.has(m -> m.match(SMode(true)))));
		server.stop();

		// el anfitrion sale (Menu principal, Salir, cerrar la ventana: GalaxyApp.closeMulti, MultiSession.close): lo ultimo que dice su
		// juego (mpSendLast; aqui lo recorrido en el mapa, CMap) y CBye estan en el transporte en memoria cuando cierra su lado; el
		// servidor los lee en el pump(0), avisa al invitado (RServerStop) y GameServer.stop lo guarda todo
		h = host("_salida", false, true, false);
		g = guest();
		var hs = @:privateAccess server.sessionById(h.id);
		var huid = hs.uid;
		var went = (hs.record.uni.traveled == null ? 0. : hs.record.uni.traveled) + 300;
		h.client.send(CMap({ pos : [], ship : null, robot : null, traveled : went, mother : null }));
		h.client.close();
		server.pump(0);
		server.stop();
		check("anfitrion que sale: el invitado sabe que el servidor se ha parado", until(() -> g.kicked == RServerStop, 2), g.lastEvent());
		var db = new ServerDb(dir + "_salida/monde.sqlite");
		var row = db.getPlayer(huid);
		db.close();
		var saved : Dynamic = row == null ? null : try haxe.Json.parse(row.record) catch( e : Dynamic ) null;
		check("anfitrion que sale: lo ultimo que dijo su juego queda guardado", saved != null && saved.uni.space == true && (saved.uni.traveled : Float) == went,
			saved == null ? "sin partida" : saved.uni.space + " " + saved.uni.traveled + " / " + went);
		clients = [];
	}

	/**
	 * Hospedar una partida guardada con el puerto ocupado (GalaxyApp.hostSave, MultiSession.host): el servidor que no llega a
	 * escuchar se para y cierra su base, y su carpeta se puede borrar; una carpeta sin jugadores no cuenta como partida ya
	 * hospedada (ServerFiles.hasPlayers), tampoco la que dejaba el fallo antes del arreglo: con el puerto libre la partida guardada
	 * pasa al servidor sobre ella. Con el anfitrion dentro, si cuenta. hl port/out/net_test.hl --hospedar
	 */
	static function hostPortTest( dir : String ) {
		deleteDir(dir);
		// el puerto lo tiene otro programa
		var busy = new sys.net.Socket();
		busy.bind(new sys.net.Host("127.0.0.1"), 0);
		busy.listen(1);
		var port = busy.host().port;
		server = new GameServer(dir);
		var err : Dynamic = null;
		try server.listen("127.0.0.1", port) catch( e : Dynamic ) err = e;
		check("puerto ocupado: no se escucha", err != null && !server.listening, "" + err);
		check("puerto ocupado: la carpeta sin jugadores no cuenta", !ServerFiles.hasPlayers(dir));
		server.stop();
		var gone = try { deleteDir(dir); true; } catch( e : Dynamic ) false;
		check("puerto ocupado: parado, su carpeta se borra entera", gone && !sys.FileSystem.exists(dir));

		// la carpeta que dejaba el fallo antes del arreglo (opciones, clave, base sin jugadores)
		server = new GameServer(dir);
		try server.listen("127.0.0.1", port) catch( e : Dynamic ) {}
		server.stop();
		check("carpeta del fallo: no cuenta", sys.FileSystem.exists(dir + "/monde.sqlite") && !ServerFiles.hasPlayers(dir));
		busy.close();

		// puerto libre: la partida guardada (sus creditos) pasa al servidor sobre esa carpeta
		var save = TutoSetup.newGame("Solo", 4242, false);
		save.credits = 4321;
		server = new GameServer(dir);
		server.hostSave = save;
		server.listen("127.0.0.1", port);
		check("puerto libre: se escucha", server.listening);
		clients = [];
		var h = add(new TestClient("Hugo", secret(62)));
		h.local(server.connectLocal());
		until(() -> h.welcome != null);
		var huid = @:privateAccess server.sessionById(h.id).uid;
		check("puerto libre: con el anfitrion dentro, la carpeta cuenta", ServerFiles.hasPlayers(dir));
		server.stop();
		clients = [];
		// la partida del anfitrion en la base (se escribe en el commit: al parar)
		var db = new ServerDb(dir + "/monde.sqlite");
		var row = db.getPlayer(huid);
		db.close();
		var rec : Dynamic = row == null || row.record == "" ? null : try haxe.Json.parse(row.record) catch( e : Dynamic ) null;
		check("puerto libre: la partida guardada pasa al servidor", rec != null && rec.credits == 4321, rec == null ? "sin partida" : "creditos " + Std.string(rec.credits));

		// con contrasena: el anfitrion entra en su propia partida sin darla (MultiSession.host no la tiene); los demas la necesitan
		deleteDir(dir);
		new ServerFiles(dir).setPassword("secreto");
		server = new GameServer(dir);
		server.listen("127.0.0.1", port);
		var owner = add(new TestClient("Hugo", secret(63)));
		owner.local(server.connectLocal());
		check("con contrasena: el anfitrion entra en su partida", until(() -> owner.welcome != null), owner.lastEvent());
		var guest = add(new TestClient("Ines", secret(64)));
		guest.tcp(port);
		check("con contrasena: sin ella los demas no entran", until(() -> guest.refused == RPassword), guest.lastEvent());
		var guest2 = add(new TestClient("Ines", secret(64), "secreto"));
		guest2.tcp(port);
		check("con contrasena: con ella si", until(() -> guest2.welcome != null), guest2.lastEvent());
		server.stop();
		clients = [];
	}

	/**
	 * Eventos del calendario (CalendarEvents): un planeta guarda los de su primera generacion (planets.events) y el servidor los
	 * manda en SPlanetData y en la partida (SRecord); el cliente genera con ellos, no con su fecha. Descubierto en diciembre, el
	 * Sapin de Noel sigue en enero tras parar el servidor, al volver a entrar y al aterrizar otra vez (mismo terreno que el
	 * servidor; con la fecha de enero el cliente no lo tendria: el sapin fantasma o invisible de antes). Una base de antes de la
	 * columna se migra (sus planetas, sin eventos) y los planetas de una partida solo pasan con los suyos (ninguno si no los guardo)
	 */
	static function eventsTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		var keepSeed = ServerWorlds.fixedSeed;
		// sector 4: su planeta del tutorial (semilla 5, BIMars de 2) tiene el sapin si se genera con christmas
		ServerWorlds.fixedSeed = 4;
		CalendarEvents.forcedDay = 1215;
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		clients = [];
		function landed( c : TestClient, from : Int ) {
			var r = null;
			until(() -> {
				for( i in from...c.msgs.length ) switch( c.msgs[i] ) { case SPlanetData(k, seed, biome, size, gv, ev, _, _, _, _): r = { k : k, seed : seed, biome : biome, size : size, gv : gv, events : ev }; default: }
				r != null;
			}, 10);
			return r;
		}
		function ready() : PlanetInstance {
			var inst : PlanetInstance = null;
			until(() -> {
				for( i in @:privateAccess server.worlds.instances ) inst = i;
				inst != null && inst.ready();
			}, 30);
			return inst;
		}
		function hasTree( w : WorldData ) return Lambda.exists(w.anomalies(), a -> a.n == "christmastree");
		inline function uidOf( c : TestClient ) return @:privateAccess server.sessionById(c.id).uid;
		var n = add(new TestClient("Noel", secret(70)));
		n.local(server.connectLocal());
		until(() -> n.welcome != null);
		// la partida se crea el 30 de noviembre y se aterriza el 15 de diciembre: su primer planeta es nuevo (en el espacio y sin
		// licencia), con la version y los eventos del dia en que se pisa, como en solo
		CalendarEvents.forcedDay = 1130;
		n.client.send(CNewGame(false));
		until(() -> n.has(m -> m.match(SRecord(_))));
		CalendarEvents.forcedDay = 1215;
		var from = n.msgs.length;
		n.client.send(CLand("", TutoSetup.PLANET));
		var pd = landed(n, from);
		check("eventos: descubierto en diciembre, SPlanetData lleva christmas (partida creada en noviembre)", pd != null && pd.events == "christmas"
			&& pd.gv == gen.Generator.VERSION, pd == null ? "sin SPlanetData" : pd.events + " v" + pd.gv);
		var key = pd == null ? "" : pd.k;
		check("eventos: guardados con el planeta (planets.events)", server.db.getPlanet(key) != null && server.db.getPlanet(key).events == "christmas");
		var inst = ready();
		check("eventos: el servidor lo genera con el sapin", inst != null && hasTree(inst.world));
		server.worlds.commit();
		server.stop();
		// enero: el servidor vuelve a arrancar con otra fecha; el planeta sigue con lo de su primera generacion
		CalendarEvents.forcedDay = 105;
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		clients = [];
		var n2 = add(new TestClient("Noel", secret(70)));
		n2.local(server.connectLocal());
		var rec : Dynamic = null;
		until(() -> {
			for( m in n2.msgs ) switch( m ) { case SRecord(d): rec = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: }
			rec != null;
		}, 10);
		check("eventos: en enero, su partida (SRecord) sigue con christmas en el planeta", rec != null && rec.uni.space != true && rec.events != null
			&& (rec.events : Array<String>).join(",") == "christmas", rec == null ? "sin partida" : Std.string(rec.events));
		n2.client.send(CTakeoff);
		until(() -> false, 0.3);
		from = n2.msgs.length;
		n2.client.send(CLand("", TutoSetup.PLANET));
		var pd2 = landed(n2, from);
		check("eventos: en enero, al aterrizar otra vez, christmas", pd2 != null && pd2.events == "christmas", pd2 == null ? "sin SPlanetData" : pd2.events);
		var inst2 = ready();
		if( pd2 != null && inst2 != null ) {
			var local = new WorldData(pd2.seed, pd2.biome, pd2.size, null, null, pd2.gv, CalendarEvents.decode(pd2.events));
			while( !local.genStep(haxe.Timer.stamp(), 1000) ) {}
			var today = new WorldData(pd2.seed, pd2.biome, pd2.size, null, null, pd2.gv, CalendarEvents.active());
			while( !today.genStep(haxe.Timer.stamp(), 1000) ) {}
			check("eventos: el cliente que entra en enero tiene el terreno del servidor (con el sapin)", hasTree(inst2.world) && hasTree(local)
				&& local.cellHash() == inst2.world.cellHash());
			check("eventos: con la fecha de enero no estaria", !hasTree(today) && today.cellHash() != inst2.world.cellHash());
		} else check("eventos: el planeta se genera en enero", false);
		server.stop();
		clients = [];
		// una base de antes de la columna planets.events: se anade al abrirla y sus planetas no tienen eventos
		var old = dir + "/vieja.sqlite";
		var cnx = sys.db.Sqlite.open(old);
		cnx.request("CREATE TABLE planets (gkey TEXT PRIMARY KEY, owner TEXT, galaxy TEXT, pid INTEGER, seed INTEGER, biome TEXT, size INTEGER, gen INTEGER, shipAt TEXT, access TEXT)");
		cnx.request("INSERT INTO planets VALUES ('u:3', 'u', 'u', 3, 7, 'BIMoon', 1, 3, '', '')");
		cnx.close();
		var db = new ServerDb(old);
		var row = db.getPlanet("u:3");
		check("eventos: base de antes migrada, su planeta sin eventos", row != null && row.events == "" && row.seed == 7);
		row.events = "christmas";
		db.putPlanet(row);
		check("eventos: y se guardan despues", db.getPlanet("u:3").events == "christmas");
		db.close();
		// partida solo del anfitrion (en diciembre): un planeta visitado sin eventos guardados no tiene ninguno; uno con ellos, los suyos
		CalendarEvents.forcedDay = 1215;
		for( stored in [null, ["christmas"]] ) {
			var d = dir + (stored == null ? "_sin" : "_con");
			deleteDir(d);
			sys.FileSystem.createDirectory(d);
			server = new GameServer(d);
			var save = TutoSetup.newGame("Solo", 4, false);
			save.uni.planets.push({ id : TutoSetup.PLANET, edits : [], genVersion : gen.Generator.VERSION, events : stored });
			server.hostSave = save;
			clients = [];
			var h = add(new TestClient("Hugo", secret(71)));
			h.local(server.connectLocal());
			until(() -> h.welcome != null && h.has(m -> m.match(SRecord(_))));
			from = h.msgs.length;
			h.client.send(CLand("", TutoSetup.PLANET));
			var hp = landed(h, from);
			check("eventos: planeta de la partida solo " + (stored == null ? "sin eventos guardados: ninguno" : "con christmas: christmas"),
				hp != null && hp.events == (stored == null ? "" : "christmas"), hp == null ? "sin SPlanetData" : hp.events);
			server.stop();
		}
		// el planeta actual de la partida solo, sin cambios y de una version anterior del generador (en enero): sigue con su version,
		// sus eventos y el sitio de la nave, como un visitado (antes salia con la version y los eventos de ahora). Estando en el
		// planeta (se da de alta al entrar) y en el espacio con su licencia (al aterrizar otra vez)
		CalendarEvents.forcedDay = 105;
		var oldGen = gen.Generator.MIN_VERSION < gen.Generator.VERSION ? gen.Generator.VERSION - 1 : gen.Generator.VERSION;
		for( inSpace in [false, true] ) {
			var d = dir + (inSpace ? "_actual_espacio" : "_actual");
			deleteDir(d);
			sys.FileSystem.createDirectory(d);
			server = new GameServer(d);
			var save = TutoSetup.newGame("Solo", 4, false);
			save.genVersion = oldGen;
			save.events = ["christmas"];
			save.edits = [];
			save.shipAt = { x : 30, y : 40 };
			save.uni.licenses = [TutoSetup.PLANET];
			save.uni.main = TutoSetup.PLANET;
			save.uni.space = inSpace ? true : null;
			server.hostSave = save;
			clients = [];
			var h = add(new TestClient("Hugo", secret(72)));
			h.local(server.connectLocal());
			var rec : Dynamic = null;
			until(() -> {
				for( m in h.msgs ) switch( m ) { case SRecord(r): rec = haxe.Json.parse(NetZip.unpackString(r, 1 << 24)); default: }
				rec != null;
			}, 10);
			var what = "eventos: planeta actual de la partida solo sin cambios, version " + oldGen + (inSpace ? ", en el espacio" : "");
			if( inSpace ) {
				from = h.msgs.length;
				h.client.send(CLand("", TutoSetup.PLANET));
				var hp = landed(h, from);
				check(what + ": SPlanetData con su version y sus eventos", hp != null && hp.gv == oldGen && hp.events == "christmas",
					hp == null ? "sin SPlanetData" : hp.events + " v" + hp.gv);
			} else
				check(what + ": la partida (SRecord) con su version y sus eventos", rec != null && rec.genVersion == oldGen && rec.events != null
					&& (rec.events : Array<String>).join(",") == "christmas", rec == null ? "sin partida" : rec.genVersion + " " + Std.string(rec.events));
			var row = server.db.getPlanet(uidOf(h) + ":" + TutoSetup.PLANET);
			check(what + ": su fila guarda su version, sus eventos y el sitio de la nave", row != null && row.gen == oldGen && row.events == "christmas"
				&& row.shipAt.indexOf("30") >= 0 && row.shipAt.indexOf("40") >= 0, row == null ? "sin fila" : row.gen + " " + row.events + " " + row.shipAt);
			server.stop();
		}
		clients = [];
		CalendarEvents.forcedDay = null;
		ServerWorlds.fixedSeed = keepSeed;
	}

	/** el servidor ha cerrado la conexion s (lo que llega se tira) */
	static function closedByServer( s : sys.net.Socket ) : Bool {
		s.setBlocking(false);
		var b = Bytes.alloc(1 << 12);
		try {
			while( s.input.readBytes(b, 0, b.length) > 0 ) {}
		} catch( e : haxe.io.Error ) {
			return e != Blocked;
		} catch( e : Dynamic ) {
			return true;
		}
		return false;
	}

	static function rawConnect( port : Int ) : sys.net.Socket {
		var s = new sys.net.Socket();
		s.connect(new sys.net.Host("127.0.0.1"), port);
		return s;
	}

	/**
	 * Robustez del servidor (anadido del port): conexiones a medias (trama grande antes de entrar, tiempo para entrar, limite con
	 * RFull), un cliente que manda demasiados mensajes (se tiran; solo si sigue, fuera; el del anfitrion nunca), lo ultimo que dice
	 * el juego antes de salir (no se pierde: el servidor guarda la partida el mismo), entrar estando en un planeta cuyo terreno
	 * pasa de una trama, la base de datos ocupada (se corta esa conexion, el resto sigue y se guarda despues), gestionnaires.txt
	 * que desaparece un momento y un archivo del servidor cortado a mitad de escribirlo.
	 */
	static function robustnessTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55087);
		clients = [];
		var a = add(new TestClient("Ana", secret(70)));
		a.tcp(55087);
		check("robustez: entra la primera", until(() -> a.welcome != null), a.lastEvent());
		var b = add(new TestClient("Bea", secret(71)));
		b.tcp(55087);
		until(() -> b.welcome != null);
		b.client.send(CNewGame(false));
		until(() -> b.has(m -> m.match(SRecord(_))));
		var bs = @:privateAccess server.sessionById(b.id);

		// antes de entrar: una trama que dice 1 MiB se corta enseguida
		var raw = rawConnect(55087);
		var w = new NetWriter();
		w.uint(1 << 20);
		raw.output.write(w.getBytes());
		raw.output.write(Bytes.alloc(1000));
		check("robustez: trama de 1 MiB antes de entrar: cortada", until(() -> closedByServer(raw)));
		raw.close();
		// sin entrar a tiempo, fuera
		server.loginTimeout = 1;
		var idle = rawConnect(55087);
		check("robustez: sin entrar a tiempo: cortada", until(() -> closedByServer(idle), 4));
		idle.close();
		server.loginTimeout = 15;
		// demasiadas a medias: la de mas recibe RFull
		server.maxPending = 2;
		var r1 = rawConnect(55087), r2 = rawConnect(55087);
		until(() -> false, 0.3);
		var r3 = rawConnect(55087);
		var c3 = new Channel(new Transport.TcpTransport(r3));
		var full = false;
		until(() -> {
			var m = c3.receive();
			if( m != null ) switch( Msg.decodeServer(m) ) { case SRefuse(r, _): full = r == RFull; default: }
			full;
		});
		check("robustez: demasiadas conexiones a medias: RFull", full);
		for( r in [r1, r2, r3] ) r.close();
		server.maxPending = 64;
		b.client.send(CTalk(CWorld, 0, "sigo"));
		check("robustez: los que juegan siguen", until(() -> b.heard("sigo") && a.heard("sigo")));
		check("robustez: descubrimiento: red local si, Internet con limite", @:privateAccess GameServer.lanAddress("192.168.1.20")
			&& @:privateAccess GameServer.lanAddress("10.0.0.1") && @:privateAccess GameServer.lanAddress("127.0.0.1")
			&& !@:privateAccess GameServer.lanAddress("8.8.8.8") && !@:privateAccess GameServer.lanAddress("172.32.0.1"));

		// mensajes de mas: un golpe se tira sin echar; si sigue, fuera. El jugador del anfitrion (en memoria) nunca
		var f = add(new TestClient("Flo", secret(72)));
		f.tcp(55087);
		until(() -> f.welcome != null);
		for( _ in 0...250 ) f.client.send(CPing(0));
		until(() -> false, 1);
		check("robustez: un golpe de mensajes de mas: se tiran, sin echar", f.kicked == null && @:privateAccess server.sessionById(f.id) != null);
		for( _ in 0...3000 ) f.client.send(CPing(0));
		check("robustez: si sigue llegando de mas: fuera (RFlood)", until(() -> f.kicked == RFlood), f.lastEvent());
		var h = add(new TestClient("Hel", secret(73)));
		h.local(server.connectLocal());
		until(() -> h.welcome != null);
		for( _ in 0...3000 ) h.client.send(CPing(0));
		until(() -> false, 1);
		check("robustez: el jugador del anfitrion nunca sale por mensajes de mas", h.kicked == null && @:privateAccess server.sessionById(h.id) != null);

		// lo ultimo que dice el juego antes de despedirse (GalaxyApp.mpSendLast; aqui lo recorrido en el mapa, CMap) se guarda al salir:
		// el juego ya no manda su partida
		var went = (bs.record.uni.traveled == null ? 0. : bs.record.uni.traveled) + 250;
		b.client.send(CMap({ pos : [], ship : null, robot : null, traveled : went, mother : null }));
		var buid = bs.uid;
		b.client.close();
		until(() -> @:privateAccess server.sessionById(b.id) == null);
		var saved : Dynamic = haxe.Json.parse(server.db.getPlayer(buid).record);
		check("robustez: lo ultimo que dice el juego se guarda al salir", (saved.uni.traveled : Float) == went, saved.uni.traveled + " / " + went);

		// entrar estando en un planeta cuyo terreno pasa de una trama (Channel.MAX_FRAME): llega entero (SPlanetData) tras la partida
		var p = add(new TestClient("Pol", secret(74)));
		p.tcp(55087);
		until(() -> p.welcome != null);
		p.client.send(CNewGame(false));
		until(() -> p.has(m -> m.match(SRecord(_))));
		p.client.send(CLand("", TutoSetup.PLANET));
		until(() -> p.has(m -> m.match(SPlanetData(_, _, _, _, _, _, _, _, _, _))));
		var ps = @:privateAccess server.sessionById(p.id);
		var gkey = ps.uid + ":" + TutoSetup.PLANET;
		p.client.close();
		until(() -> @:privateAccess server.sessionById(p.id) == null);
		@:privateAccess {
			var inst = server.worlds.instances.get(gkey);
			if( inst != null ) {
				inst.cancel();
				server.worlds.instances.remove(gkey);
			}
		}
		// claves negativas que el generador no usa (como las del mar): al azar, no se comprimen
		var junk = [];
		for( _ in 0...700000 ) {
			junk.push(-(3 + Std.random(0x3FFFFFFF)));
			junk.push(Std.random(0x3FFFFFFF));
		}
		server.db.saveEditChunk(gkey, 999999, junk);
		var p2 = add(new TestClient("Pol", secret(74)));
		p2.tcp(55087);
		var got : { record : Dynamic, edits : Bytes } = { record : null, edits : null };
		until(() -> {
			for( m in p2.msgs ) switch( m ) {
				case SRecord(d): got.record = haxe.Json.parse(NetZip.unpackString(d, 1 << 24));
				case SPlanetData(_, _, _, _, _, _, _, e, _, _): got.edits = e;
				default:
			}
			got.edits != null;
		}, 20);
		var n = got.edits == null ? -1 : NetZip.unpackInts(got.edits, Msg.EDITS_MAX >> 2).length;
		check("robustez: entrar en un planeta muy cambiado: la partida sin terreno y el terreno entero detras", got.record != null
			&& got.record.planetData == true && (got.record.edits : Array<Int>).length == 0 && got.edits.length > Channel.MAX_FRAME && n >= junk.length,
			(got.edits == null ? "sin SPlanetData" : got.edits.length + " bytes, " + n + " enteros") + ", " + p2.lastEvent());
		p2.client.send(CTalk(CWorld, 0, "planeta grande"));
		check("robustez: y sigue jugando", until(() -> p2.heard("planeta grande")));
		check("robustez: el terreno ya no queda en la partida guardada", (haxe.Json.parse(server.db.getPlayer(ps.uid).record).edits : Array<Int>).length == 0);

		// base de datos ocupada (otro programa la tiene): el mensaje que escribe corta solo esa conexion, el servidor sigue y lo
		// que no se pudo guardar se guarda despues
		var other = sys.db.Sqlite.open(dir + "/monde.sqlite");
		other.request("BEGIN EXCLUSIVE");
		a.client.send(CSetMode(!a.creative));
		check("robustez: base de datos ocupada: se corta esa conexion", until(() -> a.kicked == RProtocol), a.lastEvent());
		p2.client.send(CTalk(CWorld, 0, "aun aqui"));
		check("robustez: base de datos ocupada: los demas siguen", until(() -> p2.heard("aun aqui")));
		var p2s = @:privateAccess server.sessionById(p2.id);
		p2s.record.playSeconds = 123456;
		server.worlds.markRecord(p2s);
		until(() -> false, 1.5);
		other.request("COMMIT");
		other.close();
		check("robustez: base de datos libre: lo que esperaba se guarda", until(() -> {
			var r = server.db.getPlayer(p2s.uid);
			r != null && haxe.Json.parse(r.record).playSeconds >= 123456;
		}, 4));
		var log = sys.io.File.getContent(dir + "/serveur.log");
		check("robustez: base de datos ocupada: apuntado, sin parar", log.indexOf("cannot save the world") >= 0 && log.indexOf("the world is saved again") >= 0
			&& !server.stopped);

		// su planeta ya no es suyo mientras no estaba (cedido, sin acceso): al volver a entrar, en el espacio y sin terreno que esperar
		p2.client.close();
		until(() -> @:privateAccess server.sessionById(p2.id) == null);
		var prow = server.db.getPlanet(gkey);
		prow.owner = "0123456789abcdef";
		server.db.putPlanet(prow);
		var p3 = add(new TestClient("Pol", secret(74)));
		p3.tcp(55087);
		var back : Dynamic = null;
		until(() -> {
			for( m in p3.msgs ) switch( m ) { case SRecord(d): back = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: }
			back != null;
		});
		until(() -> false, 0.3);
		check("robustez: sin acceso a donde estaba: entra en el espacio", back != null && back.uni.space == true && back.planetData != true
			&& !p3.has(m -> m.match(SPlanetData(_, _, _, _, _, _, _, _, _, _))) && @:privateAccess server.sessionById(p3.id).instance == null);

		// gestionnaires.txt desaparece un momento (otro programa lo reescribe): el propietario sigue siendolo
		var owner = server.files.ownerUid;
		var g = sys.io.File.getContent(dir + "/gestionnaires.txt");
		sys.FileSystem.deleteFile(dir + "/gestionnaires.txt");
		until(() -> false, 3);
		check("robustez: gestionnaires.txt desaparecido: el propietario sigue", owner != null && server.files.ownerUid == owner
			&& sys.io.File.getContent(dir + "/serveur.log").indexOf("gestionnaires.txt has disappeared") >= 0);
		sys.io.File.saveContent(dir + "/gestionnaires.txt", g);
		// parar con un cliente que no lee y mucho por mandarle: se espera a que salga el aviso, pero no mas de 1 s
		var p3s = @:privateAccess server.sessionById(p3.id);
		for( _ in 0...3 ) p3s.send(SRecord(Bytes.alloc(3 << 20)));
		var t0 = haxe.Timer.stamp();
		server.stop();
		var took = haxe.Timer.stamp() - t0;
		check("robustez: parar con un cliente que no lee no se queda esperando", server.stopped && took < 2.5, Std.int(took * 1000) + " ms");
		clients = [];

		// un archivo del servidor cortado entre los dos renombrados (writeAtomic): se lee el que quedo entero
		var fd = dir + "_archivos";
		deleteDir(fd);
		var files = new ServerFiles(fd);
		files.setPassword("secreto");
		sys.FileSystem.rename(fd + "/serveur.json", fd + "/serveur.json.tmp");
		var again = new ServerFiles(fd);
		check("robustez: serveur.json cortado a mitad: la contrasena sigue", again.hasPassword() && again.checkPassword("secreto")
			&& sys.FileSystem.exists(fd + "/serveur.json"));
		deleteDir(fd);
	}

	/** bytes al azar (no se comprimen) */
	static function noise( n : Int ) : Bytes {
		var b = Bytes.alloc(n);
		for( i in 0...n ) b.set(i, Std.random(256));
		return b;
	}

	/** la ultima conexion recogida por el servidor (las de PipeTransport, por addSource) */
	static function lastSession() : GameServer.Session {
		var l : Array<GameServer.Session> = @:privateAccess server.sessions;
		return l[l.length - 1];
	}

	/**
	 * La contrasena del servidor (PasswordHash): PBKDF2-HMAC-SHA256 con los vectores de la RFC 7914, el SHA-256 de un serveur.json
	 * de antes que sigue valiendo y pasa a PBKDF2 en cuanto alguien entra con el, y una comprobacion por segundo para todos
	 */
	static function passwordTest( dir : String ) {
		deleteDir(dir);
		check("contrasena: PBKDF2-HMAC-SHA256 (RFC 7914, 1 vuelta)", PasswordHash.derive(Bytes.ofString("passwd"), Bytes.ofString("salt"), 1, 64).toHex()
			== "55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc49ca9cccf179b645991664b39d77ef317c71b845b1e30bd509112041d3a19783");
		check("contrasena: PBKDF2-HMAC-SHA256 (RFC 7914, 80 000 vueltas)", PasswordHash.derive(Bytes.ofString("Password"), Bytes.ofString("NaCl"), 80000, 64).toHex()
			== "4ddcd8f60b98be21830cee5ef22701f9641a4418d04c0414aeff08876b34ab56a1d425a1225833549adb841b51c9b3176a272bdebba1d078478f62b397f33c8d");
		// un puerto libre (otra prueba puede tener los de siempre)
		var probe = new sys.net.Socket();
		probe.bind(new sys.net.Host("127.0.0.1"), 0);
		var port = probe.host().port;
		probe.close();
		// el serveur.json de un servidor hospedado con una version anterior: SHA-256 de sal + contrasena
		sys.FileSystem.createDirectory(dir);
		var salt = "00112233445566778899aabbccddeeff", old = haxe.crypto.Sha256.encode(salt + "secreto");
		sys.io.File.saveContent(dir + "/serveur.json", haxe.Json.stringify({ name : "Viejo", port : port, passwordHash : old, passwordSalt : salt,
			lanVisible : false, upnp : false, deathDrop : true, idleMinutes : 0, test : false }));
		function stored() : Dynamic return haxe.Json.parse(sys.io.File.getContent(dir + "/serveur.json"));
		server = new GameServer(dir);
		server.listen("127.0.0.1", port);
		clients = [];
		var bad = add(new TestClient("Malo", secret(71), "otra"));
		bad.tcp(port);
		check("contrasena de antes: una mala no entra", until(() -> bad.refused == RPassword), bad.lastEvent());
		check("contrasena de antes: una mala no la cambia", stored().passwordHash == old);
		var good = add(new TestClient("Bueno", secret(72), "secreto"));
		good.tcp(port);
		check("contrasena de antes: la buena entra", until(() -> good.welcome != null), good.lastEvent());
		var j = stored();
		check("contrasena de antes: pasa a PBKDF2 con otra sal", StringTools.startsWith(j.passwordHash, PasswordHash.PREFIX + PasswordHash.ITERATIONS + "$")
			&& j.passwordSalt != salt && j.passwordSalt.length == 32, j.passwordHash);
		var again = add(new TestClient("Otro", secret(73), "secreto"));
		again.tcp(port);
		check("contrasena nueva: la buena entra", until(() -> again.welcome != null), again.lastEvent());
		var bad2 = add(new TestClient("Malo", secret(74), "secret0"));
		bad2.tcp(port);
		check("contrasena nueva: una mala no entra", until(() -> bad2.refused == RPassword), bad2.lastEvent());
		// una comprobacion por segundo (passwordRate): cuatro malas a la vez tardan; el servidor no se para entre tanto
		Sys.sleep(2.5);
		var many = [for( i in 0...4 ) add(new TestClient("Prisa", secret(75 + i), "nada" + i))];
		for( c in many ) c.tcp(port);
		var t0 = haxe.Timer.stamp();
		var done = until(function() {
			return Lambda.count(many, c -> c.refused == RPassword) == many.length;
		}, 10);
		var took = haxe.Timer.stamp() - t0;
		check("contrasena: una comprobacion por segundo (4 malas: unos 2 s)", done && took >= 1.5, Std.int(took * 1000) + " ms");
		server.stop();
		clients = [];
		// cambiada en el juego (setPassword) y leida otra vez
		var files = new ServerFiles(dir);
		files.setPassword("nueva");
		var reread = new ServerFiles(dir);
		check("contrasena: setPassword guarda PBKDF2 y se lee igual", PasswordHash.isCurrent(reread.options.passwordHash) && reread.checkPassword("nueva")
			&& !reread.checkPassword("secreto") && !reread.checkPassword(""));
		files.setPassword("");
		check("contrasena: quitada", !new ServerFiles(dir).hasPassword());
		// un serveur.json tocado a mano: vueltas fuera de lo razonable o hash estropeado, nadie entra (ni se para el servidor)
		files.setPassword("nueva");
		var o = stored();
		o.passwordHash = StringTools.replace(o.passwordHash, "$" + PasswordHash.ITERATIONS + "$", "$9999999$");
		sys.io.File.saveContent(dir + "/serveur.json", haxe.Json.stringify(o));
		var t1 = haxe.Timer.stamp();
		check("contrasena: demasiadas vueltas a mano, no entra nadie (y no tarda)", !new ServerFiles(dir).checkPassword("nueva") && haxe.Timer.stamp() - t1 < 1);
		deleteDir(dir);
	}

	/**
	 * Limites de una conexion (anadido del port). La trama mas grande de un jugador ya dentro (Msg.CLIENT_FRAME) es la de su mensaje
	 * mayor, la nave del hangar (CSaveShip), con un poco de margen: una mayor corta la conexion (antes, 1 MiB por la partida que mandaba
	 * el juego). Lo que se descifra de un jugador por segundo (Channel.inRate): un cliente que manda doscientas tramas de ese tamano
	 * (naves que no lo son, que el servidor rechaza sin echarle) no para el servidor para los demas y sus tramas esperan sin descifrar;
	 * una nave del tamano mayor pasa enseguida. Lo que espera por mandar: quien no lee sale ya con
	 * mas de 16 MiB esperando, quien lee un byte de vez en cuando tambien (stallTime), pero el terreno que esta saliendo no cuenta y
	 * quien lee despacio sigue. Las conexiones a medias: dos por cuenta, ocho por IP.
	 */
	static function limitsTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.listen("127.0.0.1", 55163);
		clients = [];
		var a = add(new TestClient("Atacante", secret(90)));
		a.tcp(55163);
		var b = add(new TestClient("Bruno", secret(91)));
		b.tcp(55163);
		check("limites: entran", until(() -> a.welcome != null && b.welcome != null), a.lastEvent() + " / " + b.lastEvent());
		for( c in [a, b] ) c.client.send(CNewGame(false));
		until(() -> a.has(m -> m.match(SRecord(_))) && b.has(m -> m.match(SRecord(_))));
		var as = @:privateAccess server.sessionById(a.id), bs = @:privateAccess server.sessionById(b.id);

		// el mensaje mayor de un jugador ya dentro: la nave del hangar con el inventario lleno (cada casilla y cada carga con sus numeros
		// mas largos), y los que le siguen. Caben en una trama, y CLIENT_FRAME no deja mucho mas
		var full : NetInv = { t : [for( _ in 0...256 ) { k : 0xFFFF, n : 1 << 20 }], charges : [for( _ in 0...16 ) { c : 15, n : 1 << 20 }] };
		var longText = StringTools.lpad("", "\u{1F680}", Msg.CHAT_MAX * 2).substr(0, Msg.CHAT_MAX * 2);
		var biggest = Msg.encodeClient(CSaveShip(0x7FFFFFFF, noise(Msg.SHIP_ZIP_MAX), full)).length;
		var others = [CStorage(0x7FFFFFFF, full, full), CChestMove(4096, 4096, 512, 0x7FFFFFFF, full.t, full), CInvLayout(0x7FFFFFFF, full),
			CGiftSend(StringTools.lpad("", "z", 16), [for( _ in 0...Msg.GIFT_SLOTS ) { k : 0xFFFF, n : 1 << 20 }], full.t),
			CTalk(CWorld, 0x7FFFFFFF, longText), CAdminQuery(QChat, StringTools.lpad("", "z", Msg.ADMIN_ARG_MAX))];
		var next = 0;
		for( m in others ) next = Std.int(Math.max(next, Msg.encodeClient(m).length));
		check("limites: el mensaje mayor de un jugador, CSaveShip lleno (" + biggest + " bytes), cabe en una trama con poco margen",
			biggest <= Msg.CLIENT_FRAME && Msg.CLIENT_FRAME - biggest <= 4 << 10, biggest + " / " + Msg.CLIENT_FRAME);
		check("limites: los demas mensajes, mucho mas pequenos", next < biggest >> 4, next + " bytes");
		// una trama mayor (a mano: el juego no la manda): fuera
		var c = add(new TestClient("Carlos", secret(92)));
		c.tcp(55163);
		until(() -> c.welcome != null);
		c.client.send(CNewGame(false));
		until(() -> c.has(m -> m.match(SRecord(_))));
		c.client.send(CSaveShip(1, noise(Msg.CLIENT_FRAME), { t : [null], charges : [] }));
		check("limites: una trama mayor que CLIENT_FRAME corta la conexion", until(() -> c.closed && @:privateAccess server.sessionById(c.id) == null), c.lastEvent());

		// doscientas tramas del tamano mayor (CLIENT_FRAME): se descifran al ritmo de Channel.inRate y el servidor sigue para todos.
		// Antes eran cien de 1 MiB, que se descifraban todas (200 por vuelta) y paraban el servidor para todos
		var junk = noise(Msg.SHIP_ZIP_MAX);
		for( _ in 0...200 ) a.client.send(CSaveShip(1, junk, { t : [null], charges : [] }));
		var worst = 0., heard = -1., t0 = haxe.Timer.stamp();
		b.client.send(CTalk(CWorld, 0, "sigo aqui"));
		while( haxe.Timer.stamp() - t0 < 3 ) {
			var p0 = haxe.Timer.stamp();
			server.pump(0.01);
			worst = Math.max(worst, haxe.Timer.stamp() - p0);
			for( c in clients ) c.pump();
			if( heard < 0 && b.heard("sigo aqui") ) heard = haxe.Timer.stamp() - t0;
			Sys.sleep(0.002);
		}
		var read = @:privateAccess as.channel.bytesIn;
		var info = "vuelta mas larga " + Std.int(worst * 1000) + " ms, chat en " + Std.int(heard * 1000) + " ms, " + (read >> 20) + " MiB leidos del atacante";
		Sys.println("     " + info);
		check("limites: 200 tramas del tamano mayor: el servidor sigue para los demas", worst < 0.15 && heard >= 0 && heard < 0.5, info);
		check("limites: 200 tramas del tamano mayor: esperan sin descifrar", read < 8 << 20, info);
		check("limites: 200 tramas del tamano mayor: sin echarle", a.kicked == null && @:privateAccess server.sessionById(a.id) != null, a.lastEvent());
		a.client.close();
		until(() -> @:privateAccess server.sessionById(a.id) == null);
		// una nave del tamano mayor (rechazada: no es una nave) se trata sin esperar
		b.client.send(CSaveShip(77, junk, { t : [null], charges : [] }));
		check("limites: una nave del tamano mayor (" + (junk.length >> 10) + " KiB) pasa enseguida", until(() -> b.has(m -> m.match(SInventory(77, _))), 0.5), b.lastEvent());

		// lo que espera por mandar, con un transporte que solo lee cuando se le dice (PipeTransport)
		server.loginTimeout = 60;
		var pipes = new Array<PipeTransport>();
		server.addSource(() -> pipes.shift());
		function pipe( ip : String, ?account : String ) : { t : PipeTransport, s : GameServer.Session } {
			var t = new PipeTransport(ip, account);
			pipes.push(t);
			until(() -> pipes.length == 0, 1);
			return { t : t, s : t.closed ? null : lastSession() };
		}
		// no lee: con mas de 16 MiB esperando (antes 160 MiB), fuera ya
		var p = pipe("198.51.100.1");
		for( _ in 0...7 ) p.s.send(SRecord(Bytes.alloc(3 << 20)));
		check("limites: no lee con 21 MiB esperando: fuera", until(() -> p.t.closed, 0.5), p.t.pending() + " bytes esperando");
		// el terreno que sale no cuenta: 20 MiB de terreno y 2 MiB detras siguen; 17 MiB mas detras, no
		var q = pipe("198.51.100.2");
		q.s.send(SPlanetData("x:1", 1, "", 256, 1, "", "", noise(20 << 20), "Bruno", 0));
		q.s.send(SRecord(Bytes.alloc(2 << 20)));
		until(() -> false, 0.3);
		check("limites: un terreno de 20 MiB que sale no cuenta", !q.t.closed, q.t.closeReason);
		for( _ in 0...5 ) q.s.send(SRecord(Bytes.alloc(3 << 20)));
		q.s.send(SRecord(Bytes.alloc(2 << 20)));
		check("limites: con 17 MiB mas detras del terreno: fuera", until(() -> q.t.closed, 0.5), q.t.pending() + " bytes esperando");
		// lee un byte de vez en cuando (antes bastaba para seguir siempre): fuera; quien lee despacio pero de verdad sigue
		server.stallTime = 1.5;
		var slow = pipe("198.51.100.3"), drip = pipe("198.51.100.4");
		for( x in [slow, drip] ) for( _ in 0...3 ) x.s.send(SRecord(Bytes.alloc(3 << 20)));
		var t1 = haxe.Timer.stamp();
		until(() -> {
			if( haxe.Timer.stamp() - t1 > 0.25 ) {
				t1 = haxe.Timer.stamp();
				slow.t.drain(64 << 10);
				drip.t.drain(100);
			}
			drip.t.closed;
		}, 4);
		check("limites: lee un byte de vez en cuando: fuera", drip.t.closed, drip.t.pending() + " bytes esperando");
		check("limites: lee despacio (256 KiB/s): sigue", !slow.t.closed, slow.t.closeReason);
		server.stallTime = 15;
		for( x in [slow, drip] ) x.t.close("fin");
		until(() -> false, 0.2);

		// conexiones a medias: dos por cuenta (antes, una cuenta llenaba las 64 desde varias IP), ocho por IP
		var x1 = pipe("198.51.100.7", "cuenta-x"), x2 = pipe("198.51.100.8", "cuenta-x"), x3 = pipe("198.51.100.9", "cuenta-x");
		check("limites: tres a medias de una cuenta: la tercera RFull", !x1.t.closed && !x2.t.closed && x3.t.closed);
		var same = [for( i in 0...7 ) pipe("198.51.100.7", "cuenta-" + i)];
		check("limites: ocho a medias de una IP entran", !Lambda.exists(same, x -> x.t.closed));
		var ninth = pipe("198.51.100.7", "cuenta-9");
		check("limites: la novena de esa IP: RFull", ninth.t.closed);
		for( x in same.concat([x1, x2]) ) x.t.close("fin");
		b.client.send(CTalk(CWorld, 0, "todo bien"));
		check("limites: los que juegan siguen", until(() -> b.heard("todo bien")));
		server.loginTimeout = 15;
		server.stop();
		clients = [];
	}

	/** dentro de un planeta de lado size: x e y en 0..size (un cliente lee un real de 4 bytes: justo size, redondeado) y z de la roca madre a la nave */
	static function inPlanet( size : Int, x : Float, y : Float, z : Float ) : Bool {
		return x >= 0 && x <= size && y >= 0 && y <= size && z >= -50 && z <= WorldData.SHIP_Z + 2;
	}

	/** los sueltos de inst (y el sitio guardado de los contenedores) que no estan dentro del planeta */
	static function strayDrops( inst : PlanetInstance ) : Array<String> {
		var size = inst.world.size, out = [];
		for( d in inst.items.drops ) {
			if( !(inPlanet(size, d.x, d.y, d.z) && d.x < size && d.y < size) ) out.push(d.id + " en " + d.x + "," + d.y + "," + d.z);
			if( d.loot != null && !inPlanet(size, d.loot.x, d.loot.y, d.loot.z) ) out.push(d.id + " guardado en " + d.loot.x + "," + d.loot.y + "," + d.loot.z);
		}
		return out;
	}

	/** los sueltos que le han llegado a c desde su mensaje from (SAddLoot, SLootRest) fuera de un planeta de lado size */
	static function strayLoots( c : TestClient, size : Int, from = 0 ) : Array<String> {
		var out = [];
		for( i in from...c.msgs.length ) switch( c.msgs[i] ) {
			case SAddLoot(l): if( !inPlanet(size, l.x, l.y, l.z) ) out.push(l.id + " en " + l.x + "," + l.y + "," + l.z);
			case SLootRest(id, x, y, z): if( !inPlanet(size, x, y, z) ) out.push(id + " parado en " + x + "," + y + "," + z);
			default:
		}
		return out;
	}

	/** el ultimo estado del jugador id que le ha llegado a c (SStates) */
	static function lastStateOf( c : TestClient, id : Int ) : NetState {
		var r : NetState = null;
		for( m in c.msgs ) switch( m ) { case SStates(l): for( st in l ) if( st.id == id ) r = st; default: }
		return r;
	}

	/**
	 * Fuera del planeta (CWhere, anadido del port): el hangar y la nave nodriza se juegan en el cliente, que alli no manda estados
	 * ni toca el planeta (sin NetGame). Mal dice estar en el hangar para que el anti-triche no le mire, manda un estado lejos y
	 * desde alli rompe, pone, recoge, abre una cantina, activa una bomba y tira: nada de eso se hace y no se mueve del ultimo sitio
	 * visto; lo mismo desde la nave nodriza. Al volver, el anti-triche sigue desde ese sitio: el salto se corrige. Hugo juega
	 * normal, con su paso por el hangar desde su nave: todo le vale y el anti-triche no le apunta nada.
	 */
	static function awayTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		server.cheat.enabled = true;
		server.listen("127.0.0.1", 55125);
		clients = [];
		// Olga, la primera: propietaria, en creativo (el anti-triche no la mira)
		var own = add(new TestClient("Olga", secret(195)));
		own.tcp(55125);
		until(() -> own.welcome != null);
		var mal = add(new TestClient("Mal", secret(196)));
		var hon = add(new TestClient("Hugo", secret(197)));
		for( c in [mal, hon] ) c.tcp(55125);
		until(() -> mal.welcome != null && hon.welcome != null);
		for( c in [mal, hon] ) c.client.send(CNewGame(false));
		until(() -> mal.has(m -> m.match(SRecord(_))) && hon.has(m -> m.match(SRecord(_))));
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		var pid = TutoSetup.PLANET;
		// cada uno en su planeta (el mismo terreno: la misma semilla)
		for( c in [mal, hon] ) c.client.send(CLand("", pid));
		var ms = sess(mal), hs = sess(hon);
		check("fuera: planetas listos", until(() -> ms.instance != null && ms.instance.ready() && hs.instance != null && hs.instance.ready(), 90));
		var cheat = server.cheat;
		function flags() return [for( k => v in cheat.counts ) k + " " + v].join(", ");
		function st( x : Float, y : Float, z : Float ) : NetState
			return { id : 0, x : x, y : y, z : z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. };
		function at( s : GameServer.Session, x : Float, y : Float, z : Float ) : Bool
			return s.pos != null && Math.abs(s.pos.x - x) < 0.001 && Math.abs(s.pos.y - y) < 0.001 && Math.abs(s.pos.z - z) < 0.001;
		function where( s : GameServer.Session ) return s.pos == null ? "sin estado" : s.pos.x + "," + s.pos.y + "," + s.pos.z;
		var ship = WorldData.SHIP_Z + 2;
		var rock = Block.get(BRock), chest = Block.get(BChest);
		function give( c : TestClient, s : GameServer.Session ) {
			for( i in 0...s.record.inv.t.length ) s.record.inv.t[i] = null;
			s.record.inv.t[0] = { k : rock.index, n : 10 };
			s.record.inv.t[1] = { k : chest.index, n : 1 };
			server.worlds.items.sendInv(s);
			until(() -> count(lastInv(c), rock.index) == 10);
		}
		var seq = 100;
		// la respuesta a la orden q (SSetResult); null si no llega
		function answer( c : TestClient, q : Int ) : Null<Bool> {
			until(() -> result(c, q) != null, 2);
			return result(c, q);
		}
		function invAck( c : TestClient, q : Int ) return until(() -> c.has(m -> switch( m ) { case SInventory(a, _): a == q; default: false; }), 2);
		function chestFor( c : TestClient, x : Int, y : Int, z : Int ) : Bool
			return c.has(m -> switch( m ) { case SChest(cx, cy, cz, v, _, _): cx == x && cy == y && cz == z && v >= 0; default: false; });
		// llega en su nave y baja por el teletransportador, como en el juego
		function arrive( c : TestClient, s : GameServer.Session, sp : { x : Float, y : Float, z : Float } ) {
			c.client.send(CState(st(sp.x, sp.y, ship)));
			c.client.send(CState(st(sp.x, sp.y, sp.z)));
			return until(() -> at(s, sp.x, sp.y, sp.z));
		}

		// 1) Hugo: un juego normal. Llega, vuelve a su nave, entra en el hangar (el juego ya no manda estados), sale, baja y juega
		var hw = hs.instance.world, hsp = dryPoint(hw);
		give(hon, hs);
		var arrived = arrive(hon, hs, hsp);
		hon.client.send(CState(st(hsp.x, hsp.y, ship)));
		until(() -> at(hs, hsp.x, hsp.y, ship));
		hon.client.send(CWhere(WHangar));
		until(() -> hs.clientPlace == WHangar);
		until(() -> false, 1);
		hon.client.send(CWhere(WNone));
		check("fuera: Hugo entra en el hangar desde su nave, sale y baja por el teletransportador",
			arrived && until(() -> hs.clientPlace == WNone) && arrive(hon, hs, hsp) && flags() == "", where(hs) + " " + flags());
		var hx = Std.int(hsp.x) + 1, hy = Std.int(hsp.y), hz = hw.topCollide(hx, hy) - 1;
		var hb = hw.block(hx, hy, hz);
		var q = ++seq;
		hon.client.send(CBreak(q, hx, hy, hz, hb.index));
		check("fuera: despues del hangar, Hugo rompe", answer(hon, q) == true && hw.block(hx, hy, hz) == null);
		q = ++seq;
		hon.client.send(CPlace(q, hx, hy, hz, rock.index, 0, 1));
		check("fuera: pone", answer(hon, q) == true && hw.block(hx, hy, hz) == rock && until(() -> count(lastInv(hon), rock.index) == 9));
		var hd = server.worlds.items.spawn(hs.instance, hsp.x, hsp.y, hsp.z + 0.5, rock, 1);
		q = ++seq;
		hon.client.send(CPick(q, hd.id));
		check("fuera: recoge", invAck(hon, q) && count(lastInv(hon), rock.index) == 10 && !hs.instance.items.drops.exists(hd.id));
		var cx = Std.int(hsp.x) + 2, cz = hw.topCollide(cx, hy);
		q = ++seq;
		hon.client.send(CPlace(q, cx, hy, cz, chest.index, 0, 2));
		answer(hon, q);
		hon.client.send(CChestOpen(cx, hy, cz));
		check("fuera: abre su cantina", until(() -> chestFor(hon, cx, hy, cz)));
		hon.client.send(CChestClose);
		var drops0 = Lambda.count(hs.instance.items.drops);
		q = ++seq;
		hon.client.send(CThrow(q, 1, 1));
		check("fuera: tira", invAck(hon, q) && count(lastInv(hon), rock.index) == 9 && Lambda.count(hs.instance.items.drops) == drops0 + 1);
		check("fuera: el anti-triche no le apunta nada a Hugo", flags() == "", flags());

		// 2) Mal llega, dice estar en el hangar y manda un estado lejos, en tierra
		var mi = ms.instance, mw = mi.world, size = mw.size, msp = dryPoint(mw);
		give(mal, ms);
		arrive(mal, ms, msp);
		var bx = Std.int(msp.x), by = Std.int(msp.y);
		var under = mw.block(bx, by, Std.int(msp.z) - 1);
		// lejos (mas que lo que se deja al volver, ServerAnticheat.ARRIVAL), sobre el mismo bloque que en su sitio
		var fx = -1, off = Std.int(Math.min(40, size / 2 - 4));
		for( d in off...off + 20 ) {
			var x = (bx + d) % size;
			if( fx < 0 && mw.block(x, by, mw.topCollide(x, by) - 1) == under && mw.block(x + 1, by, mw.topCollide(x + 1, by) - 1) == under ) fx = x;
		}
		var fz = mw.topCollide(fx, by), far = st(fx + 0.5, by + 0.5, fz + 0.01);
		mal.client.send(CWhere(WHangar));
		until(() -> ms.clientPlace == WHangar);
		mal.client.send(CState(far));
		until(() -> false, 0.3);
		check("fuera: en el hangar, un estado no le mueve en el planeta", at(ms, msp.x, msp.y, msp.z), where(ms));
		q = ++seq;
		mal.client.send(CBreak(q, fx, by, fz - 1, under.index));
		check("fuera: en el hangar no rompe", answer(mal, q) == false && mw.block(fx, by, fz - 1) == under);
		q = ++seq;
		var px = (fx + 1) % size, pz = mw.topCollide(px, by);
		mal.client.send(CPlace(q, px, by, pz, rock.index, 0, 1));
		check("fuera: no pone, y su inventario vuelve a ser el del servidor", answer(mal, q) == false && mw.block(px, by, pz) != rock
			&& invAck(mal, q) && count(lastInv(mal), rock.index) == 10);
		var md = server.worlds.items.spawn(mi, far.x, far.y, far.z + 0.5, rock, 1);
		q = ++seq;
		mal.client.send(CPick(q, md.id));
		check("fuera: no recoge", invAck(mal, q) && count(lastInv(mal), rock.index) == 10 && mi.items.drops.exists(md.id));
		var kx = (fx + 2) % size, kz = mw.topCollide(kx, by);
		mw.setBlock(kx, by, kz, chest);
		mal.client.send(CChestOpen(kx, by, kz));
		until(() -> false, 0.3);
		check("fuera: no abre una cantina", !chestFor(mal, kx, by, kz) && mi.items.leases.get(kx + "," + by + "," + kz) != ms);
		var bomb = Block.get(BArtiBomb), ox = (fx + 3) % size, oz = mw.topCollide(ox, by);
		mw.setBlock(ox, by, oz, bomb);
		mal.client.send(CActivate(ox, by, oz));
		until(() -> false, 0.3);
		check("fuera: no activa una bomba", mw.block(ox, by, oz) == bomb && !mal.has(m -> m.match(SBomb(_, _, _))));
		var mdrops = Lambda.count(mi.items.drops);
		q = ++seq;
		mal.client.send(CThrow(q, 1, 1));
		check("fuera: no tira", invAck(mal, q) && count(lastInv(mal), rock.index) == 10 && Lambda.count(mi.items.drops) == mdrops);

		// 3) lo mismo desde la nave nodriza
		mal.client.send(CWhere(WMother));
		until(() -> ms.clientPlace == WMother);
		mal.client.send(CState(far));
		q = ++seq;
		mal.client.send(CBreak(q, fx, by, fz - 1, under.index));
		check("fuera: desde la nave nodriza tampoco", answer(mal, q) == false && mw.block(fx, by, fz - 1) == under && at(ms, msp.x, msp.y, msp.z), where(ms));

		// 4) vuelve al planeta lejos de donde estaba: el anti-triche sigue desde el ultimo sitio visto y le devuelve alli
		var corrects = Lambda.count(mal.msgs, m -> m.match(SCorrect(_, _, _, _)));
		mal.client.send(CWhere(WNone));
		until(() -> ms.clientPlace == WNone);
		mal.client.send(CState(far));
		check("fuera: al volver, el salto desde el hangar se corrige", until(() -> Lambda.count(mal.msgs, m -> m.match(SCorrect(_, _, _, _))) > corrects)
			&& at(ms, msp.x, msp.y, msp.z), where(ms));
		check("fuera: todos siguen conectados", Lambda.foreach([own, mal, hon], c -> !c.closed && c.kicked == null));
		server.stop();
		clients = [];
	}

	/**
	 * Posiciones fuera del mundo (anadido del port). En un servidor sin el anti-triche (el de PC, por defecto; antes tambien
	 * diciendo estar en el hangar: awayTest) un cliente manda un estado a 99000 bloques, tira un bloque y muere alli: el suelto y el
	 * contenedor nacian fuera del planeta (en
	 * Node, mirar sus celdas lanzaba en cada paso y el mundo entero dejaba de simularse; el contenedor, guardado, volvia con cada
	 * arranque) y, en el borde de lo que acepta el protocolo, un bloque mas alla: ningun cliente del planeta podia leer el mensaje.
	 * Aqui: el servidor no guarda ni manda nada fuera del planeta (dando la vuelta: quien pilota manda su sitio sin ella), una fila
	 * de la base guardada fuera se arregla al cargarla, y un planeta cuyo paso falla no para los demas ni llena el registro.
	 */
	static function positionsTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.genBudgetMs = 50;
		// con el anti-triche, como el servidor de Eternaltwin; lo que llega de lejos, con el apagado (el de PC, por defecto)
		server.cheat.enabled = true;
		server.listen("127.0.0.1", 55122);
		clients = [];
		// Olga, la primera: propietaria, en creativo (el anti-triche no la mira)
		var own = add(new TestClient("Olga", secret(190)));
		own.tcp(55122);
		until(() -> own.welcome != null);
		var mal = add(new TestClient("Mal", secret(191)));
		var vic = add(new TestClient("Vic", secret(192)));
		var oto = add(new TestClient("Oto", secret(193)));
		for( c in [mal, vic, oto] ) c.tcp(55122);
		until(() -> mal.welcome != null && vic.welcome != null && oto.welcome != null);
		var all = [own, mal, vic, oto];
		for( c in all ) c.client.send(CNewGame(false));
		until(() -> Lambda.foreach(all, c -> c.has(m -> m.match(SRecord(_)))));
		function sess( c : TestClient ) return @:privateAccess server.sessionById(c.id);
		function landed( c : TestClient, from = 0 ) {
			for( i in from...c.msgs.length ) if( c.msgs[i].match(SPlanetData(_, _, _, _, _, _, _, _, _, _)) ) return true;
			return false;
		}
		var pid = TutoSetup.PLANET;
		// cada uno en su planeta (el mismo terreno: la misma semilla) y Vic, invitado, en el de Mal
		for( c in [own, mal, oto] ) c.client.send(CLand("", pid));
		until(() -> landed(mal));
		mal.client.send(CInvite(pid, vic.id));
		until(() -> vic.has(m -> m.match(SForeign(_))) && vic.notice("mp.invited"));
		var ms = sess(mal), vs = sess(vic), os = sess(oto), ws = sess(own);
		var mpub = server.db.pubOf(ms.uid);
		vic.client.send(CLand(mpub, pid));
		check("posiciones: planetas listos", until(() -> Lambda.foreach([ms, os, ws], s -> s.instance != null && s.instance.ready()) && vs.instance == ms.instance, 90));
		var inst = ms.instance, size = inst.world.size, key = inst.key;
		var sp = dryPoint(inst.world);
		var cheat = server.cheat;
		function flags() return [for( k => v in cheat.counts ) k + " " + v].join(", ");
		function st( x : Float, y : Float, z : Float, yaw = 0. ) : NetState
			return { id : 0, x : x, y : y, z : z, yaw : yaw, pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. };
		function at( s : GameServer.Session, x : Float, y : Float, z : Float ) : Bool
			return s.pos != null && Math.abs(s.pos.x - x) < 0.001 && Math.abs(s.pos.y - y) < 0.001 && Math.abs(s.pos.z - z) < 0.001;
		function where( s : GameServer.Session ) return s.pos == null ? "sin estado" : s.pos.x + "," + s.pos.y + "," + s.pos.z;
		// llega en su nave y baja por el teletransportador, como en el juego
		function arrive( c : TestClient, s : GameServer.Session ) {
			c.client.send(CState(st(sp.x, sp.y, WorldData.SHIP_Z + 2)));
			c.client.send(CState(st(sp.x, sp.y, sp.z)));
			return until(() -> at(s, sp.x, sp.y, sp.z));
		}
		check("posiciones: llegan a pie a su sitio", arrive(mal, ms) && arrive(vic, vs) && arrive(oto, os) && flags() == "", flags());
		var rock = Block.get(BRock);
		function give( c : TestClient, s : GameServer.Session ) {
			for( i in 0...s.record.inv.t.length ) s.record.inv.t[i] = null;
			s.record.inv.t[0] = { k : rock.index, n : 10 };
			server.worlds.items.sendInv(s);
			until(() -> count(lastInv(c), rock.index) == 10);
		}
		for( c in [mal, vic, oto] ) give(c, sess(c));
		var seq = 100;
		function throwOne( c : TestClient ) {
			var q = ++seq;
			c.client.send(CThrow(q, 1, 1));
			until(() -> c.has(m -> switch( m ) { case SInventory(a, _): a == q; default: false; }));
		}
		// tira una roca en su planeta y la ve posarse (SLootRest): los sueltos solo se mueven en el paso de su planeta
		function alive( c : TestClient ) : Bool {
			var from = c.msgs.length;
			throwOne(c);
			return until(() -> {
				var id = -1, rest = false;
				for( i in from...c.msgs.length ) switch( c.msgs[i] ) {
					case SAddLoot(l): if( id < 0 && l.gi == rock.index && !l.container ) id = l.id;
					case SLootRest(r, _, _, _): if( r == id ) rest = true;
					default:
				}
				rest;
			}, 10);
		}
		function logLines( text : String ) return sys.io.File.getContent(dir + "/serveur.log").split("\n").filter(l -> l.indexOf(text) >= 0);
		function connected() return Lambda.foreach(all, c -> !c.closed && c.kicked == null);

		// 0) lo que manda un juego normal: dentro del planeta se queda igual; en la costura (x justo en size, o algo por debajo de 0)
		// y pilotando (Ship.slide no da la vuelta: vueltas enteras de mas) es el mismo sitio en 0..size
		var ship = WorldData.SHIP_Z + 2;
		own.client.send(CState(st(size - 0.25, 0.25, ship)));
		var inside = until(() -> at(ws, size - 0.25, 0.25, ship));
		own.client.send(CState(st(size, -0.25, ship)));
		var seam = until(() -> at(ws, 0, size - 0.25, ship));
		own.client.send(CState(st(3.5 + 5 * size, 7.25 - 4 * size, ship)));
		check("posiciones: dentro del planeta se queda igual; en la costura y con vueltas de mas, el mismo sitio en 0..size",
			inside && seam && until(() -> at(ws, 3.5, 7.25, ship)), inside + " " + seam + " " + where(ws));
		// Oto en su nave, con una vuelta entera de mas: el mismo sitio, y el anti-triche no ve ningun salto
		oto.client.send(CState(st(sp.x, sp.y, ship)));
		oto.client.send(CState(st(sp.x + size, sp.y - 2 * size, ship)));
		check("posiciones: una vuelta entera en su nave no es un salto para el anti-triche", until(() -> at(os, sp.x, sp.y, ship)) && flags() == "", where(os) + " " + flags());
		oto.client.send(CState(st(sp.x, sp.y, sp.z)));
		until(() -> at(os, sp.x, sp.y, sp.z));

		// 1) sin el anti-triche, Mal manda un estado a 99000 bloques y tira una roca
		var far = 99000.5, fx = far % size, fy = size - far % size;
		cheat.enabled = false;
		mal.client.send(CState(st(far, -far, sp.z)));
		throwOne(mal);
		check("posiciones: un estado a 99000 bloques se guarda dentro del planeta, dando la vuelta", at(ms, fx, fy, sp.z), where(ms));
		var seen : NetState = null;
		check("posiciones: los demas del planeta lo ven dentro", until(() -> { seen = lastStateOf(vic, mal.id); seen != null && Math.abs(seen.x - fx) < 0.001; })
			&& inPlanet(size, seen.x, seen.y, seen.z), seen == null ? "sin estado" : seen.x + "," + seen.y);
		check("posiciones: lo que tira alli nace dentro del planeta", count(lastInv(mal), rock.index) == 9 && Lambda.count(inst.items.drops) == 1
			&& strayDrops(inst).length == 0, strayDrops(inst).join(" "));
		check("posiciones: y asi lo reciben los demas", until(() -> Lambda.exists([for( l in loots(vic) ) l], l -> l.gi == rock.index && l.n == 1))
			&& strayLoots(vic, size).length == 0, strayLoots(vic, size).join(" "));

		// 2) y muere alli: el contenedor de su equipo, que se guarda
		var patches = patchCount(mal, "escorp");
		mal.client.send(CDeath(false));
		until(() -> patchCount(mal, "escorp") > patches);
		check("posiciones: el contenedor de quien muere alli queda dentro del planeta", Lambda.exists(inst.items.drops, d -> d.loot != null)
			&& strayDrops(inst).length == 0, strayDrops(inst).join(" "));
		check("posiciones: y asi lo reciben los demas", until(() -> Lambda.exists([for( l in loots(vic) ) l], l -> l.container))
			&& strayLoots(vic, size).length == 0, strayLoots(vic, size).join(" "));
		function saved() : Array<Dynamic> return [for( j in server.db.loadLoot(key) ) haxe.Json.parse(j)];
		function savedOut() return [for( l in saved() ) if( !inPlanet(size, l.x, l.y, l.z) ) l.x + "," + l.y + "," + l.z];
		server.worlds.commit();
		check("posiciones: el contenedor se guarda dentro del planeta", saved().length == 1 && savedOut().length == 0, savedOut().join(" "));
		until(() -> false, 1);
		check("posiciones: ningun paso del mundo ha fallado y todos siguen conectados", logLines("server error").length == 0 && logLines("tick failed").length == 0
			&& connected() && strayDrops(inst).length == 0, logLines("server error").concat(logLines("tick failed")).join(" | "));
		check("posiciones: el planeta de Oto sigue simulandose", alive(oto));

		// 3) un planeta cuyo paso falla (aqui, un suelto roto puesto a mano) no para los demas, y queda apuntado una vez
		var other = os.instance;
		function broken( bad : PlanetInstance, c : TestClient ) : Bool {
			bad.items.drops.set(-7, null);
			var ok = alive(c);
			bad.items.drops.remove(-7);
			return ok;
		}
		check("posiciones: falla el paso del planeta de Mal: el de Oto sigue", broken(inst, oto));
		check("posiciones: falla el paso del planeta de Oto: el de Mal sigue", broken(other, vic));
		var failed = logLines("tick failed");
		check("posiciones: el fallo de cada planeta queda apuntado, una vez y no veinte por segundo", failed.length == 2
			&& Lambda.exists(failed, l -> l.indexOf(key) >= 0) && Lambda.exists(failed, l -> l.indexOf(other.key) >= 0), failed.length + " lineas");
		check("posiciones: quitado el fallo, los dos planetas siguen", alive(vic) && alive(oto) && connected());

		// 4) el planeta se descarga y se vuelve a cargar con filas guardadas fuera (un servidor de antes las guardaba tal cual) o
		// con numeros imposibles: quedan dentro, tambien en la base, y quien llega las recibe sin perder la conexion
		cheat.enabled = true;
		mal.client.send(CTakeoff);
		vic.client.send(CTakeoff);
		until(() -> ms.instance == null && vs.instance == null);
		var worlds = @:privateAccess server.worlds;
		@:privateAccess worlds.unload(@:privateAccess worlds.instances.get(key));
		check("posiciones: el planeta de Mal se descarga", !@:privateAccess worlds.instances.exists(key));
		server.db.begin();
		server.db.saveLoot(key, 901, haxe.Json.stringify({ id : 901, key : "p", x : far, y : -far, z : sp.z, t : [{ k : rock.index, n : 3 }], charges : [] }));
		server.db.saveLoot(key, 902, '{"id":902,"key":"p","x":1e300,"y":-1e300,"z":-1e300,"t":[{"k":' + rock.index + ',"n":2}],"charges":[]}');
		server.db.saveLoot(key, 903, '{"id":903,"key":"p","x":12.5,"y":-0.5,"z":1e300,"t":[{"k":' + rock.index + ',"n":1}],"charges":[]}');
		server.db.commit();
		var mfrom = mal.msgs.length, vfrom = vic.msgs.length;
		mal.client.send(CLand("", pid));
		vic.client.send(CLand(mpub, pid));
		check("posiciones: el planeta se vuelve a cargar de lo guardado", until(() -> ms.instance != null && ms.instance != inst && ms.instance.ready()
			&& vs.instance == ms.instance && landed(mal, mfrom) && landed(vic, vfrom), 60));
		inst = ms.instance;
		if( inst == null ) {
			// un contenedor fuera de lo que acepta el protocolo cierra la conexion de quien llega
			check("posiciones: quien llega sigue conectado", connected(), mal.lastEvent() + " " + vic.lastEvent());
			server.stop();
			clients = [];
			return;
		}
		var conts = Lambda.count(inst.items.drops, d -> d.loot != null);
		check("posiciones: los contenedores guardados fuera quedan dentro al cargarlos", conts == 4 && strayDrops(inst).length == 0, conts + " " + strayDrops(inst).join(" "));
		until(() -> false, 1.5);
		server.worlds.commit();
		check("posiciones: y la base queda arreglada", saved().length == 4 && savedOut().length == 0, saved().length + " " + savedOut().join(" "));
		check("posiciones: quien llega los recibe dentro del planeta y sigue conectado", connected()
			&& Lambda.count(mal.msgs.slice(mfrom), m -> switch( m ) { case SAddLoot(l): l.container; default: false; }) == 4
			&& Lambda.count(vic.msgs.slice(vfrom), m -> switch( m ) { case SAddLoot(l): l.container; default: false; }) == 4
			&& strayLoots(mal, size, mfrom).length == 0 && strayLoots(vic, size, vfrom).length == 0,
			strayLoots(mal, size, mfrom).concat(strayLoots(vic, size, vfrom)).join(" ") + " " + mal.lastEvent() + " " + vic.lastEvent());

		// 5) en el borde de lo que acepta el protocolo (100000): lo tirado nacia un bloque mas alla y ningun cliente del planeta
		// podia leer el mensaje (todos fuera)
		arrive(mal, ms);
		arrive(vic, vs);
		give(mal, ms);
		cheat.enabled = false;
		mal.client.send(CState(st(100000, 100000, sp.z)));
		throwOne(mal);
		mal.client.send(CState(st(-100000, -100000, sp.z, Math.PI)));
		throwOne(mal);
		cheat.enabled = true;
		until(() -> false, 1);
		check("posiciones: en el borde del protocolo, lo tirado queda dentro y nadie pierde la conexion", connected() && count(lastInv(mal), rock.index) == 8
			&& strayDrops(inst).length == 0 && strayLoots(vic, size, vfrom).length == 0 && strayLoots(mal, size, mfrom).length == 0,
			strayDrops(inst).join(" ") + " " + mal.lastEvent() + " " + vic.lastEvent());
		check("posiciones: al final, los planetas siguen simulandose y el registro sin mas fallos", alive(vic) && alive(oto)
			&& logLines("server error").length == 0 && logLines("tick failed").length == 2, logLines("server error").join(" | "));
		server.stop();
		clients = [];
	}

	/**
	 * Lo de positionsTest contra un servidor de pruebas ya en marcha, solo de este PC (nunca el de Eternaltwin): el de Node, donde
	 * leer fuera de las celdas lanza un RangeError (en HashLink da 0 y el suelto solo cae). Se arranca con GALAXY55_PORT=PUERTO,
	 * GALAXY55_REQUIRE_ETWIN=0, GALAXY55_ANTICHEAT=0 (sin el, nada para un estado lejano; con el, ni desde el hangar: awayTest) y una
	 * base vacia (los jugadores son siempre los mismos). Mal aterriza el primero e invita a Vic; Oto va
	 * a su planeta, que el servidor simula despues del de Mal (antes, el fallo de uno paraba los dos). Lo que queda en la base se
	 * mira fuera (planet_loot)
	 */
	static function positionsRemoteTest( host : String, port : Int ) {
		if( host != "127.0.0.1" && host != "localhost" && host != "::1" ) {
			check("posiciones remoto: solo un servidor de pruebas de este PC", false, host);
			return;
		}
		server = null;
		clients = [];
		function join( name : String, n : Int ) {
			var c = add(new TestClient(name, secret(n)));
			c.client.connectTcp(host, port);
			return c;
		}
		var mal = join("Mal", 211), vic = join("Vic", 212), oto = join("Oto", 213);
		var all = [mal, vic, oto];
		check("posiciones remoto: entran", until(() -> Lambda.foreach(all, c -> c.welcome != null), 15), [for( c in all ) c.lastEvent()].join(" "));
		for( c in all ) c.client.send(CNewGame(false));
		until(() -> Lambda.foreach(all, c -> c.has(m -> m.match(SRecord(_)))), 15);
		// en el servidor de Eternaltwin nadie tiene creativo: lo que se tira se compra al robot
		var ware : Market.Ware = null;
		for( x in Market.wares ) if( ware == null && x.onSale && x.charge == null && x.base > 0 ) ware = x;
		var gi = ware.block.index;
		for( c in all ) c.client.send(CEcon(1, EBuy, ware.key, 10));
		check("posiciones remoto: compran 10 " + ware.key, until(() -> Lambda.foreach(all, c -> count(lastInv(c), gi) == 10), 10));
		// el terreno, como el cliente, de los datos del planeta (SPlanetData) que le llegan a c desde su mensaje from
		function terrain( c : TestClient, from : Int ) : WorldData {
			var w : WorldData = null;
			until(() -> {
				for( i in from...c.msgs.length ) switch( c.msgs[i] ) {
				case SPlanetData(_, seed, biome, size, gv, ev, _, _, _, _): w = new WorldData(seed, biome, size, null, null, gv, CalendarEvents.decode(ev));
				default:
				}
				w != null;
			}, 60);
			if( w != null ) while( !w.genStep(haxe.Timer.stamp(), 1000) ) {}
			return w;
		}
		var pid = TutoSetup.PLANET;
		mal.client.send(CLand("", pid));
		var wm = terrain(mal, 0);
		mal.client.send(CInvite(pid, vic.id));
		var mpub : String = null;
		until(() -> {
			for( m in vic.msgs ) switch( m ) {
			case SForeign(l): for( f in l ) if( f.owner == "Mal" && Lambda.exists(f.planets, p -> p.pid == pid) ) mpub = f.pub;
			default:
			}
			mpub != null;
		}, 10);
		var vland = vic.msgs.length;
		vic.client.send(CLand(mpub == null ? "" : mpub, pid));
		oto.client.send(CLand("", pid));
		var wv = terrain(vic, vland), wo = terrain(oto, 0);
		check("posiciones remoto: Mal y Vic en el planeta de Mal, Oto en el suyo", wm != null && wv != null && wo != null && mpub != null);
		if( wm == null || wo == null ) return;
		var size = wm.size, sm = dryPoint(wm), so = dryPoint(wo);
		function st( x : Float, y : Float, z : Float, yaw = 0. ) : NetState
			return { id : 0, x : x, y : y, z : z, yaw : yaw, pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. };
		// llega en su nave y baja por el teletransportador, como en el juego (el anti-triche del servidor)
		function arrive( c : TestClient, p : { x : Float, y : Float, z : Float } ) {
			c.client.send(CState(st(p.x, p.y, WorldData.SHIP_Z + 2)));
			c.client.send(CState(st(p.x, p.y, p.z)));
		}
		arrive(mal, sm);
		arrive(vic, sm);
		arrive(oto, so);
		until(() -> false, 0.5);
		var seq = 100;
		function throwOne( c : TestClient ) {
			var q = ++seq;
			c.client.send(CThrow(q, 1, 1));
			until(() -> c.has(m -> switch( m ) { case SInventory(a, _): a == q; default: false; }));
		}
		// tira uno en su planeta y lo ve posarse (SLootRest): los sueltos solo se mueven en el paso de su planeta
		function alive( c : TestClient ) : Bool {
			var from = c.msgs.length;
			throwOne(c);
			return until(() -> {
				var id = -1, rest = false;
				for( i in from...c.msgs.length ) switch( c.msgs[i] ) {
					case SAddLoot(l): if( id < 0 && l.gi == gi && !l.container ) id = l.id;
					case SLootRest(r, _, _, _): if( r == id ) rest = true;
					default:
				}
				rest;
			}, 10);
		}
		// lo primero que cumple f entre lo que le ha llegado a c desde su mensaje from
		function firstLoot( c : TestClient, from : Int, f : NetLoot -> Bool ) : NetLoot {
			for( i in from...c.msgs.length ) switch( c.msgs[i] ) { case SAddLoot(l): if( f(l) ) return l; default: }
			return null;
		}
		function where( l : NetLoot ) return l == null ? "nada" : l.x + "," + l.y + "," + l.z;
		function connected() return Lambda.foreach(all, c -> !c.closed && c.kicked == null);
		check("posiciones remoto: los dos planetas se simulan", alive(vic) && alive(oto));

		// 1) Mal manda un estado a 99000 bloques y tira uno
		var far = 99000.5, vfrom = vic.msgs.length;
		mal.client.send(CState(st(far, -far, sm.z)));
		throwOne(mal);
		var seen : NetState = null;
		until(() -> {
			for( i in vfrom...vic.msgs.length ) switch( vic.msgs[i] ) { case SStates(l): for( s in l ) if( s.id == mal.id ) seen = s; default: }
			seen != null && seen.x != sm.x;
		}, 3);
		check("posiciones remoto: Vic ve a Mal dentro del planeta", seen != null && inPlanet(size, seen.x, seen.y, seen.z),
			seen == null ? "ningun estado nuevo (el planeta ya no se simula)" : seen.x + "," + seen.y);
		var thrown = null;
		until(() -> (thrown = firstLoot(vic, vfrom, l -> l.gi == gi && !l.container)) != null, 3);
		check("posiciones remoto: lo que tira alli le llega a Vic dentro del planeta", thrown != null && inPlanet(size, thrown.x, thrown.y, thrown.z), where(thrown));
		until(() -> false, 1);
		check("posiciones remoto: el planeta de Mal se sigue simulando", alive(vic));
		check("posiciones remoto: el de Oto tambien", alive(oto));

		// 2) y muere alli: el contenedor de su equipo (se guarda: planet_loot)
		vfrom = vic.msgs.length;
		mal.client.send(CDeath(false));
		var box = null;
		until(() -> (box = firstLoot(vic, vfrom, l -> l.container)) != null, 5);
		check("posiciones remoto: el contenedor de Mal le llega a Vic dentro del planeta", box != null && inPlanet(size, box.x, box.y, box.z), where(box));
		until(() -> false, 2.5);

		// 3) en el borde de lo que acepta el protocolo (100000) Vic tira dos: lo tirado nacia un bloque mas alla y ningun cliente del
		// planeta podia leer el mensaje (Mal y Vic fuera)
		vfrom = vic.msgs.length;
		vic.client.send(CState(st(100000, 100000, sm.z)));
		throwOne(vic);
		vic.client.send(CState(st(-100000, -100000, sm.z, Math.PI)));
		throwOne(vic);
		until(() -> false, 1);
		var edge = [for( i in vfrom...vic.msgs.length ) switch( vic.msgs[i] ) { case SAddLoot(l) if( l.gi == gi && !l.container ): l; default: null; }];
		edge = edge.filter(l -> l != null);
		check("posiciones remoto: en el borde del protocolo, lo tirado queda dentro y nadie pierde la conexion", connected() && edge.length == 2
			&& !Lambda.exists(edge, l -> !inPlanet(size, l.x, l.y, l.z)), [for( l in edge ) where(l)].join(" ") + " " + mal.lastEvent() + " " + vic.lastEvent());
		arrive(vic, sm);
		until(() -> false, 0.5);
		check("posiciones remoto: al final, los dos planetas se siguen simulando", alive(vic) && alive(oto));
		for( c in all ) c.client.close();
		until(() -> false, 0.3);
		clients = [];
	}

	static function kubeSlotsTest() {
		var first = KubeCore.blocksFor(0)[0].index;
		var p = SaveNames.resolve("BNoSuchBlockFromANewerVersion");
		var last = KubeCore.blocksFor(KubeCore.MAX - 1);
		var contiguous = true;
		for( i in 0...KubeCore.MAX ) if( KubeCore.blocksFor(i)[0].index != first + i * KubeCore.PER ) contiguous = false;
		check("kubes: un bloque de remplazo va detras de los " + KubeCore.MAX + " kubes, que siguen seguidos",
			SaveNames.isUnknown(p) && contiguous && p.index > last[KubeCore.PER - 1].index, "remplazo #" + p.index + ", ultimo kube #" + last[KubeCore.PER - 1].index);
	}

	/**
	 * los registros del anfitrion (serveur.log, chat.log): un bucle de conexiones TCP deja unas lineas y una que cuenta las demas
	 * (ServerFiles.logConnection), y al pasar de ServerFiles.LOG_MAX cada registro pasa a .1 y .2 (el de antes, al .1)
	 */
	static function logsTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55181);
		clients = [];
		function content( f : String ) return sys.FileSystem.exists(dir + "/" + f) ? sys.io.File.getContent(dir + "/" + f) : "";
		function count( f : String, what : String ) return Lambda.count(content(f).split("\n"), l -> l.indexOf(what) >= 0);
		// 150 conexiones TCP una tras otra, sin entrar
		var n = 150, first = @:privateAccess server.nextId;
		for( _ in 0...n ) {
			var so = new sys.net.Socket();
			so.connect(new sys.net.Host("127.0.0.1"), 55181);
			var id = @:privateAccess server.nextId;
			until(() -> @:privateAccess server.nextId > id, 1);
			so.close();
			until(() -> false, 0.005);
		}
		until(() -> false, 0.3);
		check("registros: las " + n + " conexiones llegan", @:privateAccess server.nextId - first == n, "" + (@:privateAccess server.nextId - first));
		var max = ServerFiles.CONN_LINES;
		check("registros: " + n + " conexiones, " + max + " lineas", count("serveur.log", "from 127.0.0.1") == max, count("serveur.log", "from 127.0.0.1") + " lineas");
		// la siguiente linea del registro escribe antes la cuenta de las demas
		server.files.log("prueba: otra linea");
		var log = content("serveur.log");
		check("registros: y una que cuenta las demas, antes de la siguiente", log.indexOf((n - max) + " more connection line(s) not written") >= 0
			&& log.indexOf("not written") < log.indexOf("prueba: otra linea"), log.substr(log.length - 300));
		// sin nada despues: sale sola acabado el rato (ServerFiles.poll)
		for( _ in 0...30 ) {
			var so = new sys.net.Socket();
			so.connect(new sys.net.Host("127.0.0.1"), 55181);
			var id = @:privateAccess server.nextId;
			until(() -> @:privateAccess server.nextId > id, 1);
			so.close();
		}
		@:privateAccess server.files.connAt -= 11;
		check("registros: sin nada mas, la cuenta sale sola pasado el rato", until(() -> count("serveur.log", "more connection line(s) not written") == 2, 4),
			"" + count("serveur.log", "more connection line(s) not written"));
		// otro rato: de nuevo unas lineas
		var so = new sys.net.Socket();
		@:privateAccess server.files.connAt -= 11;
		var before = count("serveur.log", "from 127.0.0.1");
		so.connect(new sys.net.Host("127.0.0.1"), 55181);
		check("registros: pasado el rato, la conexion se apunta", until(() -> count("serveur.log", "from 127.0.0.1") == before + 1, 2));
		so.close();
		// la rotacion: con un maximo pequeno, serveur.log y chat.log pasan a .1 y .2 y nada mas
		max = ServerFiles.LOG_MAX;
		ServerFiles.LOG_MAX = 4096;
		for( k in 0...300 ) {
			server.files.log("prueba de rotacion " + k);
			server.files.chat("[world Olga] mensaje de prueba " + k);
		}
		ServerFiles.LOG_MAX = max;
		function size( f : String ) return sys.FileSystem.exists(dir + "/" + f) ? sys.FileSystem.stat(dir + "/" + f).size : -1;
		for( f in ["serveur.log", "chat.log"] )
			check("registros: " + f + " pasa a .1 y .2, cada uno de 4 KiB como mucho", size(f) > 0 && size(f) <= 4096 && size(f + ".1") > 0 && size(f + ".1") <= 4096
				&& size(f + ".2") > 0 && size(f + ".2") <= 4096 && !sys.FileSystem.exists(dir + "/" + f + ".3"), size(f) + " " + size(f + ".1") + " " + size(f + ".2"));
		var last = content("serveur.log"), prev = content("serveur.log.1");
		check("registros: lo ultimo en serveur.log, lo de justo antes en .1", last.indexOf("prueba de rotacion 299") >= 0
			&& prev.indexOf("prueba de rotacion " + (299 - last.split("\n").length + 1)) >= 0);
		server.stop();
		// un registro grande de antes (sin rotacion): al abrir el servidor y escribir, pasa entero a .1
		var big = new StringBuf();
		for( k in 0...3000 ) big.add("linea vieja " + k + "\n");
		sys.io.File.saveContent(dir + "/serveur.log", big.toString());
		ServerFiles.LOG_MAX = 4096;
		server = new GameServer(dir);
		server.files.log("prueba: despues");
		ServerFiles.LOG_MAX = max;
		check("registros: uno grande de antes pasa a .1 al escribir", size("serveur.log") < 4096 && content("serveur.log.1").indexOf("linea vieja 2999") >= 0,
			size("serveur.log") + " " + size("serveur.log.1"));
		server.stop();
		clients = [];
	}

	/**
	 * Version de los .kube (KubeCore.FORMAT): en la 1, el editor guardaba dadas la vuelta las caras de los lados de un cubo (cube,
	 * cube6); al leerlas (KubeCore.fromKubeFile, como el servidor) se les vuelve a dar la vuelta. La 2, un .kube sin "format" (hecho
	 * a mano), las caras de arriba y abajo y las de un cuadro quedan como estan. Cada cara lleva un pixel marcado en x = 0.
	 */
	/**
	 * AtomicFile (settings.json, multijoueur.json, .kube): lo que queda tras un corte en cada paso de write se lee entero (found) y
	 * una lista de la carpeta lo vuelve a poner en su sitio (restore); un .tmp cortado la primera vez no cuenta
	 */
	static function atomicFileTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		var p = dir + "/settings.json";
		inline function put( f : String, s : String ) sys.io.File.saveContent(f, s);
		inline function get( f : String ) return f == null ? null : sys.io.File.getContent(f);
		inline function has( f : String ) return sys.FileSystem.exists(f);
		AtomicFile.writeText(p, "uno");
		check("archivos: escrito, sin .tmp ni .bak", get(p) == "uno" && !has(p + ".tmp") && !has(p + ".bak"));
		AtomicFile.writeText(p, "dos");
		check("archivos: reescrito, sin .tmp ni .bak", get(p) == "dos" && !has(p + ".tmp") && !has(p + ".bak"));
		// cortado mientras se escribia el .tmp: el de antes, en su sitio
		put(p + ".tmp", "tr");
		check("archivos: .tmp cortado: el de antes", get(AtomicFile.found(p)) == "dos");
		AtomicFile.writeText(p, "tres");
		check("archivos: el siguiente guardado pisa el .tmp cortado", get(p) == "tres" && !has(p + ".tmp") && !has(p + ".bak"));
		// cortado entre los dos cambios de nombre: el nuevo, entero, en .tmp; el de antes en .bak
		put(p + ".tmp", "cuatro");
		sys.FileSystem.rename(p, p + ".bak");
		check("archivos: cortado entre los cambios de nombre: el nuevo (.tmp)", get(AtomicFile.found(p)) == "cuatro");
		AtomicFile.restore(p);
		check("archivos: restore lo vuelve a poner en su sitio", get(p) == "cuatro" && !has(p + ".tmp"));
		AtomicFile.writeText(p, "cinco");
		check("archivos: guardar despues quita el .bak", get(p) == "cinco" && !has(p + ".bak"));
		// solo el .bak (el .tmp ya no esta): el de antes
		sys.FileSystem.rename(p, p + ".bak");
		check("archivos: solo el .bak: el de antes", get(AtomicFile.found(p)) == "cinco");
		sys.FileSystem.rename(p + ".bak", p);
		// la primera vez, cortado mientras se escribia el .tmp: no hay ninguno
		var q = dir + "/nuevo.kube";
		put(q + ".tmp", "cort");
		check("archivos: un .tmp cortado la primera vez no cuenta", AtomicFile.found(q) == null);
		AtomicFile.restore(q);
		check("archivos: ni se pone en su sitio", !has(q));
		deleteDir(dir);
	}

	static function kubeFormatTest() {
		function kube( shape : String, version : Null<Int>, faces : Array<String> ) : Bytes {
			var o : Dynamic = { name : "t", shape : shape, faces : faces };
			if( version != null ) o.format = version;
			if( shape == "painting" ) o.box = [0, 0, 0, 32, 2, 32];
			var entries = new List<haxe.zip.Entry>();
			function add( n : String, data : Bytes ) entries.add({ fileName : n, fileSize : data.length, fileTime : Date.now(), compressed : false,
				dataSize : data.length, data : data, crc32 : haxe.crypto.Crc32.make(data) });
			add("kube.json", Bytes.ofString(haxe.Json.stringify(o)));
			for( f in faces ) {
				var px = Bytes.alloc(KubeCore.FACE_BYTES);
				px.fill(0, px.length, 0x80);
				px.setInt32((5 * KubeCore.SIZE) * 4, 0xFF0000FF);
				var out = new haxe.io.BytesOutput();
				new format.png.Writer(out).write(format.png.Tools.build32BGRA(KubeCore.SIZE, KubeCore.SIZE, px));
				add(f + ".png", out.getBytes());
			}
			var zo = new haxe.io.BytesOutput();
			new haxe.zip.Writer(zo).write(entries);
			return zo.getBytes();
		}
		// en que columna de la fila 5 quedo el pixel marcado de la cara f (-1 = en ninguna de las dos puntas)
		function marked( k : KubeCore.NetKube, f : Int ) : Int {
			var row = f * KubeCore.FACE_BYTES + 5 * KubeCore.SIZE * 4, bg = k.faces.getInt32(row + 15 * 4);
			var l = k.faces.getInt32(row) != bg, r = k.faces.getInt32(row + (KubeCore.SIZE - 1) * 4) != bg;
			return l && !r ? 0 : r && !l ? KubeCore.SIZE - 1 : -1;
		}
		var c1 = KubeCore.fromKubeFile(kube("cube", 1, ["side", "up", "down"]), "c1");
		var c2 = KubeCore.fromKubeFile(kube("cube", 2, ["side", "up", "down"]), "c2");
		var c0 = KubeCore.fromKubeFile(kube("cube", null, ["side", "up", "down"]), "c0");
		var s1 = KubeCore.fromKubeFile(kube("cube6", 1, ["front", "back", "left", "right", "up", "down"]), "s1");
		var p1 = KubeCore.fromKubeFile(kube("painting", 1, ["side"]), "p1");
		check("kubes: version 1, el lado de un cubo se lee dado la vuelta; arriba y abajo no", c1 != null && marked(c1, KubeCore.SIDE) == KubeCore.SIZE - 1
			&& marked(c1, KubeCore.UP) == 0 && marked(c1, KubeCore.DOWN) == 0);
		check("kubes: version 2 y sin version, las caras como estan", c2 != null && c0 != null && marked(c2, KubeCore.SIDE) == 0 && marked(c0, KubeCore.SIDE) == 0);
		check("kubes: version 1, los 4 lados de un cube6 dados la vuelta, arriba no", s1 != null && marked(s1, KubeCore.FRONT) == KubeCore.SIZE - 1
			&& marked(s1, KubeCore.BACK) == KubeCore.SIZE - 1 && marked(s1, KubeCore.LEFT) == KubeCore.SIZE - 1 && marked(s1, KubeCore.RIGHT) == KubeCore.SIZE - 1
			&& marked(s1, KubeCore.UP) == 0);
		check("kubes: version 1, un cuadro como esta", p1 != null && marked(p1, KubeCore.SIDE) == 0);
		var repo = KubeCore.fromKubeFile(sys.io.File.getBytes("port/kubes/acier.kube"), "acier");
		var j : Dynamic = null;
		for( e in haxe.zip.Reader.readZip(new haxe.io.BytesInput(sys.io.File.getBytes("port/kubes/acier.kube"))) )
			if( e.fileName == "kube.json" ) j = haxe.Json.parse(haxe.zip.Reader.unzip(e).toString());
		check("kubes: los .kube del repositorio van en la version " + KubeCore.FORMAT, repo != null && j != null && j.format == KubeCore.FORMAT);
	}

	/**
	 * .kube piegados (bombas de descompresion): una entrada con data descriptor, otra que dice 1000 bytes y da 64 Mo, y una cara de
	 * 32x32 cuyo IDAT da 64 Mo de ceros. KubeCore.fromKubeFile los rechaza sin descomprimirlos enteros; los del repositorio pasan.
	 */
	static function kubeBombTest() {
		var json = Bytes.ofString(haxe.Json.stringify({ format : KubeCore.FORMAT, name : "t", shape : "cube", faces : ["side"] }));
		var zlib = haxe.zip.Compress.run(Bytes.alloc(64 << 20), 9);
		// deflate sin la cabecera zlib (2 bytes) ni el adler32 del final (4), como en un zip
		var raw = zlib.sub(2, zlib.length - 6);
		function zip( side : Bytes, compressed : Bool, size : Int ) : Bytes {
			var entries = new List<haxe.zip.Entry>();
			entries.add({ fileName : "kube.json", fileSize : json.length, fileTime : Date.now(), compressed : false, dataSize : json.length, data : json,
				crc32 : haxe.crypto.Crc32.make(json) });
			entries.add({ fileName : "side.png", fileSize : size, fileTime : Date.now(), compressed : compressed, dataSize : side.length, data : side, crc32 : 0 });
			var out = new haxe.io.BytesOutput();
			new haxe.zip.Writer(out).write(entries);
			return out.getBytes();
		}
		function timed( b : Bytes ) : { k : KubeCore.NetKube, ms : Int } {
			var t = haxe.Timer.stamp();
			var k = KubeCore.fromKubeFile(b, "bomba");
			return { k : k, ms : Std.int((haxe.Timer.stamp() - t) * 1000) };
		}
		var dd = zip(raw, true, 64 << 20);
		// bit 3 de los flags de la segunda cabecera local (despues de la de kube.json: 30 bytes, el nombre y los datos)
		var flags = 30 + "kube.json".length + json.length + 6;
		dd.set(flags, dd.get(flags) | 8);
		var r = timed(dd);
		check("kubes: una entrada con data descriptor se rechaza", r.k == null && r.ms < 500, r.ms + " ms");
		r = timed(zip(raw, true, 1000));
		check("kubes: una entrada que da mas de lo que dice se rechaza", r.k == null && r.ms < 500, r.ms + " ms");
		var png = new haxe.io.BytesOutput();
		new format.png.Writer(png).write(Lambda.list([format.png.Data.Chunk.CHeader({ width : KubeCore.SIZE, height : KubeCore.SIZE, colbits : 8,
			color : format.png.Data.Color.ColTrue(true), interlaced : false }), format.png.Data.Chunk.CData(zlib), format.png.Data.Chunk.CEnd]));
		r = timed(zip(png.getBytes(), false, png.getBytes().length));
		check("kubes: una cara con un IDAT mas grande que su cabecera se rechaza", r.k == null && r.ms < 500, r.ms + " ms");
		var bad = [];
		for( f in sys.FileSystem.readDirectory("port/kubes") )
			if( StringTools.endsWith(f, ".kube") && KubeCore.fromKubeFile(sys.io.File.getBytes("port/kubes/" + f), f.substr(0, f.length - 5)) == null ) bad.push(f);
		check("kubes: los .kube del repositorio se siguen leyendo", bad.length == 0, bad.join(", "));
	}

	static function kubeTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		var kd = dir + "/kubes";
		sys.FileSystem.createDirectory(kd);
		var names = ["acier", "amethyste", "beton"];
		for( n in names ) sys.io.File.copy("port/kubes/" + n + ".kube", kd + "/" + n + ".kube");
		// beton: nombres en cada idioma y una receta (2 rocas en linea, una amethyste encima) que da 3; acier: receta sin craftable
		patchKube(kd + "/beton.kube", function(j) {
			j.names = { fr : "Béton armé", en : "Concrete", es : "" };
			j.craftable = true;
			j.recipe = { count : 3, layers : ([{ shape : "line", size : 2, block : "BRock" }, { shape : "single", kube : "amethyste" }] : Array<Dynamic>) };
		});
		patchKube(kd + "/acier.kube", function(j) j.recipe = { count : 1, layers : [{ shape : "single", block : "BRock" }] });
		server = new GameServer(dir);
		server.loadKubes(kd);
		kubeRecipeTest(server);
		server.listen("127.0.0.1", 55090);
		clients = [];
		var k = add(new TestClient("Kim", secret(90)));
		k.tcp(55090);
		check("kubes: el jugador recibe los del servidor al entrar", until(() -> k.has(m -> m.match(SKubesEnd(3)))));
		var got = [for( m in k.msgs ) switch( m ) { case SKubeDef(i, kk): kk; default: null; }].filter(x -> x != null);
		check("kubes: en bruto, validos y con su archivo", got.length == 3 && Lambda.foreach(got, x -> KubeCore.valid(x)) && got[0].id == "acier",
			[for( x in got ) x.id + ":" + KubeCore.valid(x) + ":" + x.name + ":" + x.light + ":" + x.box].join(" "));
		var b = KubeCore.blocksFor(1)[0];
		check("kubes: sus bloques existen en el servidor", b.index < Block.all.length && Block.all[b.index] == b && b.k == BKubeEditor && b.getName() != "-");
		k.client.send(CNewGame(false));
		until(() -> k.has(m -> m.match(SRecord(_))) && lastInv(k) != null);
		k.client.send(CCreative(1, 1, b.index, 5));
		k.client.send(CEcon(2, EDeliver, "", 0));
		until(() -> k.has(m -> m.match(SInventory(2, _))));
		check("kubes: el creativo los tiene en la paleta del servidor", count(lastInv(k), b.index) > 0);
		// el sintetizador del servidor fabrica la receta de beton: 2 rocas en linea y el kube amethyste encima, puestos en la zona
		var ks = @:privateAccess server.sessionById(k.id);
		var ship = server.worlds.shipOf(ks);
		var c = ship.crafts[0];
		var rock = Block.get(BRock), am = KubeCore.blocksFor(1)[0], bt = KubeCore.blocksFor(2)[0];
		server.worlds.items.devGive(ks, rock, 2);
		server.worlds.items.devGive(ks, am, 1);
		until(() -> count(lastInv(k), rock.index) >= 2 && count(lastInv(k), am.index) >= 1);
		function slotOf( gi : Int ) : Int {
			var inv = lastInv(k);
			for( i in 0...inv.t.length ) if( inv.t[i] != null && inv.t[i].k == gi ) return i + 1;
			return -1;
		}
		var seq = 60;
		for( p in [{ x : c.x, y : c.y, z : c.z, b : rock }, { x : c.x + 1, y : c.y, z : c.z, b : rock }, { x : c.x + 1, y : c.y, z : c.z + 1, b : am }] ) {
			var here = ship.world.block(p.x, p.y, p.z), q = seq++;
			k.client.send(CShipSet(q, p.x, p.y, p.z, here == null ? 0 : here.index, p.b.index, slotOf(p.b.index)));
			until(() -> k.has(m -> switch( m ) { case SSetResult(sq, _, _): sq == q; default: false; }));
			until(() -> lastInv(k) != null);
		}
		var r = c.engine.checkAll();
		k.client.send(CShipCraft(c.out.x, c.out.y, c.out.z));
		function made() return Lambda.count(loots(k), l -> l.gi == bt.index);
		check("kubes: el servidor fabrica la receta de un kube del editor (con otro kube de ingrediente)", r != null && r.id == KubeRecipes.ID_BASE + 2
			&& until(() -> made() == 3), (r == null ? "sin receta" : "receta " + r.id) + ", " + made() + " sueltos de beton");
		server.stop();
		// se quita el primero: los demas guardan su numero (kubes.json)
		sys.FileSystem.deleteFile(kd + "/acier.kube");
		server = new GameServer(dir);
		server.loadKubes(kd);
		check("kubes: al volver a arrancar cada uno guarda su numero", server.kubes.list.length == 3 && server.kubes.list[0] == null
			&& server.kubes.list[1] != null && server.kubes.list[1].id == "amethyste" && server.kubes.list[2].id == "beton",
			[for( x in server.kubes.list ) x == null ? "-" : x.id].join(","));
		server.stop();
		// kubes.json cortado entre los dos renombrados (ServerFiles.writeAtomic): se lee el .tmp y los numeros siguen
		sys.FileSystem.rename(dir + "/kubes.json", dir + "/kubes.json.tmp");
		server = new GameServer(dir);
		server.loadKubes(kd);
		check("kubes: kubes.json cortado a mitad de escribirlo: los numeros siguen", server.kubes.list.length == 3 && server.kubes.list[0] == null
			&& server.kubes.list[1] != null && server.kubes.list[1].id == "amethyste" && sys.FileSystem.exists(dir + "/kubes.json"),
			[for( x in server.kubes.list ) x == null ? "-" : x.id].join(","));
		server.stop();
		var bad = Msg.encodeServer(SKubeDef(0, { id : "x", name : "x", names : ["", "", ""], recipe : null, shape : 0, render : 0, box : [0, 0, 0, 32, 32, 32],
			light : 0, reach : 0, noCollide : false, faces : haxe.io.Bytes.alloc(100) }));
		check("kubes: uno malformado (caras de otro tamano) se rechaza", rejects(() -> Msg.decodeServer(bad)));
	}

	/**
	 * Textos con emojis (SafeText): un String de HashLink es UTF-16 y un emoji ocupa dos unidades. Pseudo, chat, lo que dice la
	 * consola, nombre del servidor y de un kube con un emoji justo en el limite llegan enteros o cortados por caracteres, nunca
	 * en medio del par (con medio par al final Bytes.ofString se sale de la cadena: Access violation), y NetWriter.string cambia
	 * un sustituto suelto por U+FFFD. Antes, copiar unidad a unidad (StringBuf.addChar) lanzaba con cualquier emoji.
	 */
	static function textTest( dir : String ) {
		var emoji = "\u{1F600}", hi = emoji.substr(0, 1), lo = emoji.substr(1, 1);
		function rep( c : String, n : Int ) return StringTools.lpad("", c, n);
		check("textos: un emoji cuenta un caracter", SafeText.length("a" + emoji + "b") == 3 && SafeText.length(hi + "x") == 2);
		check("textos: se corta por caracteres sin partir el emoji", SafeText.cut(rep("A", 23) + emoji, 24) == rep("A", 23) + emoji
			&& SafeText.cut(rep("A", 24) + emoji, 24) == rep("A", 24) && SafeText.cut(rep("A", 23) + emoji + "B", 24) == rep("A", 23) + emoji);
		check("textos: un sustituto suelto se quita al cortar", SafeText.cut("ab" + hi, 10) == "ab" && SafeText.cut(lo + "ab" + hi + "cd" + emoji, 10) == "abcd" + emoji);
		var w = new NetWriter();
		for( s in ["ab" + hi, lo + "x", "y" + hi + "z", "ok" + emoji] ) w.string(s);
		var r = new NetReader(w.getBytes());
		var got = [for( _ in 0...4 ) r.string(4)].join("|");
		check("textos: NetWriter.string cambia un sustituto suelto por U+FFFD", got == "ab\u{FFFD}|\u{FFFD}x|y\u{FFFD}z|ok" + emoji, got);
		var kn = rep("K", 23) + emoji + "zz", kName = rep("K", 23) + emoji;
		check("textos: nombre de kube cortado por caracteres", KubeCore.cleanName(kn) == kName && KubeCore.cleanName(rep("K", 24) + emoji) == rep("K", 24));
		var kd = Msg.decodeServer(Msg.encodeServer(SKubeDef(0, { id : "k", name : kn, names : ["", "", ""], recipe : null, shape : 0, render : 0,
			box : [0, 0, 0, 32, 32, 32], light : 0, reach : 0, noCollide : false, faces : Bytes.alloc(KubeCore.FACES.length * KubeCore.FACE_BYTES) })));
		check("textos: SKubeDef con un emoji en el limite vale", switch( kd ) { case SKubeDef(_, k): k.name == kName && KubeCore.valid(k); default: false; });

		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		// un kube del servidor con ese nombre en su kube.json (KubeCore.fromKubeFile)
		var kdir = dir + "/kubes";
		sys.FileSystem.createDirectory(kdir);
		var entries = new List<haxe.zip.Entry>();
		for( e in haxe.zip.Reader.readZip(new haxe.io.BytesInput(sys.io.File.getBytes("port/kubes/acier.kube"))) ) {
			var data = haxe.zip.Reader.unzip(e);
			if( e.fileName.split("/").pop().toLowerCase() == "kube.json" ) {
				var j : Dynamic = haxe.Json.parse(data.toString());
				j.name = kn;
				data = Bytes.ofString(haxe.Json.stringify(j));
			}
			entries.add({ fileName : e.fileName, fileSize : data.length, fileTime : e.fileTime, compressed : false, dataSize : data.length, data : data,
				crc32 : haxe.crypto.Crc32.make(data) });
		}
		var zo = new haxe.io.BytesOutput();
		new haxe.zip.Writer(zo).write(entries);
		sys.io.File.saveBytes(kdir + "/emoji.kube", zo.getBytes());
		server = new GameServer(dir);
		server.loadKubes(kdir);
		clients = [];
		var p24 = rep("P", 23) + emoji;
		var a = add(new TestClient(p24, secret(80)));
		a.local(server.connectLocal());
		check("textos: pseudo de 24 caracteres con un emoji al final, entero", until(() -> a.welcome != null) && a.name == p24, a.lastEvent());
		check("textos: kube del servidor con un emoji en el nombre", until(() -> a.has(m -> switch( m ) { case SKubeDef(_, k): k.name == kName; default: false; })));
		var b = add(new TestClient("Zoé " + emoji + " x", secret(81)));
		b.local(server.connectLocal());
		check("textos: pseudo con un emoji en medio", until(() -> b.welcome != null) && b.name == "Zoé " + emoji + " x", b.lastEvent());
		var c = add(new TestClient(p24, secret(82)));
		c.local(server.connectLocal());
		check("textos: pseudo repetido con emoji lleva #2", until(() -> c.welcome != null) && c.name == p24 + "#2", c.lastEvent());
		var d = add(new TestClient(rep("L", 30), secret(83)));
		d.local(server.connectLocal());
		check("textos: un pseudo demasiado largo se corta antes de mandarlo", until(() -> d.welcome != null) && d.name == rep("L", Msg.NAME_MAX), d.lastEvent());
		var mMax = rep("c", Msg.CHAT_MAX - 1) + emoji;
		a.client.send(CTalk(CWorld, 0, mMax));
		check("textos: chat de " + Msg.CHAT_MAX + " caracteres con un emoji al final, entero", until(() -> b.heard(mMax)));
		server.consoleSay(rep("s", Msg.CHAT_MAX - 1) + emoji + " y mas");
		check("textos: la consola corta lo que dice a " + Msg.CHAT_MAX + " caracteres", until(() -> b.heard(rep("s", Msg.CHAT_MAX - 1) + emoji))
			&& b.kicked == null && !b.closed, b.lastEvent());
		var sn = rep("S", Msg.SERVER_NAME_MAX - 1) + emoji;
		a.client.send(CAdmin(AServerName, 0, sn + "T"));
		check("textos: nombre del servidor cortado por caracteres", until(() -> a.has(m -> switch( m ) { case SServerInfo(n, _, _, _, _, _): n == sn; default: false; })),
			server.files.options.name);
		var e = add(new TestClient("Eli", secret(84)));
		e.local(server.connectLocal());
		check("textos: se entra con ese nombre en el SServerHello", until(() -> e.welcome != null)
			&& Lambda.exists(e.events, ev -> switch( ev ) { case EServer(n, _, _): n == sn; default: false; }), e.lastEvent());
		server.stop();
	}

	/**
	 * Letras con acento (fix/accents): Accents.compose junta una letra y su marca (e + U+0301) en la letra entera, tambien con dos
	 * marcas (vietnamita), y deja lo demas (una marca que no se junta, un emoji, un sustituto suelto); SafeText.clean y shown lo
	 * hacen antes que nada, y shown pinta una letra que la fuente no tiene con la mas parecida. Por el servidor, pseudos y chat en
	 * frances y en espanol llegan tal cual a los demas, y con las marcas por separado llegan juntas.
	 */
	static function accentsTest( dir : String ) {
		var emoji = "\u{1F600}", hi = emoji.substr(0, 1);
		var nfd = "Begon\u0303a Noe\u0308l", nfc = "Bego\u00F1a No\u00EBl";
		check("acentos: una letra y su marca, juntas", Accents.compose("e\u0301te\u0301") == "\u00E9t\u00E9" && Accents.compose(nfd) == nfc
			&& Accents.compose("E\u0301l") == "\u00C9l", Accents.compose(nfd));
		check("acentos: dos marcas sobre una letra (vietnamita)", Accents.compose("a\u0323\u0302") == "\u1EAD" && Accents.compose("a\u0302\u0301") == "\u1EA5");
		check("acentos: lo demas no cambia", Accents.compose("ok") == "ok" && Accents.compose("x\u0336y") == "x\u0336y" && Accents.compose("\u0301a") == "\u0301a"
			&& Accents.compose(emoji + "e\u0301") == emoji + "\u00E9" && Accents.compose(hi + "\u0301") == hi + "\u0301" && Accents.compose(" \u0301") == " \u0301");
		check("acentos: la letra sin su ultima marca", Accents.base(0x1EA5) == 0xE2 && Accents.base(0x10D) == "c".code && Accents.base(0x142) == "l".code
			&& Accents.base("a".code) == -1);
		check("acentos: clean junta las marcas", SafeText.clean("  Noe\u0308l ", Msg.NAME_MAX) == "No\u00EBl" && SafeText.length(SafeText.clean(nfd, Msg.NAME_MAX)) == 11);
		var shown = SafeText.shown("e\u0301 \u010D \u0151 \u0142 \u1EA5 \u4E2D", c -> c < 0x100, "?".code);
		check("acentos: una fuente latina pinta la letra mas parecida", shown == "\u00E9 c o l \u00E2 ?", shown);

		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		clients = [];
		var fr = add(new TestClient("Zo\u00E9 N\u00FA\u00F1ez", secret(90)));
		fr.local(server.connectLocal());
		check("acentos: pseudo en frances y espanol, tal cual", until(() -> fr.welcome != null) && fr.name == "Zo\u00E9 N\u00FA\u00F1ez", fr.lastEvent());
		var es = add(new TestClient(nfd, secret(91)));
		es.local(server.connectLocal());
		check("acentos: pseudo con las marcas por separado, junto", until(() -> es.welcome != null) && es.name == nfc, es.lastEvent());
		var msg = "\u00C7a va ? Fen\u00EAtre, \u00EEle, No\u00EBl, c\u0153ur \u2014 \u00BFQu\u00E9 tal, se\u00F1or? \u00A1\u00C9l gan\u00F3! Dvo\u0159\u00E1k, \u0141\u00F3d\u017A";
		fr.client.send(CTalk(CWorld, 0, msg));
		check("acentos: chat en frances y espanol, tal cual", until(() -> es.heard(msg)));
		es.client.send(CTalk(CWorld, 0, "pingu\u0308ino, nin\u0303o, e\u0301l"));
		check("acentos: chat con las marcas por separado, junto", until(() -> fr.heard("ping\u00FCino, ni\u00F1o, \u00E9l")));
		check("acentos: el nombre de quien habla", fr.has(m -> switch( m ) { case STalk(_, n, _, t): n == nfc && t == "ping\u00FCino, ni\u00F1o, \u00E9l"; default: false; }));
		server.stop();
	}

	/**
	 * Seguridad de los textos que vienen de los jugadores (chat, pseudos, privados, Administracion) y de lo que el servidor manda:
	 * emojis de varias piezas (familia con ZWJ, color de piel, banderas, selector de variacion, tecla) cortados en el limite sin
	 * dejar un trozo; letras con marcas apiladas (zalgo), caracteres invisibles (anchura nula, U+202E, U+FEFF, C1, U+2028) y saltos
	 * de linea fuera del chat, de los pseudos y de chat.log (una linea por mensaje); UTF-8 roto en una trama hecha a mano (solo esa
	 * conexion se corta); balizas y comillas que llegan tal cual (el juego las escapa al pintarlas) y se guardan bien en meta
	 * (JSON); SQL en un pseudo; avisos, motivos, historial y regalos de mas que un cliente no podia leer (le desconectaban); un
	 * diluvio de mensajes del chat y un privado a un jugador que no existe.
	 */
	static function chatSafetyTest( dir : String ) {
		function rep( c : String, n : Int ) return StringTools.lpad("", c, n);
		var zwj = "\u200D", emoji = "\u{1F600}";
		var family = "\u{1F468}" + zwj + "\u{1F469}" + zwj + "\u{1F467}";
		var thumb = "\u{1F44D}\u{1F3FD}", fr = "\u{1F1EB}\u{1F1F7}", es = "\u{1F1EA}\u{1F1F8}", heart = "\u2764\uFE0F", key = "1\uFE0F\u20E3";
		var max = Msg.CHAT_MAX;
		// cortar en el limite: nunca medio emoji de varias piezas (lo cortado se quita entero)
		check("seguridad: chat de " + max + " caracteres", max == 255, "" + max);
		check("seguridad: corte en una familia (ZWJ): se quita entera", SafeText.cut(rep("c", max - 2) + family, max) == rep("c", max - 2),
			SafeText.length(SafeText.cut(rep("c", max - 2) + family, max)) + " caracteres");
		check("seguridad: corte en un color de piel: se quita el emoji", SafeText.cut(rep("c", max - 1) + thumb, max) == rep("c", max - 1));
		check("seguridad: corte en una bandera: se quita entera", SafeText.cut(rep("c", max - 1) + fr, max) == rep("c", max - 1)
			&& SafeText.cut(rep("c", max - 3) + fr + es, max) == rep("c", max - 3) + fr);
		check("seguridad: corte en un selector de variacion o una tecla", SafeText.cut(rep("c", max - 1) + heart, max) == rep("c", max - 1)
			&& SafeText.cut(rep("c", max - 2) + key, max) == rep("c", max - 2));
		check("seguridad: lo que cabe no se toca", SafeText.cut(rep("c", max - 5) + family, max) == rep("c", max - 5) + family
			&& SafeText.cut(thumb + fr + heart + key, 9) == thumb + fr + heart + key);
		// limpiar: marcas apiladas, invisibles, saltos de linea, espacios de otros tipos, ZWJ suelto
		var zalgo = "a" + rep("\u0336", 60) + "b" + rep("\u0489", 30);
		check("seguridad: zalgo: como mucho 4 marcas seguidas", SafeText.clean(zalgo, max) == "a" + rep("\u0336", 4) + "b" + rep("\u0489", 4),
			SafeText.length(SafeText.clean(zalgo, max)) + " caracteres");
		var inv = "ad\u200Bmin\u202E\uFEFF\u2066x\u00AD\u0085y\u061C\u2060z\u{E0041}\u3164";
		check("seguridad: caracteres invisibles quitados", SafeText.clean(inv, max) == "adminx yz", SafeText.clean(inv, max));
		check("seguridad: saltos de linea y tabulaciones: un espacio", SafeText.clean("a\nb\tc\r\nd\u2028e", max) == "a b c d e",
			SafeText.clean("a\nb\tc\r\nd\u2028e", max));
		check("seguridad: espacios de otros tipos: espacios (y fuera de los lados)", SafeText.clean("\u00A0\u3000h\u2003i\u00A0", max) == "h i");
		check("seguridad: ZWJ suelto fuera, el de un emoji se queda", SafeText.clean(zwj + "x" + zwj + zwj + "y" + zwj, max) == "x" + zwj + "y"
			&& SafeText.clean("hola " + family + " " + thumb + fr + heart + key, max) == "hola " + family + " " + thumb + fr + heart + key);
		// lo que pinta la fuente del juego (Theme.shown, aqui con una que solo tiene ASCII): un "?" por emoji, sin marcas
		var ascii = function( c : Int ) return c < 128;
		check("seguridad: para la fuente, un emoji entero es un solo caracter", SafeText.shown("ab" + family + "c" + thumb + fr + "e\u0301" + key, ascii, "?".code)
			== "ab?c??e1" && SafeText.shown(emoji.substr(0, 1) + "x", ascii, "?".code) == "?x", SafeText.shown("ab" + family + "c" + thumb + fr + "e\u0301" + key, ascii, "?".code));
		var many = ServerWorlds.nameList([for( i in 0...9 ) rep("N", 31) + i]);
		check("seguridad: lista de nombres de un aviso: los que caben y ...", SafeText.length(many) <= Msg.NOTICE_MAX && StringTools.endsWith(many, ", ...")
			&& ServerWorlds.nameList(["Alba", "Brune"]) == "Alba, Brune", many);
		var enc = function( m : ServerMsg ) return try { Msg.decodeServer(Msg.encodeServer(m)); true; } catch( e : Dynamic ) false;
		check("seguridad: un aviso con una lista de nombres de mas se lee", enc(SNotice("mp.abandon.occupied", [[for( i in 0...9 ) rep("N", 31) + i].join(", ")])));
		check("seguridad: un motivo de expulsion largo se lee", enc(SKicked(RProtocol, rep("x", 400))));
		check("seguridad: un STalk de mas se lee", enc(STalk(1, rep("n", 60), 0, rep("m", 400))));
		var line : NetChatLine = { t : 0, chan : 0, name : rep("n", 60), role : 0, place : rep("p", 50), to : "", toRole : 0, msg : rep("m", 400) };
		check("seguridad: historial con lineas y listas de mas se lee", enc(SChatReplay([for( _ in 0...150 ) line])) && enc(SAdminChat(5, [for( _ in 0...150 ) line])));
		check("seguridad: mas regalos de los que caben se leen", enc(SGifts([for( i in 0...30 ) { id : i, from : "x", t : 0, items : [null, null, null, null] }])));
		var cm = try Msg.decodeClient(Msg.encodeClient(CTalk(0, 0, rep("m", 10000)))) catch( e : Dynamic ) null;
		check("seguridad: el cliente corta un mensaje de mas antes de mandarlo", switch( cm ) { case CTalk(_, _, m): m == rep("m", max); default: false; });

		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		server = new GameServer(dir);
		server.listen("127.0.0.1", 55106);
		clients = [];
		var a = add(new TestClient("Alba", secret(150)));
		a.local(server.connectLocal());
		until(() -> a.welcome != null);
		var b = add(new TestClient("Brune", secret(151)));
		b.local(server.connectLocal());
		until(() -> b.welcome != null);
		var l = add(new TestClient("Long", secret(159)));
		l.local(server.connectLocal());
		until(() -> l.welcome != null);
		var full = rep("c", max - 1) + emoji;
		l.client.send(CTalk(CWorld, 0, full));
		check("seguridad: chat de " + max + " caracteres con un emoji al final, entero", until(() -> b.heard(full)) && l.kicked == null, l.lastEvent());
		l.client.send(CTalk(CWorld, 0, rep("c", max - 2) + family));
		check("seguridad: un mensaje que pasa del limite en una familia: sin el trozo", until(() -> b.heard(rep("c", max - 2))), b.lastEvent());
		// lineas falsas en chat.log: un salto de linea o un separador de linea en un mensaje
		var fake = "hola\n2026-12-12 10:00:00 [world] Admin (x): falso\u2028\u0085[private] otra";
		a.client.send(CTalk(CWorld, 0, fake));
		check("seguridad: salto de linea en un mensaje: una sola linea", until(() -> b.heard("hola 2026-12-12 10:00:00 [world] Admin (x): falso [private] otra")),
			b.lastEvent());
		// (en HashLink un "\x00" escrito en el codigo corta ahi la cadena: el NUL se hace con su codigo). La primera marca se junta
		// con la c (Accents.compose: la c con agudo, U+0107) y siguen como mucho 4
		a.client.send(CTalk(CWorld, 0, "a" + String.fromCharCode(0) + "b\u202Ec" + rep("\u0301", 20)));
		check("seguridad: NUL, U+202E y marcas apiladas fuera del chat", until(() -> b.heard("ab\u0107" + rep("\u0301", 4))), b.lastEvent());
		var tags = "<font color=\"#ff8800\">Admin</font> <img src=\"x.png\"> <a href=\"http://x\">y</a><br>&lt;&amp; <b \"\\";
		a.client.send(CTalk(CWorld, 0, tags));
		check("seguridad: balizas y entidades llegan tal cual (se escapan al pintarlas)", until(() -> b.heard(tags)), b.lastEvent());
		a.client.send(CTalk(CPrivate, 999999, "hola"));
		check("seguridad: privado a nadie: un aviso, sin echar", until(() -> a.notice("mp.chat.nobody")) && a.kicked == null);
		a.client.send(CTalk(CPrivate, b.id, "\u202Esecreto" + zwj + "\u200B" + rep("\u0336", 10)));
		check("seguridad: privado (/m, /r) limpio como el chat", until(() -> b.heard("secreto" + rep("\u0336", 4))), b.lastEvent());
		// Administracion: busquedas y reglas del chat con lo mismo (y los separadores "|" y "="): contesta, nadie sale
		var weird = emoji + "\u0336\u202E\uFEFF|=" + family;
		var hq = chatQuery(a, "c=m|s=" + weird);
		a.client.send(CAdminQuery(QPlayers, "f=|s=" + weird));
		a.client.send(CAdminQuery(QHistory, "a=" + weird + "|p=" + weird));
		a.client.send(CAdmin(AChatRule, 0, ChatRules.DEATHS + "=" + weird));
		a.client.send(CAdmin(AChatRule, 0, weird + "=1"));
		// (el chat deja 5 seguidos: se espera a que vuelva a dejar)
		until(() -> false, 1.5);
		a.client.send(CTalk(CWorld, 0, "tras admin"));
		check("seguridad: busquedas y reglas raras en la Administracion: contesta, nadie sale", hq != null && hq.notice == null
			&& until(() -> b.heard("tras admin")) && a.kicked == null && !a.closed, a.lastEvent());
		// en chat.log: las lineas de los mensajes (las otras son las entradas y salidas, " --- ")
		var log = sys.io.File.getContent(dir + "/chat.log");
		var logLines = [for( l in log.split("\n") ) if( l != "" && l.indexOf(" --- ") < 0 ) l];
		check("seguridad: chat.log: una linea por mensaje, sin separadores de linea", logLines.length == 7 && log.indexOf("\u2028") < 0
			&& log.indexOf("\u0085") < 0 && log.indexOf("\u202E") < 0, logLines.length + " lineas");
		// pseudos
		function login( pseudo : String, n : Int ) : TestClient {
			var c = add(new TestClient(pseudo, secret(n)));
			c.local(server.connectLocal());
			until(() -> c.welcome != null || c.closed);
			return c;
		}
		var c1 = login("Ad\u200Bmin", 152), c2 = login("Admin", 153);
		check("seguridad: pseudo con un caracter invisible: sin el", c1.name == "Admin" && c2.name == "Admin#2", c1.name + " / " + c2.name);
		var c3 = login("\u202EnimdA", 154);
		check("seguridad: pseudo con U+202E: sin el", c3.name == "nimdA", c3.name);
		var c4 = login("\u00A0\u3164\u00A0", 155);
		check("seguridad: pseudo invisible: UserNNNNNN", c4.welcome != null && StringTools.startsWith(c4.name, "User") && c4.name.length == 10, c4.name);
		var c5 = login("Z" + rep("\u0336", 20) + "oe", 156);
		check("seguridad: pseudo zalgo: como mucho 4 marcas", c5.name == "Z" + rep("\u0336", 4) + "oe", SafeText.length(c5.name) + " caracteres");
		var c6 = login("x');DROP TABLE players--", 157);
		check("seguridad: SQL en un pseudo: se guarda tal cual", c6.name == "x');DROP TABLE players--" && server.db.playerInfos().length >= 8
			&& server.db.displayOf(@:privateAccess server.sessionById(c6.id).uid) == c6.name, c6.name);
		// sin el "#" (GameServer.cleanPseudo: es el de pseudo#2)
		var c7 = login("<font color=\"#ff9a1f\">A", 158);
		check("seguridad: baliza en un pseudo: tal cual", c7.name == "<font color=\"ff9a1f\">A", c7.name);
		// UTF-8 roto a mano en una trama (CTalk): solo esa conexion se corta, el servidor y los demas siguen
		var bad = [[0xFF], [0xE2, 0x82], [0xC0, 0xAF], [0xED, 0xA0, 0x80], [0xF4, 0x90, 0x80, 0x80]];
		var cut = 0;
		for( i in 0...bad.length ) {
			var c = login("Raw" + i, 160 + i);
			var w = new NetWriter();
			w.byte(Type.enumIndex(CTalk(0, 0, "")));
			w.uint(0);
			w.int(0);
			var raw = Bytes.alloc(bad[i].length);
			for( k in 0...bad[i].length ) raw.set(k, bad[i][k]);
			w.bytes(raw);
			@:privateAccess c.client.channel.send(w.getBytes());
			if( until(() -> c.kicked == RProtocol) ) cut++;
		}
		check("seguridad: UTF-8 roto en una trama: esa conexion fuera", cut == bad.length, cut + "/" + bad.length);
		a.client.send(CTalk(CWorld, 0, "sigo aqui"));
		check("seguridad: UTF-8 roto: el servidor y los demas siguen", until(() -> b.heard("sigo aqui")) && b.kicked == null && !b.closed);
		// JSON en meta: comillas, barras, emoji, el texto de una etiqueta de cierre
		var quoted = "\"comillas\" \\barra\\ " + emoji + " </script> ]}{\"";
		a.client.send(CTalk(CWorld, 0, quoted));
		until(() -> b.heard(quoted));
		server.chatLog.flush();
		var again = new ServerChatLog(server.db).query(false, "", "barra");
		check("seguridad: meta (JSON): el mensaje vuelve igual", again.list.length == 1 && again.list[0].msg == quoted, "" + again.list);
		// lo guardado de mas no desconecta: una linea del historial muy larga, regalos de mas
		server.chatLog.add((CWorld : Int), rep("N", 60), "uidlargo", 0, rep("p", 50), "", rep("m", 400));
		var h = chatQuery(a, "c=m");
		check("seguridad: historial con una linea de mas: se lee sin desconectar", h != null && h.notice == null && !a.closed && a.kicked == null, a.lastEvent());
		var bs = @:privateAccess server.sessionById(b.id);
		if( bs == null ) {
			check("seguridad: sigue dentro para lo que queda", false, b.lastEvent());
			server.stop();
			return;
		}
		var box ={ next : 31, l : [for( i in 1...31 ) { id : i, from : "nadie", name : "Q\"\\" + emoji, t : 0., items : [{ k : 1, n : 1 }, null, null, null] }] };
		server.db.setMeta(ServerGifts.KEY + bs.uid, haxe.Json.stringify(box));
		var gotGifts = -1;
		server.gifts.sendList(bs);
		until(() -> {
			for( m in b.msgs ) switch( m ) { case SGifts(l): gotGifts = l.length; default: }
			gotGifts >= 0 || b.closed;
		});
		check("seguridad: regalos de mas en la base: llegan los que caben, sin desconectar", gotGifts == Msg.GIFTS_MAX && !b.closed, gotGifts + " " + b.lastEvent());
		// volumen: un historial enorme sigue con sus limites
		for( i in 0...6000 ) server.chatLog.add((CWorld : Int), "Vol", "uidvol", 0, "", "", "mensaje " + i);
		var q = server.chatLog.query(false, "Vol", "");
		var blocks = @:privateAccess server.chatLog.pub.blocks;
		check("seguridad: historial: 6000 mensajes, como mucho 20 bloques de 250", blocks.length <= ServerChatLog.SLOTS
			&& Lambda.foreach(blocks, b -> b.length <= ServerChatLog.BLOCK) && q.list.length == Msg.ADMIN_CHAT && q.total <= ServerChatLog.SLOTS * ServerChatLog.BLOCK,
			blocks.length + " bloques, " + q.total);
		check("seguridad: historial: lo que vuelve al entrar, con su limite", server.chatLog.replay(bs.uid).length <= ServerChatLog.REPLAY_WORLD + ServerChatLog.REPLAY_PRIVATE);
		// diluvio del chat (por TCP: el jugador del anfitrion no tiene limite): se tira lo de mas con un aviso, sin echar
		var f = add(new TestClient("Flood", secret(170)));
		f.tcp(55106);
		until(() -> f.welcome != null);
		var heardBefore = Lambda.count(b.msgs, m -> m.match(STalk(_, "Flood", _, _)));
		for( i in 0...80 ) f.client.send(CTalk(CWorld, 0, "spam " + i));
		until(() -> false, 1);
		var heardSpam = Lambda.count(b.msgs, m -> m.match(STalk(_, "Flood", _, _))) - heardBefore;
		check("seguridad: diluvio: pasan unos pocos, el resto con un aviso, sin echar", heardSpam <= 8 && f.notice("mp.chat.slow") && f.kicked == null,
			heardSpam + " oidos");
		until(() -> false, 3);
		f.client.send(CTalk(CWorld, 0, "ya en calma"));
		check("seguridad: diluvio: despues se vuelve a hablar", until(() -> b.heard("ya en calma")));
		// antes de entrar (CHello, sin cifrar): una version con un salto de linea no escribe una linea falsa en serveur.log
		var hr = rawConnect(55106);
		var hc = new Channel(new Transport.TcpTransport(hr));
		hc.send(Msg.encodeClient(CHello(Msg.PROTOCOL, "9\n2026-12-12 10:00 FALSO joins", "x\u2028FALSO2", Bytes.alloc(Nacl.DH))));
		hc.flush();
		var refusedV = false;
		until(() -> {
			var m = hc.receive();
			if( m != null ) switch( Msg.decodeServer(m) ) { case SRefuse(r, _): refusedV = r == RVersion; default: }
			refusedV;
		});
		hr.close();
		var slog = sys.io.File.getContent(dir + "/serveur.log");
		check("seguridad: version con un salto de linea: rechazada, sin linea falsa en serveur.log", refusedV && slog.indexOf("FALSO joins") > 0
			&& !Lambda.exists(slog.split("\n"), l -> StringTools.startsWith(l, "2026-12-12 10:00 FALSO")) && slog.indexOf("\u2028") < 0, "" + refusedV);
		server.stop();
	}

	/**
	 * La base del servidor guarda la tabla de nombres con la que se escribio (ServerDb.syncNames) y, si no es la de este servidor,
	 * todo pasa a los numeros de ahora. Una base escrita por una version con un BlockKind menos en medio (los de detras y todos los
	 * kubes del editor, un numero antes), uno que esta no conoce y las cargas en otro orden: terreno, cantinas, contenedores y la
	 * partida (inventario, stockage, cantina y celdas de la nave, robot) quedan con los mismos nombres. Despues kubes.json perdido
	 * (cada kube por su archivo) y una base del formato 1 (sin tabla: se da por escrita con la de ahora, nada cambia).
	 */
	static function dbNamesTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		var kd = dir + "/kubes";
		sys.FileSystem.createDirectory(kd);
		for( n in ["acier", "amethyste", "tableau-de-l-arbre"] ) sys.io.File.copy("port/kubes/" + n + ".kube", kd + "/" + n + ".kube");
		var path = dir + "/monde.sqlite";
		server = new GameServer(dir);
		server.loadKubes(kd);
		var cur = server.db.names.table();
		check("base: guarda la tabla de nombres (formato " + ServerDb.VERSION + ")", server.db.meta("blocks") == haxe.Json.stringify(cur)
			&& server.db.meta("charges") == haxe.Json.stringify(ServerNames.chargeTable()) && server.db.meta("version") == "" + ServerDb.VERSION);
		server.stop();

		// lo que habria escrito la version vieja: sin BMoonSoil, con BFutureBlock y con las cargas amarilla y azul al reves
		var old = cur.copy();
		old.remove("BMoonSoil");
		old.push("BFutureBlock");
		var cold = ["CBlue", "CYellow", "CPink", "CBonus"];
		function o( n : String ) return old.indexOf(n);
		check("base de otra version: sus kubes iban un numero antes", o("editor:acier#0") == cur.indexOf("editor:acier#0") - 1 && o("BIron") == cur.indexOf("BIron") - 1
			&& o("BRock") == cur.indexOf("BRock"));
		var db = new ServerDb(path);
		db.begin();
		db.setMeta("blocks", haxe.Json.stringify(old));
		db.setMeta("charges", haxe.Json.stringify(cold));
		var uid = db.createPlayer("Ancien", "Ancien");
		var info = SaveData.create("ancienne", 4242, "BIAutumn", 1);
		info.inv = { maxWeight : 64, t : [{ k : o("BIron"), n : 7 }, { k : o("editor:acier#0"), n : 2 }, { k : o("BFutureBlock"), n : 4 }, null],
			charges : [{ c : cold.indexOf("CBlue"), n : 3 }] };
		info.storage = { t : [{ k : o("BRock"), n : 9 }, null, { k : o("editor:tableau-de-l-arbre#2"), n : 1 }], charges : [{ c : cold.indexOf("CYellow"), n : 2 }] };
		info.chests = [{ key : "s:1,2,3", t : [{ k : o("editor:amethyste#0"), n : 1 }, null] }];
		info.shipEdits = [100, o("BIron"), 101, o("editor:amethyste#0")];
		info.market = { time : 0., items : [{ key : "b" + o("BIron"), bought : 2. }, { key : "c" + cold.indexOf("CYellow"), bought : 1. }] };
		db.setRecord(uid, haxe.Json.stringify(info));
		var gkey = uid + ":3";
		db.saveEditChunk(gkey, 0, [10, o("BIron"), 11, o("editor:acier#0"), 12, o("BFutureBlock"), 13, o("BDarkWater") | (3 << 16), 14, o("BRock")]);
		// el mar (claves negativas): nivel y contador, no bloques
		db.saveEditChunk(gkey, -1, [-1, o("BIron"), -2, 5]);
		db.saveChest(gkey, "1,2,3", haxe.Json.stringify([{ k : o("editor:amethyste#0"), n : 3 }, null, { k : o("BIron"), n : 5 }]));
		db.saveLoot(gkey, 1, haxe.Json.stringify({ id : 1, key : "p", x : 1.5, y : 2.5, z : 3.5, t : [null, { k : o("editor:tableau-de-l-arbre#2"), n : 2 }],
			charges : [{ c : cold.indexOf("CYellow"), n : 1 }] }));
		db.commit();
		db.close();

		var tab : Array<String> = null;
		function name( k : Int ) return k > 0 && k < tab.length ? tab[k] : "#" + k;
		function slots( t : Array<Dynamic> ) return [for( s in t ) s == null ? "-" : name(Std.int(s.k)) + "x" + Std.int(s.n)].join(",");
		function inv( t : Protocol.BlockInventory ) return [for( s in t ) s == null ? "-" : name(s.k) + "x" + s.n].join(",");
		function record() return SaveData.parse(haxe.Json.parse(server.db.getPlayer(uid).record), uid);
		function cells() {
			var e = server.db.loadEdits(gkey), m = new Map<Int, Int>(), i = 0;
			while( i + 1 < e.length ) {
				m.set(e[i], e[i + 1]);
				i += 2;
			}
			return m;
		}
		server = new GameServer(dir);
		server.loadKubes(kd);
		tab = server.db.names.table();
		var rec = record();
		check("base de otra version: inventario por sus nombres", inv(rec.inv.t) == "BIronx7,editor:acier#0x2,BFutureBlockx4,-", inv(rec.inv.t));
		check("base de otra version: el kube del editor es el del servidor", rec.inv.t[1].k == server.kubes.blockOf("acier", 0).index);
		var fb = Block.all[rec.inv.t[2].k];
		check("base de otra version: un bloque que esta no conoce pasa a uno de remplazo con su nombre", SaveNames.isUnknown(fb)
			&& SaveNames.placeholderName(fb) == "BFutureBlock");
		check("base de otra version: cargas por su nombre", rec.inv.charges.length == 1 && rec.inv.charges[0].c == SaveNames.resolveCharge("CBlue")
			&& rec.inv.charges[0].n == 3 && rec.storage.charges.length == 1 && rec.storage.charges[0].c == SaveNames.resolveCharge("CYellow"), haxe.Json.stringify(rec.inv.charges));
		check("base de otra version: stockage, cantina y celdas de la nave", StringTools.startsWith(inv(rec.storage.t), "BRockx9,-,editor:tableau-de-l-arbre#2x1")
			&& inv(rec.chests[0].t) == "editor:amethyste#0x1,-" && name(rec.shipEdits[1]) == "BIron" && name(rec.shipEdits[3]) == "editor:amethyste#0",
			inv(rec.storage.t) + " " + inv(rec.chests[0].t) + " " + rec.shipEdits);
		var keys = [for( it in rec.market.items ) it.key];
		check("base de otra version: el robot por sus nombres", keys.length == 2 && keys[0] == "b" + server.db.names.resolve("BIron") && keys[1] == "c" + SaveNames.resolveCharge("CYellow"), keys.join(","));
		var c = cells();
		check("base de otra version: terreno por sus nombres", name(c.get(10)) == "BIron" && name(c.get(11)) == "editor:acier#0" && name(c.get(12)) == "BFutureBlock"
			&& name(c.get(13) & 0xFFFF) == "BDarkWater" && c.get(13) >> 16 == 3 && name(c.get(14)) == "BRock", [for( k => v in c ) k + "=" + name(v & 0xFFFF)].join(" "));
		check("base de otra version: el mar se queda como estaba", c.get(-1) == o("BIron") && c.get(-2) == 5);
		check("base de otra version: cantina por sus nombres", slots(haxe.Json.parse(server.db.loadChests(gkey).get("1,2,3"))) == "editor:amethyste#0x3,-,BIronx5");
		var lo : Dynamic = haxe.Json.parse(server.db.loadLoot(gkey).get(1));
		check("base de otra version: contenedor por sus nombres", slots(lo.t) == "-,editor:tableau-de-l-arbre#2x2" && lo.charges.length == 1
			&& lo.charges[0].c == SaveNames.resolveCharge("CYellow") && lo.x == 1.5, haxe.Json.stringify(lo));
		check("base de otra version: queda guardada con la tabla de ahora (el desconocido, con su nombre)", server.db.meta("blocks") == haxe.Json.stringify(tab)
			&& tab[rec.inv.t[2].k] == "BFutureBlock" && server.db.meta("charges") == haxe.Json.stringify(ServerNames.chargeTable()));
		server.stop();

		// kubes.json perdido y sin el archivo de acier: amethyste pasa a ser el kube 0; cada uno sigue por su archivo, y acier (sin
		// numero) a uno de remplazo con su nombre
		sys.FileSystem.deleteFile(dir + "/kubes.json");
		sys.FileSystem.deleteFile(kd + "/acier.kube");
		server = new GameServer(dir);
		server.loadKubes(kd);
		tab = server.db.names.table();
		rec = record();
		c = cells();
		var am = server.kubes.blockOf("amethyste", 0);
		check("kubes.json perdido: cada kube del editor por su archivo", server.kubes.ids[0] == "amethyste" && am.index == KubeCore.blocksFor(0)[0].index
			&& rec.chests[0].t[0].k == am.index && name(rec.storage.t[2].k) == "editor:tableau-de-l-arbre#2" && rec.storage.t[2].k == KubeCore.blocksFor(1)[2].index,
			inv(rec.chests[0].t) + " " + inv(rec.storage.t));
		check("kubes.json perdido: un kube sin archivo pasa a uno de remplazo con su nombre", SaveNames.placeholderName(Block.all[c.get(11)]) == "editor:acier#0"
			&& name(rec.inv.t[1].k) == "editor:acier#0" && name(rec.inv.t[0].k) == "BIron");
		server.stop();

		// una base del formato 1, sin tabla: se da por escrita con la de ahora y no se toca nada
		db = new ServerDb(path);
		var before = db.getPlayer(uid).record, edits = db.loadEdits(gkey).join(",");
		db.close();
		var cnx = sys.db.Sqlite.open(path);
		cnx.request("DELETE FROM meta WHERE k = 'blocks' OR k = 'charges'");
		cnx.request("UPDATE meta SET v = '1' WHERE k = 'version'");
		cnx.close();
		server = new GameServer(dir);
		server.loadKubes(kd);
		check("base del formato 1: nada cambia y pasa al formato " + ServerDb.VERSION, server.db.getPlayer(uid).record == before && server.db.loadEdits(gkey).join(",") == edits
			&& server.db.meta("version") == "" + ServerDb.VERSION && server.db.meta("blocks") == haxe.Json.stringify(server.db.names.table()));
		server.stop();
	}

	static function add( c : TestClient ) {
		clients.push(c);
		return c;
	}

	static var syncPings = 0;

	/**
	 * todo lo que c ha mandado hasta aqui ya lo ha tratado el servidor: contesta a un ping mandado detras. NetClient se queda los SPong
	 * (mide su ping, no llegan a msgs): este lleva una hora de hace mucho, distinta cada vez, y se ve en lo que mide (client.ping). Otro
	 * suyo (uno cada 2 s) puede taparlo en la misma vuelta: entonces se manda otro
	 */
	static function synced( c : TestClient ) : Bool {
		for( _ in 0...5 ) {
			var back = 100000. * ++syncPings;
			c.client.send(CPing(haxe.Timer.stamp() - back));
			if( until(() -> c.client.ping >= back && c.client.ping < back + 60, 1) ) return true;
		}
		return false;
	}

	/** identite.g55 (Identity.load): rota (leida pero no es una identidad) se aparta y se crea otra; ilegible no se toca */
	static function identityTest( dir : String ) {
		deleteDir(dir);
		sys.FileSystem.createDirectory(dir);
		var spk = Bytes.alloc(32);
		var first = Identity.load(dir), again = Identity.load(dir);
		check("identidad: creada y luego la misma", first.created && !again.created
			&& first.id.keysFor(spk).pk.compare(again.id.keysFor(spk).pk) == 0);
		var path = dir + "/" + Identity.FILE;
		sys.io.File.saveContent(path, "{ roto");
		var fresh = Identity.load(dir);
		check("identidad: rota, apartada y otra nueva", fresh.created
			&& Lambda.exists(sys.FileSystem.readDirectory(dir), f -> StringTools.startsWith(f, Identity.FILE + ".roto-")));
		// un fallo al leer (antivirus, OneDrive sin descargar): aqui una carpeta con su nombre, que en Windows no se puede abrir
		if( Sys.systemName() == "Windows" ) {
			sys.FileSystem.deleteFile(path);
			sys.FileSystem.createDirectory(path);
			var refused = try { Identity.load(dir); false; } catch( e : Identity.IdentityUnreadable ) true;
			check("identidad: ilegible, no se toca ni se crea otra", refused && sys.FileSystem.isDirectory(path) && !sys.FileSystem.exists(path + ".tmp"));
		}
		deleteDir(dir);
	}

	static function deleteDir( d : String ) {
		if( !sys.FileSystem.exists(d) ) return;
		for( f in sys.FileSystem.readDirectory(d) ) {
			var p = d + "/" + f;
			if( sys.FileSystem.isDirectory(p) ) deleteDir(p) else sys.FileSystem.deleteFile(p);
		}
		sys.FileSystem.deleteDirectory(d);
	}

	/** mensajes: ida y vuelta de cada constructor, y lo que el lector debe rechazar */
	static function messages() {
		var b32 = Bytes.alloc(32), b64 = Bytes.alloc(64);
		var cs : Array<ClientMsg> = [CHello(1, "0.8.1", "abcd", b32), CLogin(b32, b64, "Pseudo é", "pwd", -1), CPing(1.5),
			CTalk(CPrivate, 7, "hola ñ"), CAdmin(ABan, 3, "x"), CAdmin(ALicenses, 4, "1"), CAdmin(ALicenseBonus, 4, "3"), CSetMode(true), CBye, CNewGame(true), CLand("", 3), CTakeoff,
			CState({ id : 0, x : 1.5, y : 2.5, z : 3.5, yaw : 0.25, pitch : -0.5, flags : 1, charge : -1, hx : 4, hy : 5, hz : 6 }),
			CBreak(1, 2, 3, 4, 5), CPlace(2, 3, 4, 5, 6, 0, 1),
			CAccess(3, true), CInvite(3, 2), CRemoveGuest(3, "ab12cd34"), CTransfer(3, 2), CAbandon(3), CGetAccess(3),
			CCharge(1), CPick(4, 9), CThrow(5, 2, 3), CInvLayout(6, { t : [null, { k : 5, n : 2 }], charges : [{ c : 1, n : 3 }] }), CDeath(true),
			CCreative(7, 1, 5, 9), CChestOpen(1, 2, 3), CChestMove(1, 2, 3, 4, [{ k : 5, n : 1 }, null], { t : [null], charges : [] }), CChestClose, CSignSet(1, 2, 3, "Été", "", "a|b"),
			CActivate(4, 5, 6), CEcon(9, EBuy, "b12", 3), CShipOffset(-37, 34), CShipSet(3, 4, 5, 6, 7, 8, 2), CShipCraft(1, 2, 3),
			CStorage(4, { t : [null, { k : 3, n : 2 }], charges : [{ c : 1, n : 4 }] }, { t : [{ k : 5, n : 1 }], charges : [] }),
			CSaveShip(2, haxe.io.Bytes.ofString("nave"), { t : [null], charges : [] }), CShipMove(56, 78),
			CAdminUid(AUnban, "0123456789abcdef", ""), CAdminQuery(QPlayers, "f=r|s=bo"), CAdminQuery(QChat, "c=v|p=ana|s=a|b"), CAdmin(AChatRule, 0, "deathgap=10"), CDied(DLava), CLeaveAccess("ab12cd34", 31), CWhere(WMother), CStaffJoin(7), CHide(true),
			CGiftSend("0123456789abcdef", [{ k : 5, n : 20 }, null, { k : 7, n : 1 }, null], [null, { k : 3, n : 2 }]), CGiftClaim(12), CJoinByName("Éloïse#2"), CActive, CAdmin(AIdle, 0, "15"),
			CMap({ pos : [1, 3], ship : { x : 812.5, y : 64.25, sys : 3 }, robot : { x : 100.5, y : -20.75 }, traveled : 123456.125, mother : null }),
			CMap({ pos : [], ship : null, robot : null, traveled : 0., mother : null }),
			CMap({ pos : [], ship : null, robot : null, traveled : 77.5, mother : { x : 40.5, y : 70.25, z : 21, yaw : -2.5, pitch : 0.75 } }), CLife(73), CKub(KViewed, "editor:kube_de_la_galeria_numero_1.kube#3", 4096), CTuto(TutoSetup.STEP_MAX)];
		var ss : Array<ServerMsg> = [SServerHello("srv", b32, b32, b64, true), SWelcome(3, "Bob#2", Manager, true, 123.5, false),
			SRefuse(RBanned, "x"), SPong(1.25, 2.5), SPlayers([{ id : 1, name : "a", role : 2, grants : 3, bonus : 0, place : "" }]),
			SUserJoin({ id : 2, name : "b", role : 0, grants : 1, bonus : 10, place : "BIMars|3" }), SUserLeave(9), STalk(-1, "srv", CServer, "m"),
			SNotice("mp.x", ["a", "b"]), SMode(false), SKicked(RKicked, "Alice"), SKicked(RIdle, "900"),
			SRecord(Bytes.ofString("r")), SPlanetData("k:3", 42, "BIMars", 2, 0, "christmas", "", Bytes.ofString("e"), "Bob", 7),
			SChanges([{ key : 5, v : 9 }]), SSetResult(4, false, 3),
			SStates([{ id : 2, x : 1.5, y : 2.5, z : 3.5, yaw : 0.5, pitch : 0, flags : 3, charge : 2, hx : 1, hy : 2, hz : 3 }]), SGone(5), SReduceWater,
			SAccess(3, true, [{ pub : "ab12cd34", name : "Bob", id : 4 }, { pub : "cd34ef56", name : "Eve", id : 0 }]),
			SForeign([{ pub : "ab12cd34", owner : "Bob", seed : 42, startSeed : 7, startBiome : "BIMars", startSize : 2, gone : [3], planets : [{ pid : 10, status : 3, guest : true }, { pid : 11, status : 4, guest : false }] }]),
			SPlanetLost("mp.x"), SRights(7),
			SInventory(3, { t : [{ k : 5, n : 2 }, null], charges : [{ c : 0, n : 4 }] }),
			SAddLoot({ id : 1, x : 1.5, y : 2.5, z : 3.5, vx : 0.25, vy : -0.25, vz : 0, gi : 5, n : 2, delay : 0, container : true }),
			SDeleteLoot(1), SLootCount(1, 2), SLootRest(1, 1.5, 2.5, 3.5), SChest(1, 2, 3, 4, [null, { k : 5, n : 1 }], "Bob"), SHit(20), SBomb(1.5, 2.5, 3.5),
			SPatch("credits", "120"), SShipCells([{ key : 77, v : 3 }]), SServerInfo("Mi server", true, false, true, 15, [{ uid : "0123456789abcdef", name : "Pepe" }]), SShipMove(12, 34),
			SKubeDef(3, { id : "acier", name : "Acier", names : ["Acero", "Steel", ""], recipe : { count : 2, layers : [{ shape : 1, size : 2, ref : "BRock" },
				{ shape : 0, size : 1, ref : "kube:beton" }] }, shape : 2, render : 0, box : [0, 0, 0, 32, 16, 32], light : 6, reach : 2, noCollide : false,
				faces : haxe.io.Bytes.alloc(KubeCore.FACES.length * KubeCore.FACE_BYTES) }), SKubesEnd(4),
			SAdminPlayers(3, [{ uid : "0123456789abcdef", name : "Pepe", role : 1, grants : 2, bonus : 5, banned : true, online : false, last : 1765400000.5 }]),
			SAdminStats([{ k : "place", v : 12 }, { k : "day:2026-12-11", v : 3.5 }]),
			SAdminHistory(7, [{ t : 1765400000.25, name : "Bob", anomaly : "pyramid", biome : "BIMars" }]), SHidden(true),
			SAdminChat(9, [{ t : 1765400000.5, chan : 1, name : "Bob", role : 1, place : "BIMars", to : "", toRole : 0, msg : "hola ñ" },
				{ t : 1765400001.5, chan : 2, name : "Ana", role : 2, place : "", to : "Bob", toRole : 1, msg : "a|b" }]),
			SChatRules([{ k : "deaths", v : 0 }, { k : "deathgap", v : 10 }]),
			SChatReplay([{ t : 1765400002.5, chan : 0, name : "Eve", role : 0, place : "", to : "", toRole : 0, msg : "ñ" }]),
			SGifts([{ id : 3, from : "Ada", t : 1765400000.5, items : [null, { k : 5, n : 2 }, null, { k : 9, n : 64 }] }]),
			SCorrect(0, 12.5, 300.25, 57.5), SCorrect(3, 2, 0, 0), SAdminCheats(4, [{ t : 1765400000.5, check : "teleport", name : "Bob", a : 100, b : 49, place : "BIMars" },
				{ t : 1765400001.5, check : "noair", name : "Ana", a : 70, b : 0, place : "" }]), SJoinSpot(12.5, 300.5, 57.25, -1.25), SJoinGo(9), SSharedKeep(true),
			SSigns([{ x : 1, y : 2, z : 3, l : ["Été", "", "a|b"] }, { x : 511, y : 0, z : 57, l : ["", "ñ", ""] }])];
		var names = [for( c in cs ) Type.enumConstructor(c)];
		for( n in Type.getEnumConstructs(ClientMsg) ) check("muestra de " + n, names.indexOf(n) >= 0);
		names = [for( s in ss ) Type.enumConstructor(s)];
		for( n in Type.getEnumConstructs(ServerMsg) ) check("muestra de " + n, names.indexOf(n) >= 0);
		for( c in cs ) {
			var b = Msg.encodeClient(c);
			check("ida y vuelta " + Type.enumConstructor(c), Std.string(Msg.decodeClient(b)) == Std.string(c));
			check("corto rechazado " + Type.enumConstructor(c), b.length <= 1 || rejects(() -> Msg.decodeClient(b.sub(0, b.length - 1))));
			var longer = Bytes.alloc(b.length + 1);
			longer.blit(0, b, 0, b.length);
			check("largo rechazado " + Type.enumConstructor(c), rejects(() -> Msg.decodeClient(longer)));
		}
		for( s in ss ) {
			var b = Msg.encodeServer(s);
			check("ida y vuelta " + Type.enumConstructor(s), Std.string(Msg.decodeServer(b)) == Std.string(s));
			check("corto rechazado " + Type.enumConstructor(s), b.length <= 1 || rejects(() -> Msg.decodeServer(b.sub(0, b.length - 1))));
		}
		// SAdminChat: solo mundo, planeta y privado, y papeles que existen
		for( bad in [[(CServer : Int), 0], [(CWorld : Int), Role.MAX + 1]] ) {
			var wc = new NetWriter();
			wc.byte(Type.enumIndex(SAdminChat(0, [])));
			wc.uint(1); wc.uint(1); wc.double(1.); wc.uint(bad[0]); wc.string("a"); wc.uint(bad[1]); wc.string(""); wc.string(""); wc.uint(0); wc.string("m");
			check("SAdminChat roto rechazado (" + bad.join(",") + ")", rejects(() -> Msg.decodeServer(wc.getBytes())));
		}
		var w = new NetWriter();
		w.byte(4);
		w.uint(1000000000);
		check("lista inflada rechazada sin reservar memoria", rejects(() -> Msg.decodeServer(w.getBytes())));
		var w2 = new NetWriter();
		w2.byte(3);
		w2.uint(0);
		w2.int(0);
		w2.uint(100000);
		check("cadena inflada rechazada", rejects(() -> Msg.decodeClient(w2.getBytes())));
		var bad = Bytes.ofHex("0300000568c3");
		check("UTF-8 roto rechazado", rejects(() -> Msg.decodeClient(bad)));
		// una celda con x o y negativa no llega a ServerWorlds (CPlace y CBreak miran solo < size): uint no da negativos (el bit de
		// signo en el quinto byte es "integer too large") y uintIn(0, COORD_MAX) corta lo demas
		check("CPlace y CBreak con x o y negativa: rechazados al leer", Std.string(Msg.decodeClient(Bytes.ofHex("0c01000000010001"))) == Std.string(CPlace(1, 0, 0, 0, 1, 0, 1))
			&& rejects(() -> Msg.decodeClient(Bytes.ofHex("0c01ffffffff0f0000010001"))) && rejects(() -> Msg.decodeClient(Bytes.ofHex("0b0100ffffffff0f0001")))
			&& rejects(() -> Msg.decodeClient(Bytes.ofHex("0b0181200000" + "01"))));
		// girar mucho rato hacia el mismo lado (o una partida solo larga traida al servidor) no cierra la conexion: el yaw vuelve a
		// -PI..PI mirando a lo mismo; el pitch se queda en +-PI/2; NaN sigue sin valer
		var spun = Msg.decodeClient(Msg.encodeClient(CState({ id : 0, x : 1.5, y : 2.5, z : 3.5, yaw : 5000.25, pitch : 40, flags : 0, charge : -1, hx : 0, hy : 0, hz : 0 })));
		switch( spun ) {
		case CState(st):
			check("yaw de 5000 aceptado y llevado a -PI..PI", Math.abs(st.yaw) <= Math.PI && Math.abs(Math.cos(st.yaw) - Math.cos(5000.25)) < 1e-3
				&& Math.abs(Math.sin(st.yaw) - Math.sin(5000.25)) < 1e-3, "" + st.yaw);
			check("pitch fuera de +-PI/2 limitado", st.pitch == Math.PI / 2, "" + st.pitch);
		default:
			check("yaw de 5000 aceptado", false, Std.string(spun));
		}
		check("yaw NaN rechazado", rejects(() -> Msg.decodeClient(Msg.encodeClient(CState({ id : 0, x : 1.5, y : 2.5, z : 3.5, yaw : Math.NaN, pitch : 0, flags : 0, charge : -1, hx : 0, hy : 0, hz : 0 })))));
		// unos minutos pilotando en linea recta: el desplazamiento de la nave pasa de COORD_MAX y se acepta igual
		check("desplazamiento de la nave grande aceptado", Std.string(Msg.decodeClient(Msg.encodeClient(CShipOffset(70000, -90001)))) == Std.string(CShipOffset(70000, -90001)));
		var crashes = 0;
		for( i in 0...3000 ) {
			var n = Std.random(40);
			var r = Bytes.alloc(n);
			for( j in 0...n ) r.set(j, Std.random(256));
			try Msg.decodeClient(r) catch( e : NetReader.NetError ) {} catch( e : Dynamic ) crashes++;
			try Msg.decodeServer(r) catch( e : NetReader.NetError ) {} catch( e : Dynamic ) crashes++;
		}
		check("3000 mensajes al azar: solo NetError", crashes == 0, crashes + " otras excepciones");
		// un regalo tiene siempre Msg.GIFT_SLOTS casillas, ni mas ni menos
		check("CKub con un op que no existe, sin veces o con demasiadas: rechazado al leer", rejects(() -> Msg.decodeClient(Msg.encodeClient(CKub(KubOp.MAX + 1, "BRock", 1))))
			&& rejects(() -> Msg.decodeClient(Msg.encodeClient(CKub(KSeen, "BRock", 0)))) && rejects(() -> Msg.decodeClient(Msg.encodeClient(CKub(KPlaced, "BRock", Msg.KUB_COUNT_MAX + 1)))));
		check("CGiftSend con 5 casillas rechazado al leer", rejects(() -> Msg.decodeClient(Msg.encodeClient(CGiftSend("ab", [null, null, null, null, { k : 5, n : 1 }], [])))));
		check("SCorrect con un tipo que no existe rechazado al leer", rejects(() -> Msg.decodeServer(Msg.encodeServer(SCorrect(CorrectKind.MAX + 1, 0, 0, 0)))));
		check("SGifts con 3 casillas rechazado al leer", rejects(() -> Msg.decodeServer(Msg.encodeServer(SGifts([{ id : 1, from : "Ada", t : 0, items : [null, null, { k : 5, n : 1 }] }])))));
	}

	/** cambia el kube.json de un .kube (patch recibe el json leido) */
	static function patchKube( path : String, patch : Dynamic -> Void ) {
		var entries = new List<haxe.zip.Entry>();
		for( e in haxe.zip.Reader.readZip(new haxe.io.BytesInput(sys.io.File.getBytes(path))) ) {
			var data = haxe.zip.Reader.unzip(e);
			if( e.fileName.split("/").pop().toLowerCase() == "kube.json" ) {
				var j : Dynamic = haxe.Json.parse(data.toString());
				patch(j);
				data = Bytes.ofString(haxe.Json.stringify(j));
			}
			entries.add({ fileName : e.fileName, fileSize : data.length, fileTime : e.fileTime, compressed : false, dataSize : data.length, data : data,
				crc32 : haxe.crypto.Crc32.make(data) });
		}
		var zo = new haxe.io.BytesOutput();
		new haxe.zip.Writer(zo).write(entries);
		sys.io.File.saveBytes(path, zo.getBytes());
	}

	/**
	 * Recetas de los kubes del editor en el servidor (KubeRecipes): la de beton (craftable) vale con su numero, la de acier (sin
	 * craftable) no; los nombres van en cada idioma; el sintetizador (CraftEngine) la reconoce con el kube amethyste y no con otro
	 * kube del editor en su sitio (todos son BKubeEditor); sin amethyste, la receta deja de valer.
	 */
	static function kubeRecipeTest( server : GameServer ) {
		var list = server.kubes.list;
		var beton = list[2], acier = list[0];
		check("kubes: nombres por idioma y receta leidos del .kube", beton != null && beton.names.join("|") == "|Concrete|Béton armé" && beton.recipe != null
			&& beton.recipe.count == 3 && acier.recipe == null, beton == null ? "-" : beton.names.join("|") + " " + beton.recipe);
		var rules = Data.EDITOR_CRAFT;
		var r = rules.length == 1 ? rules[0] : null;
		check("kubes: la receta de beton esta en el sintetizador del servidor", r != null && r.id == KubeRecipes.ID_BASE + 2 && Data.craftOut(r) == KubeCore.blocksFor(2)[0]
			&& Data.craftLayer(r, 1) == KubeCore.blocksFor(1)[0] && Data.craftLayer(r, 0) == Block.get(BRock), Std.string(rules));
		var e = new CraftEngine();
		e.add(Block.get(BRock), 0, 0, 0);
		e.add(Block.get(BRock), 1, 0, 0);
		e.add(KubeCore.blocksFor(1)[0], 0, 0, 1);
		var hit = e.checkAll();
		e.remove(0, 0, 1);
		e.add(KubeCore.blocksFor(0)[0], 0, 0, 1);
		var wrong = e.checkAll();
		check("kubes: el sintetizador reconoce la receta con su kube y no con otro", hit == r && wrong == null, hit + " / " + wrong);
		var lang = Lang.cur;
		Lang.setCode("en");
		var en = KubeCore.blocksFor(2)[0].getName();
		Lang.setCode("es");
		var es = KubeCore.blocksFor(2)[0].getName();
		Lang.setCode(Lang.CODES[lang]);
		check("kubes: el nombre sigue al idioma (vacio: el principal)", en == "Concrete" && es == "Béton", en + " / " + es);
		KubeRecipes.apply([{ i : 2, id : "beton", recipe : beton.recipe }]);
		check("kubes: sin su kube ingrediente la receta no vale", Data.EDITOR_CRAFT.length == 0);
		// la disposicion del editor (KubeRecipes.layout) es la que reconoce el motor; las imposibles no pasan a recetas
		var combos = [[[0, 1]], [[1, 2], [1, 2]], [[2, 2], [0, 1]], [[2, 3], [2, 2]], [[0, 1], [2, 3]], [[1, 3], [0, 1], [1, 3]], [[2, 2], [1, 2], [0, 1]],
			[[0, 1], [1, 2]], [[2, 2], [2, 3], [2, 2]], [[1, 4], [2, 2]], [[2, 3], [1, 3], [2, 3], [0, 1]]];
		var ok = 0, impossible = [];
		for( c in combos ) {
			var kr : KubeCore.KubeRecipe = { count : 1, layers : [for( l in c ) { shape : l[0], size : l[1], ref : l[0] == 1 ? "BRock" : "BWood" }] };
			var lay = KubeRecipes.layout(kr);
			KubeRecipes.apply([{ i : 2, id : "beton", recipe : kr }]);
			var rule = Data.EDITOR_CRAFT[0];
			if( lay.bad >= 0 ) {
				if( rule == null ) impossible.push(combos.indexOf(c));
				continue;
			}
			var eng = new CraftEngine();
			for( p in lay.cells ) eng.add(Block.get(kr.layers[p.z].ref == "BRock" ? BRock : BWood), p.x, p.y, p.z);
			if( rule != null && eng.check(rule) ) ok++;
		}
		check("kubes: el sintetizador reconoce la disposicion del editor; las imposibles no son recetas", ok == 7 && impossible.join(",") == "3,7,8,9",
			ok + " reconocidas, imposibles " + impossible.join(","));
		KubeRecipes.apply([for( i in 0...list.length ) if( list[i] != null ) { i : i, id : list[i].id, recipe : list[i].recipe }]);
	}

	static function rejects( f : Void -> Dynamic ) : Bool {
		try f() catch( e : NetReader.NetError ) return true catch( e : Dynamic ) return false;
		return false;
	}
}

/**
 * transporte de prueba que el servidor recoge por addSource (anadido del port, NetTest.limitsTest): lo que se le manda se queda
 * esperando (pending) hasta drain, como un cliente que no lee; con su IP y su cuenta (como el WebSocket)
 */
class PipeTransport implements Transport {
	public var closed(get, never) : Bool;
	public var closeReason(get, never) : String;
	var reason : String;
	var peer : String;
	var acc : Transport.TransportAccount;
	var queued = 0;

	public function new( ip : String, ?account : String ) {
		peer = ip + ":ws";
		if( account != null ) acc = { id : account, name : account };
	}

	function get_closed() return reason != null;
	function get_closeReason() return reason;

	public function peerName() return peer;

	public function send( b : Bytes ) if( reason == null ) queued += b.length;

	public function flush() {}

	public function pending() return queued;

	/** el otro lado lee n bytes */
	public function drain( n : Int ) queued = n > queued ? 0 : queued - n;

	public function read() : Null<Bytes> return null;

	public function close( r : String ) if( reason == null ) reason = r;

	public function setReadMax( n : Int ) {}

	public function account() : Null<Transport.TransportAccount> return acc;

	public function heardAt() : Float return 0;
}

/** cliente de prueba: guarda lo que le llega */
class TestClient {
	public var client : NetClient;
	public var transport : Transport;
	public var events = new Array<NetEvent>();
	public var msgs = new Array<ServerMsg>();
	public var welcome : NetEvent;
	public var id = -1;
	public var name : String;
	public var role : Role;
	public var creative : Null<Bool>;
	public var firstTime : Null<Bool>;
	public var kicked : Null<RefuseReason>;
	public var refused : Null<RefuseReason>;
	public var keyChanged : String;
	public var closed = false;

	public function new( pseudo : String, secret : Bytes, ?password : String, ?fp : String ) {
		client = new NetClient(Identity.fromSecret(secret), pseudo, password, 0, fp);
	}

	public function tcp( port : Int ) client.connectTcp("127.0.0.1", port);

	public function local( t : Transport ) client.connectLocal(t);

	public function pump() {
		client.pump();
		if( transport == null ) transport = @:privateAccess client.channel == null ? null : @:privateAccess client.channel.transport;
		while( client.events.length > 0 ) {
			var e = client.events.shift();
			events.push(e);
			switch( e ) {
			case EWelcome(i, n, r, c, f): welcome = e; id = i; name = n; role = r; creative = c; firstTime = f;
			case EKicked(r, _): kicked = r;
			case ERefused(r, _): refused = r;
			case EKeyChanged(_, got): keyChanged = got;
			case EClosed(_): closed = true;
			case EMessage(m): msgs.push(m);
			default:
			}
		}
	}

	public function has( f : ServerMsg -> Bool ) : Bool {
		for( m in msgs ) if( f(m) ) return true;
		return false;
	}

	public function heard( text : String ) return has(m -> switch( m ) { case STalk(_, _, _, t): t == text; default: false; });

	public function notice( key : String ) return has(m -> switch( m ) { case SNotice(k, _): k == key; default: false; });

	public function lastEvent() return events.length == 0 ? "sin eventos" : Std.string(events[events.length - 1]);
}
