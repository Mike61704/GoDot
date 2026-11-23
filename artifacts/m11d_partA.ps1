$G = "C:/Users/Mike6/Tools/Godot/Godot_v4.7.2-stable_mono_win64/Godot_v4.7.2-stable_mono_win64_console.exe"
$log = "artifacts/m11d_batteryA.log"
"PARTA_START $(Get-Date -Format o)" | Set-Content $log
foreach ($t in @("worldgen_test","mesher_test","texture_test","integration_test","ghost_test","save_test","walk_test")) {
  $out = & $G --headless --path . --script "tests/$t.gd" 2>&1 | Out-String
  $tag = if ($out -match "OK\b|PASS") { (($out -split "`n" | Select-String "OK|PASS" | Select-Object -Last 2) -join " ; ") } else { "NO-OK-MARKER" }
  "$t EXIT=$($LASTEXITCODE) :: $tag" | Add-Content $log
  if ($LASTEXITCODE -ne 0) { ($out -split "`n" | Select-String "ERROR|FAIL" | Select-Object -First 6) | Add-Content $log; break }
}
"PARTA_DONE $(Get-Date -Format o)" | Add-Content $log
