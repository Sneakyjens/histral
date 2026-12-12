# Koop-Client starten: -HostAddress ist die Tailscale-IP (100.x.y.z) oder Adresse des Hosts. Optional: -Name "Anna" -Port 7777
param([Parameter(Mandatory = $true)][string]$HostAddress, [string]$Name = "Player", [int]$Port = 7777)
$root = Split-Path -Parent $PSScriptRoot
$g = (Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot_v4*_win64.exe" | Where-Object { $_.Name -notmatch "console" } | Select-Object -First 1).FullName
& $g --path "$root" --rendering-method forward_plus res://scenes/main3d.tscn -- "join=$HostAddress" "name=$Name" "port=$Port"
