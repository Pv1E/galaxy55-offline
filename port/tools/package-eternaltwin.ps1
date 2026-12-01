param([Parameter(Mandatory)][string]$Version, [string]$Out = "port\out\eternaltwin")
# Arma el zip del servidor de Eternaltwin (Node.js y PostgreSQL, port/eternaltwin/README.md): server.js recien compilado,
# package.json, package-lock.json, README.md, LICENSE y NOTICE, en una carpeta galaxy55-server. Sin node_modules: en el servidor,
# npm ci --omit=dev.
# Uso (desde la raiz del repo, con haxe y las librerias format y hxnodejs):
#   powershell -File port\tools\package-eternaltwin.ps1 -Version 1.0
$ErrorActionPreference = "Stop"
& haxe port\server_node.hxml
if ($LASTEXITCODE -ne 0) { throw "haxe port\server_node.hxml ha fallado" }
$out = Join-Path (Get-Location).Path $Out
$dir = Join-Path $out "galaxy55-server"
if (Test-Path $dir) { Remove-Item -Recurse -Force $dir }
New-Item -ItemType Directory -Force $dir | Out-Null
foreach ($f in "server.js", "package.json", "package-lock.json", "README.md") { Copy-Item "port\eternaltwin\$f" $dir }
Copy-Item "LICENSE", "NOTICE" $dir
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
