# Recursos del juego que van en res/ (anadido del port): los copian package.ps1 (zips) y web.ps1 (juego web), desde la raiz
# del repo. Uso: . port\tools\resources.ps1 ; Copy-GameRes -Dest <carpeta res> (devuelve los nombres copiados)
function Copy-GameRes([Parameter(Mandatory)][string]$Dest) {
	# graficos del cliente, mapa de estrellas, nave nodriza, contratos de la ESCorp y sonidos
	$gfx = "src\G55\fla\client\gfx"
	$res = @("digger.png", "door.md", "hud.png", "hud_jetpack.png", "icons.png", "lazer.png", "lazer2.png", "lazer3.png", "lazer4.png", "ship_halo.png", "texture.png", "mothership.bin", "contracts.json", "kubindex.json", "cone.png", "bouee.png")
	New-Item -ItemType Directory -Force $Dest | Out-Null
	$names = @()
	foreach ($r in $res) { Copy-Item "$gfx\$r" "$Dest\$r"; $names += $r }
	Copy-Item "src\G55\fla\explore\gfx\tiles.png" "$Dest\explore_tiles.png"; $names += "explore_tiles.png"
	# iconos del multijugador en el mapa (candados y camara de Kube)
	Copy-Item "src\G55\fla\explore\gfx\mp_icons.png" "$Dest\explore_mp_icons.png"; $names += "explore_mp_icons.png"
	Get-ChildItem "src\G55\fla\client\sfx\*.wav" | ForEach-Object { Copy-Item $_.FullName "$Dest\sfx_$($_.Name)"; $names += "sfx_$($_.Name)" }
	return $names
}
