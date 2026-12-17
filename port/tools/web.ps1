param([string]$Out = "port\out\web", [switch]$Release)
# Arma el juego web (anadido del port) en $Out: galaxy55.js (port/web.hxml), las paginas del sitio (index.html, play.html, site/)
# y res/ con su manifest.json (la lista que carga WebMain). Desde la raiz del repo: powershell -File port\tools\web.ps1 ; con la
# toolchain de ..\tools-portable. Para probarlo: un servidor estatico en $Out (python -m http.server), o el servidor Node con
# GALAXY55_WEB_DIR.
# -Release: en build\web (va en el repo como build\server.js: Katal no compila Haxe; katal:build lo copia a public\), con una
# copia .gz de los textos (nginx los sirve con gzip_static). build\server.js y build\web se hacen del mismo commit: el servidor
# rechaza un juego de otra version.
$ErrorActionPreference = "Stop"
# la toolchain de ..\tools-portable si esta (si no, haxe del PATH, con las librerias instaladas)
$toolEnv = "$PSScriptRoot\..\..\..\tools-portable\env.ps1"
if (Test-Path $toolEnv) { . $toolEnv }
if ($Release) { $Out = "build\web" }
$sw = [Diagnostics.Stopwatch]::StartNew()
& haxe port\web.hxml
if ($LASTEXITCODE -ne 0) { throw "haxe port\web.hxml: error" }
# la vista 3D de los kubes de la pagina /kubes (KubeView), aparte del juego: solo se carga al abrir un kube
& haxe port\kubeview.hxml
if ($LASTEXITCODE -ne 0) { throw "haxe port\kubeview.hxml: error" }
if (Test-Path $Out) {
	# la carpeta se rehace entera (no quedan archivos de una version anterior)
	if ($Release) { Remove-Item -Recurse -Force $Out }
}
New-Item -ItemType Directory -Force $Out | Out-Null
$full = (Resolve-Path $Out).Path
if ($full -ne (Resolve-Path "port\out\web").Path) { Copy-Item "port\out\web\galaxy55.js", "port\out\web\kubeview.js" $Out }
# la licencia de fflate (MIT), que va dentro de galaxy55.js
Copy-Item "port\web\vendor\fflate.LICENSE" $Out
# el icono de las paginas (el de galaxy55.com), en la raiz: los navegadores tambien piden /favicon.ico
Copy-Item "port\web\favicon.ico" $Out
# el sitio: index.html (presentacion en /, el juego en /play), play.html (la misma pagina, para las direcciones de antes y los
# servidores de ficheros sin mas) y lo comun (site/: estilo, textos, imagenes, fuente);
# galaxy55.js, kubeview.js, site.js, site.css, kubes.js y bar.js con ?v= y el principio de su sha-256: tras una version nueva, el navegador no usa los de antes
# (el servidor no deja entrar a un juego de otra version)
$utf8 = New-Object Text.UTF8Encoding $false
function Get-ShortHash([string]$path) { (Get-FileHash -Algorithm SHA256 $path).Hash.Substring(0, 12).ToLower() }
$vers = @{
	'"/galaxy55.js"' = '"/galaxy55.js?v=' + (Get-ShortHash "port\out\web\galaxy55.js") + '"'
	'"/kubeview.js"' = '"/kubeview.js?v=' + (Get-ShortHash "port\out\web\kubeview.js") + '"'
	'"/site/site.js"' = '"/site/site.js?v=' + (Get-ShortHash "port\web\site\site.js") + '"'
	'"/site/site.css"' = '"/site/site.css?v=' + (Get-ShortHash "port\web\site\site.css") + '"'
	'"/site/kubes.js"' = '"/site/kubes.js?v=' + (Get-ShortHash "port\web\site\kubes.js") + '"'
	'"/site/bar.js"' = '"/site/bar.js?v=' + (Get-ShortHash "port\web\site\bar.js") + '"'
}
$html = [IO.File]::ReadAllText((Resolve-Path "port\web\index.html").Path)
foreach ($k in $vers.Keys) { $html = $html.Replace($k, $vers[$k]) }
foreach ($page in "index.html", "play.html") { [IO.File]::WriteAllText((Join-Path $full $page), $html, $utf8) }
if (Test-Path "$Out\site") { Remove-Item -Recurse -Force "$Out\site" }
Copy-Item -Recurse "port\web\site" "$Out\site"
if (Test-Path "$Out\res") { Remove-Item -Recurse -Force "$Out\res" }
. "$PSScriptRoot\resources.ps1"
$names = @(Copy-GameRes -Dest "$Out\res")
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
