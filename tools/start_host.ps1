# Koop-Host starten (du hostest, KI laeuft bei dir). Optional: -Name "Tom" -Port 7777
param([string]$Name = "Host", [int]$Port = 7777)
$root = Split-Path -Parent $PSScriptRoot
$g = (Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot_v4*_win64.exe" | Where-Object { $_.Name -notmatch "console" } | Select-Object -First 1).FullName
& $g --path "$root" --rendering-method forward_plus res://scenes/main3d.tscn -- host "name=$Name" "port=$Port"
