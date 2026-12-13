param(
	[string]$Script = "port/dev/ui_fit.txt,port/dev/ui_fit_menus.txt",
	[string]$Langs = "es,en,fr",
	[string]$Sizes = "1280x720,1920x1080,1366x768,1024x768,1280x1024,800x600,2560x1080",
	[int]$Jobs = 3,
	[int]$Timeout = 900,
	[switch]$Shots,
	[string]$Out = "port/out/ui_fit",
	[string]$HlFile = "port/out/galaxy55.hl",
	[int]$Port = 56100
)
# Lo que se sale de su sitio en la interfaz (orden uifit, UiFit.hx), en cada idioma y en cada tamano de ventana: lanza los
# guiones de -Script (port/dev/ui_fit.txt y ui_fit_menus.txt, a la vez) una vez por idioma y tamano, con "winsize" delante y
# --lang=, cada uno con una carpeta de datos nueva (con unos servidores guardados de nombre largo para Multijugador). Necesita
# haber compilado port/game.hxml.
#   powershell -File port/dev/ui_fit.ps1                         todo (3 idiomas x 7 tamanos, -Jobs a la vez)
#   powershell -File port/dev/ui_fit.ps1 -Langs fr -Sizes 1024x768 -Shots   uno solo, con una captura por "uifit"
#   powershell -File port/dev/ui_fit.ps1 -Script "port/dev/ui_fit_mp_host.txt,port/dev/ui_fit_mp_guest.txt"   multijugador:
#                                                                varios guiones a la vez por idioma y tamano, "%PORT%" = un puerto
#                                                                distinto en cada vez (desde -Port)
# Salida en -Out: LANG_TAMANO.txt (lo que dijo el juego; LANG_TAMANO.N.txt los demas guiones) y summary.txt: por pantalla, cada
# problema con los idiomas y tamanos en los que sale ("todos" si sale en todos); con -Shots, las capturas en
# -Out/LANG_TAMANO/NOMBRE.png. -HlFile: el .hl que se lanza.
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
Set-Location $repo
New-Item -ItemType Directory -Force $Out | Out-Null
$outDir = (Resolve-Path $Out).Path
$servers = '{"servers":[{"name":"Serveur de la Galaxie lointaine","host":"galaxie-lointaine.example.org","port":55055},{"name":"WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW","host":"192.168.100.200","port":65535},{"name":"Base Alfa","host":"127.0.0.1","port":55301},{"name":"Colonie","host":"10.0.0.5","port":55055},{"name":"Cinquieme","host":"10.0.0.6","port":55055}]}'
$runs = @()
foreach ($l in $Langs.Split(",")) { foreach ($s in $Sizes.Split(",")) { $runs += @{ lang = $l.Trim(); size = $s.Trim() } } }
$scripts = @($Script.Split(",") | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" })
$dataRoot = "$env:TEMP\g55uifit\" + (Split-Path $outDir -Leaf)
$procs = @()
$k = 0
foreach ($r in $runs) {
	$tag = "$($r.lang)_$($r.size)"
	$wh = $r.size.Split("x")
	$shotDir = ""
	if ($Shots) { $shotDir = "$outDir\$tag"; New-Item -ItemType Directory -Force $shotDir | Out-Null }
	while (@($procs | Where-Object { -not $_.HasExited }).Count -ge $Jobs * $scripts.Count) { Start-Sleep -Milliseconds 500 }
	for ($i = 0; $i -lt $scripts.Count; $i++) {
		$data = "$dataRoot\$tag.$i"
		if (Test-Path $data) { Remove-Item -Recurse -Force $data }
		New-Item -ItemType Directory -Force "$data\Galaxy55" | Out-Null
		[IO.File]::WriteAllText("$data\Galaxy55\multijoueur.json", $servers)
		$lines = @("winsize $($wh[0]) $($wh[1])", "wait 5")
		foreach ($line in Get-Content $scripts[$i]) {
			$lines += $line.Replace("%PORT%", "" + ($Port + $k))
			if ($Shots -and $line -match '^uifit (\S+)') { $lines += "shot $($Matches[1])" }
		}
		$tmp = "$data\ui_fit.txt"
		[IO.File]::WriteAllLines($tmp, $lines)
		$of = if ($i -eq 0) { "$outDir\$tag.txt" } else { "$outDir\$tag.$i.txt" }
		$a = @("-NoProfile", "-File", "$repo\port\dev\devrun.ps1", "-Script", $tmp, "-Timeout", $Timeout, "-Data", $data, "-Extra", "--lang=$($r.lang)", "-OutFile", $of, "-HlFile", $HlFile)
		if ($shotDir) { $a += @("-Shots", $shotDir) }
		$procs += Start-Process powershell -ArgumentList $a -PassThru -WindowStyle Hidden
	}
	$k++
	"lanzado $tag"
}
$procs | Wait-Process
# resumen: por pantalla, cada problema con donde sale
$byScreen = [ordered]@{}
$all = @($runs | ForEach-Object { "$($_.lang)_$($_.size)" })
foreach ($tag in $all) {
	foreach ($f in @(Get-ChildItem "$outDir\$tag.txt", "$outDir\$tag.*.txt" -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch '\.err\.txt$' } | ForEach-Object { $_.FullName })) {
	$screen = $null
	foreach ($line in Get-Content $f -Encoding UTF8) {
		if ($line -match '^uifit (\S+) \(') { $screen = $Matches[1]; if (-not $byScreen.Contains($screen)) { $byScreen[$screen] = [ordered]@{} }; continue }
		if ($line -match '^(ERROR|orden desconocida|waitfor .*no llego|button: no hay|buttonk: no hay|rowfocus: no hay)') { $k = "!! $line"; if (-not $byScreen.Contains("_guion")) { $byScreen["_guion"] = [ordered]@{} }; if (-not $byScreen["_guion"].Contains($k)) { $byScreen["_guion"][$k] = @() }; $byScreen["_guion"][$k] += $tag; continue }
		if ($screen -and $line -match '^  (.*)$') {
			# las posiciones cambian con el tamano de la ventana (lo que se pega a sus bordes): se agrupan sin ellas
			$k = $Matches[1] -replace '-?\d+,-?\d+ \d+x\d+', '#' -replace '(izq|der|arriba|abajo) \d+', '$1 #'
			if (-not $byScreen[$screen].Contains($k)) { $byScreen[$screen][$k] = @() }
			$byScreen[$screen][$k] += $tag
		}
	}
	}
}
$sum = @()
foreach ($screen in $byScreen.Keys) {
	$p = $byScreen[$screen]
	if ($p.Count -eq 0) { continue }
	$sum += "== $screen"
	foreach ($k in $p.Keys) {
		$where = @($p[$k] | Select-Object -Unique)
		$w = if ($where.Count -eq $all.Count) { "todos" } else { $where -join " " }
		$sum += "  $k   [$w]"
	}
}
if ($sum.Count -eq 0) { $sum = @("todo OK") }
[IO.File]::WriteAllLines("$outDir\summary.txt", $sum, [Text.UTF8Encoding]::new($false))
"resumen: $outDir\summary.txt ($($sum.Count) lineas)"
