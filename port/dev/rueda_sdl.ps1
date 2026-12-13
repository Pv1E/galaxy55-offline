param([switch]$Antes, [int]$Timeout = 180)
# Rueda de verdad por SDL3 (Windows): lanza port/dev/rueda_sdl.txt con devrun.ps1 y, en cada fase (la captura rueda_sdl_N es su
# senal), manda a la ventana del juego mensajes WM_MOUSEWHEEL con trozos de muesca, como un trackpad, un Magic Mouse o una rueda sin
# muescas. SDL los pasa por el mismo SDL_SendMouseWheel que la rueda de un Mac. Lo esperado esta en rueda_sdl.txt.
# -Antes: quita el modo entero de SDL (la variable de entorno puede mas que SDL_SetHint), como antes del arreglo.
# Necesita haber compilado port/game.hxml. Abre una sola ventana de prueba (minimizada, sin el foco).
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$out = "$repo\port\out\rueda_sdl_out.txt"
$shots = "$repo\port\out\rueda_sdl"
if (Test-Path $shots) { Remove-Item -Recurse -Force $shots }
New-Item -ItemType Directory -Force $shots | Out-Null
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class RuedaSdl {
	delegate bool EnumProc(IntPtr h, IntPtr p);
	[DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr p);
	[DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
	[DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
	[DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
	/** la ventana del juego (clase SDL_app de SDL3) del proceso pid */
	public static IntPtr Find(uint pid) {
		IntPtr found = IntPtr.Zero;
		EnumWindows(delegate(IntPtr h, IntPtr p) {
			uint q;
			GetWindowThreadProcessId(h, out q);
			var sb = new StringBuilder(64);
			GetClassName(h, sb, 64);
			if( q == pid && sb.ToString() == "SDL_app" ) { found = h; return false; }
			return true;
		}, IntPtr.Zero);
		return found;
	}
	/** WM_MOUSEWHEEL: delta en la palabra alta de wParam (120 = una muesca, < 0 = hacia el jugador, hacia abajo) */
	public static bool Wheel(IntPtr h, int delta) {
		return PostMessage(h, 0x020A, new IntPtr(unchecked((delta & 0xFFFF) << 16)), IntPtr.Zero);
	}
}
"@
$job = Start-Job -ScriptBlock {
	param($devrun, $repo, $out, $shots, $timeout, $antes)
	if ($antes -eq $true) { $env:SDL_MOUSE_INTEGER_MODE = "0" }
	& $devrun -Script port/dev/rueda_sdl.txt -Data "$repo\port\out\testdata_rueda_sdl" -OutFile $out -Shots $shots -Timeout $timeout
} -ArgumentList "$PSScriptRoot\devrun.ps1", $repo, $out, $shots, $Timeout, $Antes.IsPresent
# fases de rueda_sdl.txt: trozos de muesca (120) que se mandan en cada una
$phases = @(
	@(-30, -30, -30, -30),
	@(-120, -120, -120),
	@(-15, -30, -45, -75, -60, -15),
	@(30, 30, 30, 30)
)
$deadline = (Get-Date).AddSeconds($Timeout)
$hwnd = [IntPtr]::Zero
for ($i = 0; $i -lt $phases.Count; $i++) {
	$signal = "$shots\rueda_sdl_$($i + 1).png"
	while (-not (Test-Path $signal) -and $job.State -eq "Running" -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 200 }
	if (-not (Test-Path $signal)) { "fase $($i + 1): el juego no llego"; break }
	if ($hwnd -eq [IntPtr]::Zero) {
		$p = Get-CimInstance Win32_Process | Where-Object { ($_.Name -eq "galaxy55.exe" -or $_.Name -eq "hl.exe") -and $_.CommandLine -like "*rueda_sdl.txt*" } | Select-Object -First 1
		if ($p) { $hwnd = [RuedaSdl]::Find([uint32]$p.ProcessId) }
		if ($hwnd -eq [IntPtr]::Zero) { "no se encuentra la ventana del juego"; break }
	}
	"fase $($i + 1): WM_MOUSEWHEEL " + ($phases[$i] -join " ")
	foreach ($d in $phases[$i]) {
		[void][RuedaSdl]::Wheel($hwnd, $d)
		Start-Sleep -Milliseconds 30
	}
}
Receive-Job -Wait -AutoRemoveJob $job | Where-Object { $_ -match '^(inv|ruedas|waitfor|ERR|ERROR|TIMEOUT)' } | ForEach-Object { $_ -replace '^inv: .*  casilla=', 'casilla=' }
