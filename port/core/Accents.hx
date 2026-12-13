/**
 * Letras latinas con acento (anadido del port). Una letra con acento llega en un caracter (U+00E9) o en dos, la letra y la marca
 * que se combina (e + U+0301), como la dejan algunos teclados, un portapapeles o un texto de macOS. La fuente de mapa de bits no
 * pinta las marcas (SafeText.shown las quita) y e + U+0301 salia "e". compose junta cada letra con sus marcas cuando Unicode tiene
 * la letra entera; base da la letra sin su ultima marca (U+1EA5 -> U+00E2 -> a) para pintar con la mas parecida que tenga la fuente
 * una letra que no tiene (la c con caron como c, la o con doble agudo como o: SafeText.shown, Ui.Theme).
 *
 * TABLE es la descomposicion canonica de Unicode de U+00C0 a U+024F y de U+1E00 a U+1EFF (el alfabeto latino, vietnamita incluido):
 * por cada marca, pares de letra sin la marca y con ella.
 */
class Accents {

	static var TABLE : Array<{ mark : Int, pairs : String }> = [
		{ mark : 0x300, pairs : "AÀEÈIÌOÒUÙaàeèiìoòuùÜǛüǜNǸnǹĒḔēḕŌṐōṑWẀwẁÂẦâầĂẰăằÊỀêềÔỒôồƠỜơờƯỪưừYỲyỳ" }, // grave
		{ mark : 0x301, pairs : "AÁEÉIÍOÓUÚYÝaáeéiíoóuúyýCĆcćLĹlĺNŃnńRŔrŕSŚsśZŹzźÜǗüǘGǴgǵÅǺåǻÆǼæǽØǾøǿÇḈçḉĒḖēḗÏḮïḯKḰkḱMḾmḿÕṌõṍŌṒōṓPṔpṕŨṸũṹWẂwẃÂẤâấĂẮăắÊẾêếÔỐôốƠỚơớƯỨưứ" }, // agudo
		{ mark : 0x302, pairs : "AÂEÊIÎOÔUÛaâeêiîoôuûCĈcĉGĜgĝHĤhĥJĴjĵSŜsŝWŴwŵYŶyŷZẐzẑẠẬạậẸỆẹệỌỘọộ" }, // circunflejo
		{ mark : 0x303, pairs : "AÃNÑOÕaãnñoõIĨiĩUŨuũVṼvṽÂẪâẫĂẴăẵEẼeẽÊỄêễÔỖôỗƠỠơỡƯỮưữYỸyỹ" }, // tilde
		{ mark : 0x304, pairs : "AĀaāEĒeēIĪiīOŌoōUŪuūÜǕüǖÄǞäǟȦǠȧǡÆǢæǣǪǬǫǭÖȪöȫÕȬõȭȮȰȯȱYȲyȳGḠgḡḶḸḷḹṚṜṛṝ" }, // macron
		{ mark : 0x306, pairs : "AĂaăEĔeĕGĞgğIĬiĭOŎoŏUŬuŭȨḜȩḝẠẶạặ" }, // breve
		{ mark : 0x307, pairs : "CĊcċEĖeėGĠgġIİZŻzżAȦaȧOȮoȯBḂbḃDḊdḋFḞfḟHḢhḣMṀmṁNṄnṅPṖpṗRṘrṙSṠsṡŚṤśṥŠṦšṧṢṨṣṩTṪtṫWẆwẇXẊxẋYẎyẏſẛ" }, // punto
		{ mark : 0x308, pairs : "AÄEËIÏOÖUÜaäeëiïoöuüyÿYŸHḦhḧÕṎõṏŪṺūṻWẄwẅXẌxẍtẗ" }, // dieresis
		{ mark : 0x309, pairs : "AẢaảÂẨâẩĂẲăẳEẺeẻÊỂêểIỈiỉOỎoỏÔỔôổƠỞơởUỦuủƯỬưửYỶyỷ" }, // gancho
		{ mark : 0x30A, pairs : "AÅaåUŮuůwẘyẙ" }, // anillo
		{ mark : 0x30B, pairs : "OŐoőUŰuű" }, // doble agudo
		{ mark : 0x30C, pairs : "CČcčDĎdďEĚeěLĽlľNŇnňRŘrřSŠsšTŤtťZŽzžAǍaǎIǏiǐOǑoǒUǓuǔÜǙüǚGǦgǧKǨkǩƷǮʒǯjǰHȞhȟ" }, // caron
		{ mark : 0x30F, pairs : "AȀaȁEȄeȅIȈiȉOȌoȍRȐrȑUȔuȕ" }, // doble grave
		{ mark : 0x311, pairs : "AȂaȃEȆeȇIȊiȋOȎoȏRȒrȓUȖuȗ" }, // breve invertido
		{ mark : 0x31B, pairs : "OƠoơUƯuư" }, // cuerno
		{ mark : 0x323, pairs : "BḄbḅDḌdḍHḤhḥKḲkḳLḶlḷMṂmṃNṆnṇRṚrṛSṢsṣTṬtṭVṾvṿWẈwẉZẒzẓAẠaạEẸeẹIỊiịOỌoọƠỢơợUỤuụƯỰưựYỴyỵ" }, // punto debajo
		{ mark : 0x324, pairs : "UṲuṳ" }, // dieresis debajo
		{ mark : 0x325, pairs : "AḀaḁ" }, // anillo debajo
		{ mark : 0x326, pairs : "SȘsșTȚtț" }, // coma debajo
		{ mark : 0x327, pairs : "CÇcçGĢgģKĶkķLĻlļNŅnņRŖrŗSŞsşTŢtţEȨeȩDḐdḑHḨhḩ" }, // cedilla
		{ mark : 0x328, pairs : "AĄaąEĘeęIĮiįUŲuųOǪoǫ" }, // ogonek
		{ mark : 0x32D, pairs : "DḒdḓEḘeḙLḼlḽNṊnṋTṰtṱUṶuṷ" }, // circunflejo debajo
		{ mark : 0x32E, pairs : "HḪhḫ" }, // breve debajo
		{ mark : 0x330, pairs : "EḚeḛIḬiḭUṴuṵ" }, // tilde debajo
		{ mark : 0x331, pairs : "BḆbḇDḎdḏKḴkḵLḺlḻNṈnṉRṞrṟTṮtṯZẔzẕhẖ" }, // macron debajo
	];

