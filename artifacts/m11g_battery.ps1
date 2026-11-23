$G = "C:/Users/Mike6/Tools/Godot/Godot_v4.7.2-stable_mono_win64/Godot_v4.7.2-stable_mono_win64_console.exe"
$log = "artifacts/m11g_battery.log"
function Run-Tag($label, $args_) {
  $out = & $G $args_ 2>&1 | Out-String
  $key = ($out -split "`n" | Select-String "_OK|_SAVE_OK|_RELOAD_OK|master=|CAPTURE_OK|disk_regions|GATES_OK" | Select-Object -Last 3) -join " ; "
  "$label EXIT=$LASTEXITCODE :: $key" | Add-Content $log
  if ($LASTEXITCODE -ne 0) { ($out -split "`n" | Select-String "ERROR|FAIL|MISMATCH" | Select-Object -First 8) | Add-Content $log }
  return $LASTEXITCODE
}
"M11G_START $(Get-Date -Format o)" | Set-Content $log
foreach ($t in "worldgen_test","ghost_test","save_test","walk_test") {
  if ((Run-Tag $t @("--headless","--path",".","--script","tests/$t.gd")) -ne 0) { "M11G_HALT $t" | Add-Content $log; exit 1 } }
Remove-Item artifacts/persist_hashes_run1.txt, artifacts/persist_hashes_run2.txt -ErrorAction SilentlyContinue
if ((Run-Tag "persist_r1" @("--headless","--path",".","--script","tests/persist_test.gd")) -ne 0) { "M11G_HALT persist_r1" | Add-Content $log; exit 1 }
if ((Run-Tag "persist_r2" @("--headless","--path",".","--script","tests/persist_test.gd")) -ne 0) { "M11G_HALT persist_r2" | Add-Content $log; exit 1 }
Remove-Item -Recurse -Force artifacts/stream_seed4242 -ErrorAction SilentlyContinue
Remove-Item artifacts/stream_hashes_run1.txt, artifacts/stream_hashes_run2.txt -ErrorAction SilentlyContinue
if ((Run-Tag "stream_r1" @("--headless","--path",".","--script","tests/stream_test.gd")) -ne 0) { "M11G_HALT stream_r1" | Add-Content $log; exit 1 }
if ((Run-Tag "stream_r2" @("--headless","--path",".","--script","tests/stream_test.gd")) -ne 0) { "M11G_HALT stream_r2" | Add-Content $log; exit 1 }
if ((Run-Tag "capture" @("--path",".","--scene","res://tests/capture_view.tscn")) -ne 0) { "M11G_HALT capture" | Add-Content $log; exit 1 }
# M11g regression: under-canopy interior view (the scenario the distant vista
# never exercised). --force-serial for bit-stable pixels; gates on golden sha.
if ((Run-Tag "canopy" @("--path",".","--scene","res://tests/capture_canopy.tscn","--","--force-serial")) -ne 0) { "M11G_HALT canopy" | Add-Content $log; exit 1 }
# 11-23 07:53 law: play_test is STATEFUL on seed-4242 region caches (ghost/
# stream legs of this same script rewrite them; stale inherit => phantom
# PLAY_FAIL 'no dig target', proven by control run at shipped 4375ecc). Wipe
# ALL player-save caches before each play leg, not just m4_run_cache.
python -c "import shutil; [shutil.rmtree(d, ignore_errors=True) for d in ('artifacts/m4_run_cache','cache/m4_play_seed','user_data_cache_local','cache/stream_seed4242')]"
if ((Run-Tag "play_r1" @("--path",".","--script","tests/play_test.gd","--","--skip-menu")) -ne 0) { "M11G_HALT play_r1" | Add-Content $log; exit 1 }
python -c "import shutil; shutil.rmtree('artifacts/m4_run_cache', ignore_errors=True)"
if ((Run-Tag "play_r2" @("--path",".","--script","tests/play_test.gd","--","--skip-menu")) -ne 0) { "M11G_HALT play_r2" | Add-Content $log; exit 1 }
if ((Run-Tag "menu" @("--path",".","--script","tests/menu_test.gd")) -ne 0) { "M11G_HALT menu" | Add-Content $log; exit 1 }
if ((Run-Tag "leafprobe_r1" @("--headless","--path",".","--script","tests/leaf_probe.gd")) -ne 0) { "M11G_HALT leafprobe_r1" | Add-Content $log; exit 1 }
if ((Run-Tag "leafprobe_r2" @("--headless","--path",".","--script","tests/leaf_probe.gd")) -ne 0) { "M11G_HALT leafprobe_r2" | Add-Content $log; exit 1 }
"M11G_DONE $(Get-Date -Format o)" | Add-Content $log
