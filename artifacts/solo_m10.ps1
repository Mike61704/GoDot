$repo = 'C:/Users/Mike6/source/voxelgodot'
$G = 'C:/Users/Mike6/Tools/Godot/Godot_v4.7.2-stable_mono_win64/Godot_v4.7.2-stable_mono_win64_console.exe'
Set-Location $repo
& $G --headless --path $repo --import *> artifacts/solo_import.log
"IMPORT_RC=$LASTEXITCODE"
if ($LASTEXITCODE -ne 0) { exit 2 }
$env:GODOT_DD_DEBUG = "1"
& $G --path $repo --script res://tests/mike_repro.gd -- --stage=verified --late --position 60,60 --resolution 1280x800 *> artifacts/solo_m10h.log
"MIKE_RC=$LASTEXITCODE"
