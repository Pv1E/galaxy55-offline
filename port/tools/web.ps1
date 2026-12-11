param([string]$Out = "port\out\web", [switch]$Release)
# Arma el juego web (anadido del port) en $Out: galaxy55.js (port/web.hxml), las paginas del sitio (index.html, play.html, site/)
# y res/ con su manifest.json (la lista que carga WebMain). Desde la raiz del repo: powershell -File port\tools\web.ps1 ; con la
# toolchain de ..\tools-portable. Para probarlo: un servidor estatico en $Out (python -m http.server), o el servidor Node con
# GALAXY55_WEB_DIR.
# -Release: en build\web (va en el repo como build\server.js: Katal no compila Haxe; katal:build lo copia a public\), con una
# copia .gz de los textos (nginx los sirve con gzip_static). build\server.js y build\web se hacen del mismo commit: el servidor
# rechaza un juego de otra version.
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\..\..\..\tools-portable\env.ps1"
if ($Release) { $Out = "build\web" }
$sw = [Diagnostics.Stopwatch]::StartNew()
& haxe port\web.hxml
if ($LASTEXITCODE -ne 0) { throw "haxe port\web.hxml: error" }
if (Test-Path $Out) {
	# la carpeta se rehace entera (no quedan archivos de una version anterior)
	if ($Release) { Remove-Item -Recurse -Force $Out }
}
New-Item -ItemType Directory -Force $Out | Out-Null
$full = (Resolve-Path $Out).Path
if ($full -ne (Resolve-Path "port\out\web").Path) { Copy-Item "port\out\web\galaxy55.js" $Out }
# el sitio: presentacion (index.html), la pagina del juego (play.html) y lo comun (site/: estilo, textos, imagenes, fuente)
Copy-Item "port\web\index.html", "port\web\play.html" $Out
if (Test-Path "$Out\site") { Remove-Item -Recurse -Force "$Out\site" }
Copy-Item -Recurse "port\web\site" "$Out\site"
if (Test-Path "$Out\res") { Remove-Item -Recurse -Force "$Out\res" }
. "$PSScriptRoot\resources.ps1"
$names = @(Copy-GameRes -Dest "$Out\res")
$utf8 = New-Object Text.UTF8Encoding $false
[IO.File]::WriteAllText((Join-Path $full "res\manifest.json"), (ConvertTo-Json -Compress @($names)), $utf8)
if ($Release) {
	Get-ChildItem $Out -Recurse -File -Include *.js, *.css, *.html, *.json | ForEach-Object {
		$src = [IO.File]::OpenRead($_.FullName)
		$dst = [IO.File]::Create($_.FullName + ".gz")
		$gz = New-Object IO.Compression.GZipStream($dst, [IO.Compression.CompressionLevel]::Optimal)
		$src.CopyTo($gz)
		$gz.Dispose(); $dst.Dispose(); $src.Dispose()
	}
}
Write-Output ("web: {0} recursos, {1:N1} s -> {2}" -f $names.Count, $sw.Elapsed.TotalSeconds, $Out)
