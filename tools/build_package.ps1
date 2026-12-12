# Baut das Windows-Paket (eine .exe, ohne Modelle) nach build/ und packt es als ZIP.
# Braucht die Godot-Export-Vorlagen (Editor: Projekt > Export > Vorlagen verwalten, oder tools/install_export_templates.ps1).
$root = Split-Path -Parent $PSScriptRoot
$g = (Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot_v4*_console.exe" | Select-Object -First 1).FullName
New-Item -ItemType Directory -Force "$root\build" | Out-Null
& $g --headless --path "$root" --export-release "Windows Client" "$root\build\TheValleyThatRemembers.exe"
if (-not (Test-Path "$root\build\TheValleyThatRemembers.exe")) { "EXPORT FAILED (Export-Vorlagen installiert?)"; exit 1 }
Copy-Item "$root\docs\koop-testen.md" "$root\build\ANLEITUNG.md" -Force
$zip = "$root\build\TheValleyThatRemembers.zip"
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path "$root\build\TheValleyThatRemembers.exe", "$root\build\ANLEITUNG.md" -DestinationPath $zip
"OK: $zip ({0:N0} MB)" -f ((Get-Item $zip).Length / 1MB)
