param([string]$Seeds = "1-100", [string]$Sizes = "1,2,3", [string]$Biomes = "", [switch]$Comets, [int]$Procs = 0,
	[string]$Label = "", [string]$Version = "", [string]$Events = "", [string]$Compare = "", [string]$Html = "", [string]$Skip = "BIDeadCity",
	[string]$Base = "", [switch]$NoBuild, [switch]$Open)
# Chiffrage de los planetas (anadido del port): lo que da cada tipo de planeta (hexalita, cargas, minerales, agua, lava, grutas,
# anomalias...) en muchos planetas, para equilibrarlos. Compila port/headless.hxml si algun .hx ha cambiado, reparte los planetas
# entre varios procesos (GenMain --chiffrage, Chiffrage.hx), junta sus lineas en un informe fechado (--chiffrage-informe) y lo
# guarda en port/dev/chiffrages/: chiffrage_FECHA_COMMIT[_ETIQUETA].json (los datos, con la fecha, el commit, la version del
# generador y los parametros) y el mismo nombre en .html: el informe para leer, un solo fichero que se abre con doble clic (el
# modelo port/dev/chiffrage.html con los datos dentro).
# Uso (desde la raiz del repositorio):
#   powershell -File port/dev/chiffrage.ps1                       100 planetas (semillas 1-100) de cada bioma y tamano
#   powershell -File port/dev/chiffrage.ps1 -Label antes          con una etiqueta en el nombre
#   powershell -File port/dev/chiffrage.ps1 -Label despues -Compare antes
#                                                                 y en el .html, lo que cambia respecto al ultimo informe "antes"
#   powershell -File port/dev/chiffrage.ps1 -Seeds 1-20 -Sizes 2 -Biomes BIHollows,BIAutumn
#   powershell -File port/dev/chiffrage.ps1 -Comets               y las cometas, aparte (su tamano: el de una cometa)
#   powershell -File port/dev/chiffrage.ps1 -Biomes BIHollows -Base global -Label trefonds-v2
#                                                                 mide solo lo que se ha cambiado (aqui los Treefonds) y toma
#                                                                 lo demas tal cual del ultimo informe "global" (mismas semillas
#                                                                 y tamanos si no se dan; y comparado con el si no hay -Compare)
#   powershell -File port/dev/chiffrage.ps1 -Html despues -Compare antes
#                                                                 sin medir: rehace el .html de un informe (comparado o no)
# -Skip B1,B2: biomas que no se miden (por defecto BIDeadCity, la Ciudad muerta, que se va a quitar; -Skip "" la mide).
# -Compare, -Base y -Html: un fichero .json o un trozo de su nombre (el mas reciente que lo lleve). -Procs N: procesos a la vez (por
# defecto, los nucleos menos uno); -Version N / -Events E1,E2: los de GenMain; -NoBuild: sin compilar; -Open: abre el .html.
$ErrorActionPreference = "Stop"
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
Set-Location $repo
# con Haxe/HashLink portables junto al repositorio (si existen); si no, haxe y hl deben estar en el PATH
$env1 = "$repo\..\tools-portable\env.ps1"
if (Test-Path $env1) { . $env1 }
$dir = "$repo\port\dev\chiffrages"
New-Item -ItemType Directory -Force $dir | Out-Null
$utf8 = New-Object Text.UTF8Encoding($false)

