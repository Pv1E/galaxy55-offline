param([Parameter(Mandatory)][string]$Version, [string]$Out = "port\out\eternaltwin")
# Arma el zip del servidor de Eternaltwin (Node.js y PostgreSQL, port/eternaltwin/README.md): build/server.js y build/web (el
# juego del navegador) recien hechos, package.json, package-lock.json, README.md, LICENSE y NOTICE, en una carpeta
# galaxy55-server. Sin node_modules: en el servidor, npm ci --omit=dev. Con Katal (el desplegador de Eternaltwin) no hace falta:
# despliega el repo, con build/server.js y build/web dentro (los dos se rehacen aqui: commitearlos).
# Uso (desde la raiz del repo, con haxe y las librerias format y hxnodejs):
#   powershell -File port\tools\package-eternaltwin.ps1 -Version 1.1
$ErrorActionPreference = "Stop"
& haxe port\server_node.hxml
if ($LASTEXITCODE -ne 0) { throw "haxe port\server_node.hxml ha fallado" }
& powershell -NoProfile -File "$PSScriptRoot\web.ps1" -Release
if ($LASTEXITCODE -ne 0) { throw "web.ps1 -Release ha fallado" }
$out = Join-Path (Get-Location).Path $Out
$dir = Join-Path $out "galaxy55-server"
if (Test-Path $dir) { Remove-Item -Recurse -Force $dir }
New-Item -ItemType Directory -Force (Join-Path $dir "build") | Out-Null
Copy-Item "build\server.js" (Join-Path $dir "build")
Copy-Item -Recurse "build\web" (Join-Path $dir "build\web")
Copy-Item "package.json", "package-lock.json", "port\eternaltwin\README.md", "LICENSE", "NOTICE" $dir
$zip = Join-Path $out "galaxy55-server-node-v$Version.zip"
if (Test-Path $zip) { [IO.File]::Delete($zip) }
# rutas con / (CreateFromDirectory de Windows PowerShell 5.1 las guarda con \): como New-Zip de package.ps1
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = (Resolve-Path $out).Path.TrimEnd("\") + "\"
$za = [IO.Compression.ZipFile]::Open($zip, "Create")
try {
	foreach ($f in Get-ChildItem $dir -Recurse -File) {
		$name = $f.FullName.Substring($root.Length).Replace("\", "/")
		[void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($za, $f.FullName, $name, "Optimal")
	}
} finally { $za.Dispose() }
Get-Item $zip | ForEach-Object { "{0}  {1:N0} bytes" -f $_.Name, $_.Length }
