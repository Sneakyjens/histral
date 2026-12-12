# Netz-Test: startet einen Host und einen Client (zwei Godot-Prozesse, headless) und prueft beide Ergebnisse.
# Aufruf: powershell -File tools/test_net.ps1
$root = Split-Path -Parent $PSScriptRoot
$g = (Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot_v4*_console.exe" | Select-Object -First 1).FullName
$port = 7793
$hostOut = "$env:TEMP\fight_host.txt"; $clientOut = "$env:TEMP\fight_client.txt"
$null = $null
$h = Start-Process -FilePath $g -ArgumentList @("--headless", "--path", "`"$root`"", "res://tests/coopfight_test.tscn", "--", "role=host", "port=$port") -RedirectStandardOutput $hostOut -PassThru -NoNewWindow
Start-Sleep -Seconds 3
$c = Start-Process -FilePath $g -ArgumentList @("--headless", "--path", "`"$root`"", "res://tests/coopfight_test.tscn", "--", "role=client", "port=$port") -RedirectStandardOutput $clientOut -PassThru -NoNewWindow
$null = $h.Handle; $null = $c.Handle  # Handle halten, damit ExitCode lesbar bleibt
$h.WaitForExit(60000) | Out-Null; $c.WaitForExit(30000) | Out-Null
if (-not $h.HasExited) { Stop-Process -Id $h.Id -Force }
if (-not $c.HasExited) { Stop-Process -Id $c.Id -Force }
Get-Content $hostOut, $clientOut | Where-Object { $_ -match "PASS|FAIL|RESULT|ERROR" }
if ($h.ExitCode -ne 0 -or $c.ExitCode -ne 0) { "FIGHT TEST FAILED (host=$($h.ExitCode) client=$($c.ExitCode))"; exit 1 } else { "FIGHT TEST OK" }