# un informe por su fichero o un trozo de su nombre (el mas reciente que lo lleve, sin contar $except)
function Find-Report([string]$what, [string]$except = "") {
	if (-not $what) { return $null }
	if (Test-Path $what) { return (Resolve-Path $what).Path }
	$f = Get-ChildItem "$dir\chiffrage_*.json" | Where-Object { $_.BaseName -like "*$what*" -and $_.FullName -ne $except } | Sort-Object Name -Descending | Select-Object -First 1
	if (-not $f) { throw "ningun informe en $dir con `"$what`"" }
	return $f.FullName
}

# el .html del informe: el modelo con los datos dentro (y los del informe comparado); "</" no puede cerrar el script
function Write-Html([string]$json, [string]$ref) {
	$tpl = [IO.File]::ReadAllText("$repo\port\dev\chiffrage.html", $utf8)
	$data = "var RAPPORT = " + [IO.File]::ReadAllText($json, $utf8).Replace("</", "<\/") + ";`nvar COMPARE = " +
		$(if ($ref) { [IO.File]::ReadAllText($ref, $utf8).Replace("</", "<\/") } else { "null" }) + ";"
	$out = [IO.Path]::ChangeExtension($json, ".html")
	[IO.File]::WriteAllText($out, $tpl.Replace("/*DONNEES*/", $data), $utf8)
	return $out
}

if ($Html) {
	$json = Find-Report $Html
	$out = Write-Html $json (Find-Report $Compare $json)
	Write-Host "informe: $out"
	if ($Open) { Start-Process $out }
	exit 0
}

# compilar si falta gen.hl o si algun .hx de sus rutas (headless.hxml) es mas nuevo
$hlFile = "$repo\port\out\gen.hl"
if (-not $NoBuild) {
	$need = -not (Test-Path $hlFile)
	if (-not $need) {
		$t = (Get-Item $hlFile).LastWriteTimeUtc
		if ((Get-Item "$repo\port\headless.hxml").LastWriteTimeUtc -gt $t) { $need = $true }
		$cps = Get-Content "$repo\port\headless.hxml" | Where-Object { $_ -match '^-cp\s+(.+)$' } | ForEach-Object { $Matches[1].Trim() }
		foreach ($cp in $cps) {
			if ($need) { break }
			if (-not (Test-Path "$repo\$cp")) { continue }
			if (Get-ChildItem -Recurse -File -Filter *.hx "$repo\$cp" | Where-Object { $_.LastWriteTimeUtc -gt $t } | Select-Object -First 1) { $need = $true }
		}
	}
	if ($need) {
		Write-Host "compilando port/headless.hxml"
		& haxe port\headless.hxml
		if ($LASTEXITCODE -ne 0) { throw "no compila port/headless.hxml" }
	}
}
$hl = (Get-Command hl).Source

# -Base: las mismas semillas y tamanos que el informe base (si no se dan), y comparado con el (si no hay -Compare)
$basePath = Find-Report $Base
if ($basePath) {
	$head = [IO.File]::ReadAllText($basePath, $utf8)
	if (-not $PSBoundParameters.ContainsKey("Seeds") -and $head -match '"semillas":"([^"]*)"') { $Seeds = $Matches[1] }
	if (-not $PSBoundParameters.ContainsKey("Sizes") -and $head -match '"tamanos":"([^"]*)"') { $Sizes = $Matches[1] }
	if (-not $Compare) { $Compare = $basePath }
	$head = $null
}
$common = @("--seeds", $Seeds, "--sizes", $Sizes)
if ($Biomes) { $common += @("--biomes", $Biomes) }
if ($Skip) { $common += @("--sin", $Skip) }
if ($Comets) { $common += @("--cometas", "1") }
if ($Version) { $common += @("--version", $Version) }
if ($Events) { $common += @("--events", $Events) }
$total = [int](& $hl $hlFile --chiffrage @common --contar 1 | Select-Object -Last 1)
if ($total -le 0) { throw "ningun planeta con esos parametros" }
if ($Procs -le 0) { $Procs = [Math]::Max(1, [Environment]::ProcessorCount - 1) }
$Procs = [Math]::Min($Procs, $total)

$commit = (& git rev-parse --short HEAD).Trim()
$branch = (& git rev-parse --abbrev-ref HEAD).Trim()
$dirty = @(& git status --porcelain --untracked-files=no).Count -gt 0
$start = Get-Date
$stamp = $start.ToString("yyyy-MM-dd_HHmm")
$safe = ($Label -replace '[^A-Za-z0-9._-]', '-')
$name = "chiffrage_${stamp}_$commit" + ($(if ($safe) { "_$safe" } else { "" }))
$tmp = "$repo\port\out\chiffrage_tmp"
if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
New-Item -ItemType Directory -Force $tmp | Out-Null

Write-Host "chiffrage: $total planetas en $Procs procesos (commit $commit$(if ($dirty) { ' con cambios sin commit' }), $branch)"
$q = { param($s) "`"$s`"" }
$jobs = @()
for ($i = 0; $i -lt $Procs; $i++) {
	$a = @((& $q $hlFile), "--chiffrage") + ($common | ForEach-Object { & $q $_ }) + @("--parte", "$i/$Procs", "--salida", (& $q "$tmp\parte_$i.jsonl"))
	$p = Start-Process -FilePath $hl -ArgumentList $a -NoNewWindow -PassThru -RedirectStandardOutput "$tmp\out_$i.txt" -RedirectStandardError "$tmp\err_$i.txt"
	# sin leer Handle al empezar, ExitCode se queda vacio al acabar (Start-Process -PassThru)
	$null = $p.Handle
	$jobs += $p
}
# progreso: lineas escritas por las partes
function Count-Done {
	$n = 0
	foreach ($f in Get-ChildItem "$tmp\parte_*.jsonl" -ErrorAction SilentlyContinue) {
		try {
			$fs = New-Object IO.FileStream($f.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
			$sr = New-Object IO.StreamReader($fs)
			while ($null -ne $sr.ReadLine()) { $n++ }
			$sr.Close()
		} catch {}
	}
	return $n
}
while (@($jobs | Where-Object { -not $_.HasExited }).Count -gt 0) {
	Start-Sleep -Seconds 2
	$done = Count-Done
	$el = ((Get-Date) - $start).TotalSeconds
	$eta = if ($done -gt 0) { [int]($el * ($total - $done) / $done) } else { 0 }
	Write-Host -NoNewline ("`r  {0} / {1} planetas  {2} s  (quedan ~{3} s)   " -f $done, $total, [int]$el, $eta)
}
Write-Host ""
$failed = @($jobs | Where-Object { $_.ExitCode -ne 0 })
foreach ($i in 0..($Procs - 1)) {
	$e = Get-Content "$tmp\err_$i.txt" -ErrorAction SilentlyContinue
	$o = Get-Content "$tmp\out_$i.txt" -ErrorAction SilentlyContinue
	if ($e -or $o) { Write-Host "parte ${i}:"; $o; $e }
}
if ($failed.Count -gt 0) { throw "$($failed.Count) procesos han fallado" }

$secs = [int]((Get-Date) - $start).TotalSeconds
$meta = [ordered]@{
	fecha = $start.ToString("yyyy-MM-ddTHH:mm:ss"); commit = $commit; rama = $branch; sucio = $dirty; etiqueta = $Label
	semillas = $Seeds; tamanos = $Sizes; biomas = $(if ($Biomes) { $Biomes } else { "todos" }); sin = $Skip; cometas = [bool]$Comets
	version = $Version; eventos = $Events; procesos = $Procs; duracion_s = $secs; planetas = $total; fichero = "$name.json"; base = $(if ($basePath) { Split-Path $basePath -Leaf } else { "" })
}
[IO.File]::WriteAllText("$tmp\meta.json", ($meta | ConvertTo-Json -Compress), $utf8)
$parts = @(Get-ChildItem "$tmp\parte_*.jsonl" | ForEach-Object { $_.FullName })
$baseArg = @()
if ($basePath) { $baseArg = @("--base", $basePath) }
& $hl $hlFile --chiffrage-informe --salida "$dir\$name.json" --meta "$tmp\meta.json" @baseArg @parts
$code = $LASTEXITCODE
Remove-Item -Recurse -Force $tmp
if (-not (Test-Path "$dir\$name.json")) { exit $code }
$out = Write-Html "$dir\$name.json" (Find-Report $Compare "$dir\$name.json")
Write-Host "datos:   port/dev/chiffrages/$name.json ($secs s)"
Write-Host "informe: port/dev/chiffrages/$name.html (abrirlo con doble clic)"
if ($Open) { Start-Process $out }
if ($code -ne 0) { exit $code }
