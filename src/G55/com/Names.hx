/**
 * Idioma de los nombres de los bloques (Block.getName). Cambio del port: el original elegia una tabla al compilar (lang_en,
 * lang_fr); aqui los nombres estan en DataGen (name, nameEn, nameEs) y siguen al idioma del juego (Lang.setCode).
 */
class Names {
	public static inline var ES = 0;
	public static inline var EN = 1;
	public static inline var FR = 2;
	/** el de Lang.cur: 0 espanol, 1 ingles, 2 frances */
	public static var lang = ES;
}
