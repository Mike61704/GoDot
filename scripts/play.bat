@echo off
rem ===========================================================================
rem  VoxelCraft (GoDot) M4 launcher - double-click to PLAY.
rem  Infinite streamed voxel world (seed 1337), procedural textures, HUD.
rem  Controls: WASD/arrows move | mouse look | ESC releases mouse, left click
rem  recaptures | space jump | LMB break | RMB place stone | F3 debug panel |
rem  window X or Alt+F4 SAVES the world and quits.
rem  Requires Godot 4.7.2 mono; edit the GODOT= line if yours lives elsewhere.
rem ===========================================================================
setlocal
set "GODOT=C:\Users\Mike6\Tools\Godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe"

if not exist "%GODOT%" (
    echo Godot 4.7.2 mono console exe not found at:
    echo   %GODOT%
    echo Install it from godotengine.org or edit the GODOT= line in this script.
    pause
    exit /b 1
)

rem The global class_name cache lives in .godot/global_script_class_cache.cfg;
rem a STALE one (e.g. after a git checkout/merge) breaks cold boot with
rem "Identifier not declared". Import is idempotent and takes ~2-4 s when
rem warm, so always run it — cheaper than a mystery crash after every update.
echo (Re)importing assets...
"%GODOT%" --headless --path "%~dp0.." --import

if not defined GOLOT_LOG set "GOLOT_LOG=%~dp0liveprobe.log"
"%GODOT%" --path "%~dp0.." ++ --m6e-diag 1>> "%GOLOT_LOG%" 2>&1
