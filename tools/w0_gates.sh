#!/bin/bash
# W0-plumb gate battery (12-18): headless law gates first, windowed captures
# second (headless capture deadlocks on this rig — windows mandatory).
G="C:/Users/Mike6/Tools/Godot/Godot_v4.7.2-stable_mono_win64/Godot_v4.7.2-stable_mono_win64_console.exe"
P="C:/Users/Mike6/source/voxelgodot"
run() {
  echo "=== $1 ==="
  timeout "$3" "$G" --headless --path "$P" -s "res://tests/$1" </dev/null 2>&1 \
    | grep -aE "_OK|_FAILED|FAILED|SCRIPT ERROR|Parse Error" | tail -4
  echo "RC[$1]=$?"
}
cap() {
  echo "=== $1 ==="
  timeout "$3" "$G" --path "$P" --position 60,60 --resolution 1280x800 "res://tests/$1" </dev/null 2>&1 \
    | grep -aE "SHA|_OK|FAILED|SCRIPT ERROR" | tail -4
  echo "RC[$1]=$?"
}
for t in worldgen_test mesher_test texture_test save_test persist_test stream_test ghost_test integration_test inventory_test menu_test play_test walk_test; do
  run "$t.gd" x 300
done
cap capture_w3.tscn x 300
cap mesher_render.tscn x 300
cap hud_capture.tscn x 300
cap capture_canopy.tscn x 400
cap capture_view.tscn x 400
cap stream_capture.tscn x 400
cap menu_capture.tscn x 300
cap backdrop_capture.tscn x 300
cap held_capture.tscn x 300
echo BATTERY_DONE
