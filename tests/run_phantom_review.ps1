param(
    [string]$Engine = 'C:/Users/Mike6/Tools/Godot/Godot_v4.7.2-stable_mono_win64/Godot_v4.7.2-stable_mono_win64_console.exe'
)
$ErrorActionPreference = 'Continue' # Godot's display-timeout warning is stderr, not a test failure.
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Set-Location -LiteralPath $repo
$env:MIKE_BUILD_SHA = (git rev-parse HEAD)
New-Item -ItemType Directory -Path artifacts -Force | Out-Null
$statusPath = Join-Path $repo 'artifacts/verify_status.txt'
"BUILD_STAMP verify revision=$env:MIKE_BUILD_SHA" | Out-File -Encoding Unicode $statusPath

function Prepare-Test([string]$Name) {
    $cache = Join-Path $repo '.godot'
    if ((Split-Path $cache -Parent) -ne $repo) { throw 'Cache escaped worktree' }
    if (Test-Path -LiteralPath $cache) { Remove-Item -LiteralPath $cache -Recurse }
    $uid = Join-Path $repo "tests/$Name.gd.uid"
    if (Test-Path -LiteralPath $uid) { Remove-Item -LiteralPath $uid }
    & $Engine --headless --path $repo --import *> "artifacts/verify_import_$Name.log"
    $rc = $LASTEXITCODE
    "IMPORT $Name RC=$rc" | Tee-Object -FilePath $statusPath -Append
    if ($rc -ne 0) { throw "Import failed: $Name" }
}

function Run-Test([string]$Name, [string]$Label, [bool]$Windowed, [string[]]$Extra = @(), [int]$Expected = 0) {
    $arguments = @('--path', $repo, '--script', "res://tests/$Name.gd")
    if ($Windowed) { $arguments += @('--position', '60,60', '--resolution', '1280x800') }
    else { $arguments += '--headless' }
    if ($Extra.Count -gt 0) { $arguments += '--'; $arguments += $Extra }
    & $Engine @arguments *> "artifacts/verify_$Label.log"
    $rc = $LASTEXITCODE
    "$Label RC=$rc expected=$Expected" | Tee-Object -FilePath $statusPath -Append
    Get-Content "artifacts/verify_$Label.log" -Tail 5
    if ($rc -ne $Expected) { throw "Test failed: $Label" }
}

Prepare-Test 'mike_repro'
Run-Test 'mike_repro' 'mike_fixed' $true @('--stage=verified', '--late')
Prepare-Test 'ghost_test'
Run-Test 'ghost_test' 'ghost' $true
Run-Test 'ghost_test' 'ghost_negative' $true @('--ghost-control') 1
# M9: headless arm/crack/particle table gate (orchestrator-wired 11-20).
Prepare-Test 'arm_test'
Run-Test 'arm_test' 'arm' $false
# M10: inventory/drops contract (t_3fe67ef6), run TWICE in fresh procs;
# the INV_DROP deterministic-roll line must match byte-for-byte — that
# diff IS the cross-process determinism proof, a bare RC check is not.
Prepare-Test 'inventory_test'
Run-Test 'inventory_test' 'inv_1' $false
Run-Test 'inventory_test' 'inv_2' $false
$a = (Get-Content 'artifacts/verify_inv_1.log' | Select-String 'INV_DROP').Line
$b = (Get-Content 'artifacts/verify_inv_2.log' | Select-String 'INV_DROP').Line
if ($a -ne $b -or -not $a) { throw "M10 determinism diff: run1=[$a] run2=[$b]" }
"INV_DETERMINISM identical across 2 procs ($($a.Length) chars)" | Tee-Object -FilePath $statusPath -Append
foreach ($name in @('persist', 'stream', 'integration')) {
    Prepare-Test "${name}_test"
    $marker = "artifacts/${name}_hashes_run1.txt"
    if (Test-Path -LiteralPath $marker) { Remove-Item -LiteralPath $marker }
    Run-Test "${name}_test" "${name}_1" $false
    if ($name -ne 'integration') { Run-Test "${name}_test" "${name}_2" $false }
}
'PHANTOM_GATES_OK' | Tee-Object -FilePath $statusPath -Append
