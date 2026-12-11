param([string]$Out = "port\out\web")
# Arma el juego web (anadido del port) en $Out: galaxy55.js (port/web.hxml), las paginas del sitio (index.html, play.html, site/)
# y res/ con su manifest.json (la lista que carga WebMain). Desde la raiz del repo: powershell -File port\tools\web.ps1 ; con la toolchain de ..\tools-portable.
# Para probarlo: un servidor estatico en $Out (python -m http.server), o el servidor Node con GALAXY55_WEB_DIR.
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\..\..\..\tools-portable\env.ps1"
$sw = [Diagnostics.Stopwatch]::StartNew()
New-Item -ItemType Directory -Force $Out | Out-Null
& haxe port\web.hxml
if ($LASTEXITCODE -ne 0) { throw "haxe port\web.hxml: error" }
# el sitio: presentacion (index.html), la pagina del juego (play.html) y lo comun (site/: estilo, textos, imagenes, fuente)
Copy-Item "port\web\index.html", "port\web\play.html" $Out
if (Test-Path "$Out\site") { Remove-Item -Recurse -Force "$Out\site" }
Copy-Item -Recurse "port\web\site" "$Out\site"
if (Test-Path "$Out\res") { Remove-Item -Recurse -Force "$Out\res" }
. "$PSScriptRoot\resources.ps1"
$names = @(Copy-GameRes -Dest "$Out\res")
$utf8 = New-Object Text.UTF8Encoding $false
[IO.File]::WriteAllText((Join-Path (Resolve-Path $Out) "res\manifest.json"), (ConvertTo-Json -Compress @($names)), $utf8)
Write-Output ("web: {0} recursos, {1:N1} s -> {2}" -f $names.Count, $sw.Elapsed.TotalSeconds, $Out)