	/** letras sin descomposicion en Unicode (l con barra, i sin punto, oe...) y la que mas se les parece, en pares: para pintarlas con
	    una fuente que no las tiene */
	static inline var PLAIN = "ŁLłlĐDđdĦHħhıiĸkĿLŀlŉnŊNŋnŦTŧtſsƒfŒOœoƀbɨiƵZƶzȷj";

	/** key(letra, marca) -> la letra con la marca */
	static var joined : Map<Int, Int>;
	/** letra con acento -> la misma sin su ultima marca (y las de PLAIN) */
	static var bases : Map<Int, Int>;

	static function init() {
		if( joined != null ) return;
		joined = new Map();
		bases = new Map();
		for( t in TABLE ) {
			var i = 0;
			while( i < t.pairs.length ) {
				var b = StringTools.fastCodeAt(t.pairs, i), c = StringTools.fastCodeAt(t.pairs, i + 1);
				joined.set(key(b, t.mark), c);
				bases.set(c, b);
				i += 2;
			}
		}
		var i = 0;
		while( i < PLAIN.length ) {
			bases.set(StringTools.fastCodeAt(PLAIN, i), StringTools.fastCodeAt(PLAIN, i + 1));
			i += 2;
		}
	}

	static inline function key( c : Int, mark : Int ) return c * 0x80 + (mark - 0x300);

	/** una marca que se combina del bloque U+0300 a U+036F (las de TABLE) */
	public static inline function isMark( c : Int ) return c >= 0x300 && c <= 0x36F;

	/** la letra c con la marca (U+0300 a U+036F) en un caracter, o -1 si Unicode no la tiene */
	public static function join( c : Int, mark : Int ) : Int {
		if( !isMark(mark) ) return -1;
		init();
		var j = joined.get(key(c, mark));
		return j == null ? -1 : j;
	}

	/** c sin su ultima marca (U+1EA5 -> U+00E2, U+010D -> c) o la letra que mas se le parece (U+0142 -> l, U+0153 -> o); -1 si no es
	    una letra con acento */
	public static function base( c : Int ) : Int {
		init();
		var b = bases.get(c);
		return b == null ? -1 : b;
	}

	/** todas las letras con acento de la tabla y las de PLAIN */
	public static function letters() : Iterator<Int> {
		init();
		return bases.keys();
	}

	/**
	 * s con cada letra y las marcas que la siguen en un caracter cuando Unicode lo tiene (e + U+0301 -> U+00E9, a + U+0323 + U+0302 ->
	 * U+1EAD),
	 * como la forma NFC para el alfabeto latino. Lo demas, tal cual: una marca que no se junta, un emoji, un sustituto suelto
	 */
	public static function compose( s : String ) : String {
		if( s == null ) return null;
		var len = s.length, i = 0;
		while( i < len && !isMark(StringTools.fastCodeAt(s, i)) ) i++;
		if( i == len ) return s;
		init();
		// pend: la ultima letra, que aun puede llevar una marca (nunca un sustituto ni un control: addChar no los acepta todos)
		var out = new StringBuf(), pend = -1;
		i = 0;
		while( i < len ) {
			var c = StringTools.fastCodeAt(s, i++);
			if( pend >= 0 ) {
				if( isMark(c) ) {
					var j = joined.get(key(pend, c));
					if( j != null ) {
						pend = j;
						continue;
					}
				}
				out.addChar(pend);
				pend = -1;
			}
			if( c >= "A".code && c < 0xD800 ) pend = c;
			else out.addSub(s, i - 1, 1);
		}
		if( pend >= 0 ) out.addChar(pend);
		return out.toString();
	}
}
