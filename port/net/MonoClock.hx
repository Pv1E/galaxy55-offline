/**
 * Reloj monotono, en segundos desde un momento cualquiera (anadido del port): no sigue la hora del sistema, que salta con NTP, un
 * cambio de hora o una maquina virtual que se reanuda. haxe.Timer.stamp en HashLink es Sys.time: en Windows sale del contador de
 * rendimiento (no salta), pero en Linux y macOS es gettimeofday, la hora del sistema, y un salto de mas de 15 min echaba a todos
 * por inactividad (ServerIdle) o los veia demasiado rapidos (ServerAnticheat, TokenBucket). En Node es process.hrtime y en el
 * navegador performance.now: los dos ya son monotonos. Para medir tiempos del servidor, nunca para fechar
 */
class MonoClock {

	public static inline function now() : Float {
		#if hl
		return ms(timestampMs()) / 1000;
		#else
		return haxe.Timer.stamp();
		#end
	}

	#if hl
	/** sys_timestamp_ms de HashLink (milisegundos): QueryPerformanceCounter en Windows, CLOCK_MONOTONIC en Linux y macOS */
	@:hlNative("std", "sys_timestamp_ms") static function timestampMs() : haxe.Int64 {
		return 0;
	}

	static inline function ms( v : haxe.Int64 ) : Float {
		var lo = v.low;
		return v.high * 4294967296. + (lo < 0 ? lo + 4294967296. : lo);
	}
	#end
}
