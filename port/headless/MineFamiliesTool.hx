import Common;

/**
 * Control de las familias de minado (DataGen.FAMILIES, Block.resolveMining). Desde la raiz del repo:
 *   haxe port/mine_families.hxml
 *   hl port/out/mine_families.hl            las familias (dureza, segundos, carga, numero de bloques) y el control
 *   hl port/out/mine_families.hl --list     lo mismo y, bajo cada familia, sus bloques (* = sigue a su bloque principal, entre
 *                                           parentesis el power propio de una excepcion)
 * El control FALLA (sale con 1) si:
 * - un bloque que se mina (PCanPick, despues de PortRules.apply) no lleva ni family ni power en DataGen.BLOCKS y no la hereda de
 *   su bloque principal: iria a FStandard sin que nadie lo haya decidido (un bloque nuevo, o un kube pegado desde datagen.txt);
 * - un bloque de BLOCKS se queda sin dureza resuelta, o con una carga que no es la de su familia;
 * - los bloques que no salen de BLOCKS (kubes del editor, bloques de remplazo de SaveNames) no reciben su familia por defecto.
 * Solo avisa (sin fallar) de un power propio igual al de la familia (redundante) y de las familias sin bloques.
 */
class MineFamiliesTool {

	static function fixed( v : Float ) : String {
		var s = "" + Math.round(v * 1000) / 1000;
		return s;
	}

	static function pad( s : String, n : Int ) : String {
		while( s.length < n ) s += " ";
		return s;
	}

	static function main() {
		var list = Sys.args().indexOf("--list") >= 0;
		PortRules.apply();
		Lang.setCode("fr");
		var fams = Data.getAllFamilies();
		var bdata = Data.getBlocksData();
		var errors = [], warnings = [];
		var members = [for( _ in fams ) []];
		var counts = [for( _ in fams ) 0];
		var exceptions = [for( _ in fams ) 0];
		var viaMain = [for( _ in fams ) 0];
		var unclassified = 0, minable = 0;
		for( b in Block.all ) {
			if( b.index >= bdata.length ) continue; // los de despues (kubes del editor, remplazo) se miran mas abajo
			var d = bdata[b.index];
			var fd = Data.getFamily(b.family);
			var name = Std.string(b.k);
			if( b.requiredPower == null ) errors.push(name + " : dureté non résolue (Block.resolveMining n'est pas passé)");
			if( b.powerOwn != (d.power != null) ) errors.push(name + " : powerOwn ne correspond pas au power de BLOCKS");
			if( (b.quickBreaks == null) != (fd.charge == null) || b.hasProp(PRequireCharge) != (fd.charge != null)
				|| (fd.charge != null && (b.quickBreaks.length != 1 || b.quickBreaks[0].c != fd.charge)) )
				errors.push(name + " : sa charge n'est pas celle de sa famille " + b.family);
			var isMinable = b.hasProp(PCanPick);
			if( isMinable ) minable++;
			if( isMinable && b.familyFrom == FFDefault && !b.powerOwn ) {
				unclassified++;
				errors.push(name + " (" + b.getName() + ") : se mine sans famille ni power : ajouter family : FX à sa ligne de DataGen.BLOCKS");
			}
			if( b.powerOwn && b.requiredPower == fd.power )
				warnings.push(name + " : power " + fixed(b.requiredPower) + " identique à celui de sa famille " + b.family + " : on peut le retirer");
			var i = Type.enumIndex(b.family);
			counts[i]++;
			if( b.powerOwn ) exceptions[i]++;
			if( b.familyFrom == FFMain ) viaMain[i]++;
			members[i].push(name + (b.familyFrom == FFMain ? "*" : "") + (b.powerOwn ? "(" + fixed(b.requiredPower) + ")" : ""));
		}
		// los bloques que no salen de BLOCKS: kubes del editor y bloques de remplazo
		var kube = KubeCore.blocksFor(0)[0];
		if( kube.family != FKube || kube.requiredPower != Data.getFamily(FKube).power )
			errors.push("kube de l'éditeur : famille " + kube.family + " au lieu de FKube");
		var holder = SaveNames.placeholderFor("__mine_families__");
		if( holder.family != FStandard || holder.requiredPower != Data.getFamily(FStandard).power )
			errors.push("bloc de remplacement : famille " + holder.family + " au lieu de FStandard");

		Sys.println("FAMILLES DE MINAGE (" + fams.length + ") : power = dureté ; durée sans bonus = power x " + fixed(HeroStats.MINE_TICKS / HeroStats.FPS) + " s ; "
			+ "turbo minier /3, synthétiseur et hangar /4");
		Sys.println(pad("famille", 14) + pad("nom", 34) + pad("power", 7) + pad("durée", 8) + pad("charge", 9) + pad("blocs", 6) + pad("exc.", 5) + "via principal");
		for( i in 0...fams.length ) {
			var f = fams[i];
			var ch = f.charge == null ? "-" : Std.string(f.charge) + (f.chargeSpeed != null && f.chargeSpeed != 1 ? " x" + fixed(f.chargeSpeed) : "");
			var sec = f.power <= 0 ? "jamais" : fixed(HeroStats.mineSeconds(f.power)) + " s";
			Sys.println(pad(Std.string(f.id), 14) + pad(f.name, 34) + pad(fixed(f.power), 7) + pad(sec, 8) + pad(ch, 9) + pad("" + counts[i], 6)
				+ pad("" + exceptions[i], 5) + viaMain[i]);
			if( counts[i] == 0 ) warnings.push("famille " + f.id + " sans aucun bloc");
			if( list ) Sys.println("    " + members[i].join(" "));
		}
		var nExc = 0;
		for( e in exceptions ) nExc += e;
		Sys.println("");
		Sys.println(minable + " blocs minables, " + unclassified + " sans famille ni power, " + nExc + " exceptions de power (un power propre à un bloc, qui passe avant sa famille)");
		for( w in warnings ) Sys.println("avertissement : " + w);
		for( e in errors ) Sys.println("ERREUR : " + e);
		Sys.println(errors.length == 0 ? "contrôle OK" : "contrôle ÉCHOUÉ : " + errors.length + " erreur(s)");
		Sys.exit(errors.length == 0 ? 0 : 1);
	}
}
