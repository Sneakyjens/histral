# Prueft das Godot-Projekt auf Skript- und Szenenfehler (ohne Fenster).
# Manuell:  powershell -File tools/check.ps1
# Als Hook: liest das JSON von Claude Code auf stdin und prueft nur bei .gd/.tscn/.tres/.godot-Dateien.
# Exit 0 = alles ok, Exit 2 = Fehler gefunden (Meldung auf stderr).

# "Continue", weil PowerShell 5.1 Godots Fehlerausgabe sonst als Absturz wertet
$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot

# Hook-Modus: nur Godot-Dateien prüfen
if ([Console]::IsInputRedirected) {
    $raw = [Console]::In.ReadToEnd()
    if ($raw.Trim()) {
        try {
            $payload = $raw | ConvertFrom-Json
            $file = $payload.tool_input.file_path
            if ($file -and ($file -notmatch '\.(gd|tscn|tres|godot)$')) { exit 0 }
        } catch { }
    }
}

# Godot finden: Umgebungsvariable GODOT, sonst PATH, sonst winget-Ordner
$godot = $env:GODOT
if (-not $godot) {
    $cmd = Get-Command godot_console -ErrorAction SilentlyContinue
    if ($cmd) { $godot = $cmd.Source }
}
if (-not $godot) {
    $godot = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot_v4*_console.exe" -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $godot) {
    [Console]::Error.WriteLine("check.ps1: Godot nicht gefunden (Umgebungsvariable GODOT setzen).")
    exit 2
}

# 1) Importieren (lädt alle Ressourcen und Skripte), 2) Hauptszene kurz laufen lassen
$out = @()
$out += & $godot --headless --path $root --import 2>&1 | ForEach-Object { "$_" }
$out += & $godot --headless --path $root --quit-after 30 2>&1 | ForEach-Object { "$_" }
$out += & $godot --headless --path $root --quit-after 60 res://scenes/main3d.tscn 2>&1 | ForEach-Object { "$_" }

$errors = $out | Where-Object { $_ -match 'SCRIPT ERROR|Parse Error|ERROR:|Failed to load' -and $_ -notmatch 'resources still in use' }
if ($errors) {
    [Console]::Error.WriteLine("Godot-Pruefung: Fehler gefunden`n" + ($errors -join "`n"))
    exit 2
}
Write-Output "Godot-Pruefung: ok"
exit 0
