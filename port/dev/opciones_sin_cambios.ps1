# Opciones sin cambios: lanza opciones_sin_cambios.txt dos veces con una carpeta de datos nueva (port/out/testdata_opciones) y
# dice si settings.json se ha escrito. Uso: powershell -File port/dev/opciones_sin_cambios.ps1 [-HlFile otro.hl]
param([string]$HlFile = "port/out/galaxy55.hl")
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$data = "$repo\port\out\testdata_opciones"
if (Test-Path $data) { Remove-Item -Recurse -Force $data }
New-Item -ItemType Directory -Force $data | Out-Null
$settings = "$data\Galaxy55\settings.json"
$head = (Get-Content "$PSScriptRoot\opciones_sin_cambios.txt") -join "`n"
# desde la lista de Opciones: entrar en la seccion n (0 General .. 3 Interfaz) y salir con Esc
function Enter-Section([int]$n) { (@("tap down") * $n + @("tap enter", "wait 1", "print menu", "tap esc", "wait 1")) -join "`n" }
$all = (0..3 | ForEach-Object { Enter-Section $_ }) -join "`n"
# Pausa: Opciones es el tercer boton; Esc en la lista de Opciones vuelve a la pausa (o al menu principal)
$toOptions = "tap down`ntap down`ntap enter`nwait 1"
$back = "tap esc`nwait 1`nprint menu"
# Interfaz: la primera fila es la ayuda en pantalla; flecha derecha la activa
$change = "$toOptions`ntap down`ntap down`ntap down`ntap enter`nwait 1`ntap right`nwait 1`nprint menu`ntap esc`nwait 1`nprint helptext`ntap esc`nwait 1"
$passes = @{
	1 = "wait 3`nsetlang fr`nhelptext old`nprint helptext`npause`nwait 1`n$toOptions`n" + (Enter-Section 3) + "`n$back`nprint helptext`n$change`nquit";
	2 = "wait 3`nprint helptext`npause`nwait 1`n$toOptions`n$all`n$back`nprint helptext`nmenu`nwaitfor menu`nscreen2 options`nwait 1`n$all`n$back`nquit"
}
foreach ($n in 1, 2) {
	# la fecha se lee ya (FileInfo la lee la primera vez que se le pide, que seria despues de la pasada)
	$before = if (Test-Path $settings) { (Get-Item $settings).LastWriteTimeUtc } else { $null }
	$hash = if ($before) { (Get-FileHash $settings).Hash } else { "" }
	$s = "$repo\port\out\opciones_pasada_$n.txt"
	Set-Content -Encoding ascii $s ($head + "`n" + $passes[$n])
	& "$PSScriptRoot\devrun.ps1" -Script $s -Data $data -Timeout 180 -HlFile $HlFile | Select-String '^(helptext|pantalla|ERR|TIMEOUT|orden)' | ForEach-Object { "pasada ${n}: $($_.Line)" }
	if ($before) {
		$same = (Get-Item $settings).LastWriteTimeUtc -eq $before -and (Get-FileHash $settings).Hash -eq $hash
		"pasada ${n}: settings.json " + $(if ($same) { "sin escribir" } else { "escrito" })
	}
}
