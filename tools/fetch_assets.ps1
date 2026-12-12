# Laedt die CC0-Grafikdateien fuer die 3D-Szene nach assets/ (Poly Haven, Quaternius).
# Aufruf: powershell -File tools/fetch_assets.ps1
# Schon vorhandene Dateien werden uebersprungen. Quellen und Lizenzen: assets/LICENSES.md
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$ua = "histral-dev-fetch"
$api = "https://api.polyhaven.com/files"

function Get-File($url, $target) {
    if (Test-Path $target) { return }
    New-Item -ItemType Directory -Force (Split-Path -Parent $target) | Out-Null
    Invoke-WebRequest -Uri $url -OutFile $target -UserAgent $ua
    "  geladen: $target ({0:N1} MB)" -f ((Get-Item $target).Length / 1MB)
}

# Texturen (1k): Farbe, Normalen (OpenGL), Rauheit
$textures = "forrest_ground_01", "rough_plaster_broken", "weathered_planks", "cobblestone_floor_01", "aerial_grass_rock"
foreach ($id in $textures) {
    "Textur $id"
    $files = Invoke-RestMethod -Uri "$api/$id" -UserAgent $ua
    $maps = @{ "diff" = $files.Diffuse; "nor" = $files.nor_gl; "rough" = $files.Rough }
    foreach ($key in $maps.Keys) {
        $entry = $maps[$key].'1k'.jpg
        Get-File $entry.url "$root\assets\polyhaven\textures\$id\${id}_${key}_1k.jpg"
    }
}

# Himmel (2k HDR)
"HDRI kloofendal_48d_partly_cloudy_puresky"
$sky = Invoke-RestMethod -Uri "$api/kloofendal_48d_partly_cloudy_puresky" -UserAgent $ua
Get-File $sky.hdri.'2k'.hdr.url "$root\assets\polyhaven\hdri\kloofendal_48d_partly_cloudy_puresky_2k.hdr"

# Animationen und Figuren (Standard-Stufen, CC0)
function Get-Pack($name, $url) {
    "Quaternius $name"
    $final = "$root\assets\quaternius\$name"
    if (Test-Path $final) { return }
    $zip = "$root\assets\quaternius\$name.zip"
    Get-File $url $zip
    $tmp = "$root\assets\quaternius\_extract"
    Expand-Archive -Path $zip -DestinationPath $tmp
    Move-Item -LiteralPath (Get-ChildItem $tmp -Directory | Select-Object -First 1).FullName $final
    Remove-Item -Recurse -Force $tmp
    Remove-Item $zip
    # Blender/FBX stoeren den Godot-Import und werden nicht gebraucht
    Get-ChildItem -LiteralPath $final -Recurse -File | Where-Object { $_.Extension -in ".blend", ".fbx" } | Remove-Item -Force
}
Get-Pack "ual1_standard" "https://opengameart.org/sites/default/files/universal_animation_librarystandard.zip"
# Modelle (1k, glTF mit Texturen). Bewusst keine Baeume: die Poly-Haven-Baeume sind hunderte MB gross.
$models = "tree_stump_01", "tree_stump_02", "dead_tree_trunk_02", "boulder_01", "rock_07", "rock_09", "rock_moss_set_01",
    "stone_01", "fern_02", "wooden_barrels_01", "wine_barrel_01", "wooden_crate_01", "wooden_crate_02",
    "wooden_bucket_01", "wooden_lantern_01", "painted_wooden_bench"
foreach ($id in $models) {
    "Modell $id"
    $files = Invoke-RestMethod -Uri "$api/$id" -UserAgent $ua
    $gltf = $files.gltf.'1k'.gltf
    $dir = "$root\assets\polyhaven\models\$id"
    Get-File $gltf.url "$dir\$id.gltf"
    foreach ($inc in $gltf.include.PSObject.Properties) {
        Get-File $inc.Value.url "$dir\$($inc.Name)"
    }
}
"fertig"
