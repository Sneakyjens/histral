# Laedt die Godot-Export-Vorlagen (ca. 1 GB, offizielle Godot-Releases auf GitHub) und installiert sie.
$ver = "4.7.2-stable"
$url = "https://github.com/godotengine/godot-builds/releases/download/$ver/Godot_v$ver" + "_export_templates.tpz"
$tmp = "$env:TEMP\godot_templates.tpz"
Invoke-WebRequest -Uri $url -OutFile $tmp
$dest = "$env:APPDATA\Godot\export_templates\4.7.2.stable"
New-Item -ItemType Directory -Force $dest | Out-Null
$zip = "$env:TEMP\godot_templates.zip"; Copy-Item $tmp $zip -Force
Expand-Archive -Path $zip -DestinationPath "$env:TEMP\godot_templates" -Force
Copy-Item "$env:TEMP\godot_templates\templates\*" $dest -Recurse -Force
"Installiert in $dest"
