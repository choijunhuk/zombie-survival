# Runs every automated check: import, each debug/*_test.tscn, then a short run of the main scene.
# Usage:  pwsh debug/run_tests.ps1            (all tests)
#         pwsh debug/run_tests.ps1 m2 m3      (only the named tests)
# Exit code is the number of failed steps.

$project = Split-Path -Parent $PSScriptRoot
$godot = (Get-Command godot_console -ErrorAction SilentlyContinue).Source
if (-not $godot) {
    $godot = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot*console.exe" -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $godot) {
    Write-Output "Godot not found"
    exit 99
}

$failed = 0
$noise = '^Godot Engine|^\s*$|first_scan_filesystem|update_scripts_classes|loading_editor_layout|reimport'

Write-Output "== import"
# Every run uses the Dummy audio driver so tests never play sound through the speakers.
$out = & $godot --headless --audio-driver Dummy --path $project --import 2>&1
if ($LASTEXITCODE -ne 0) { $failed++ }
$out | ForEach-Object { "$_" } | Where-Object { $_ -match 'ERROR|WARNING|^\s+at:' } | Select-Object -Unique | Select-Object -First 40

$scenes = Get-ChildItem (Join-Path $project "debug") -Filter "*_test.tscn" | Sort-Object Name
$only = @($args)
if ($only.Count -gt 0) {
    $scenes = $scenes | Where-Object { $only -contains ($_.BaseName -replace '_test$', '') }
}

foreach ($scene in $scenes) {
    Write-Output "== $($scene.Name)"
    # --fixed-fps makes game time run faster than real time when headless.
    # --quit-after is a safety net in case a test never reaches its own quit.
    $out = & $godot --headless --audio-driver Dummy --path $project --fixed-fps 60 --quit-after 30000 "res://debug/$($scene.Name)" 2>&1
    $code = $LASTEXITCODE
    $lines = $out | ForEach-Object { "$_" }
    # Repeated errors (one per frame) are collapsed and the output is capped.
    $lines | Where-Object { $_ -notmatch $noise } | Select-Object -Unique | Select-Object -First 60
    # A script error aborts the test coroutine, so it counts as a failure even if PASS was printed.
    if ($code -ne 0 -or -not ($lines -match 'TEST: PASS') -or ($lines -match 'SCRIPT ERROR')) { $failed++ }
}

if ($args.Count -eq 0) {
    Write-Output "== main scene (300 frames)"
    $out = & $godot --headless --audio-driver Dummy --path $project --fixed-fps 60 --quit-after 300 2>&1
    $code = $LASTEXITCODE
    $lines = $out | ForEach-Object { "$_" }
    $errors = $lines | Where-Object { $_ -match 'ERROR|SCRIPT ERROR' }
    $errors | Select-Object -Unique | Select-Object -First 40
    if ($code -ne 0 -or $errors) { $failed++ }
}

Write-Output "== failed steps: $failed"
exit $failed
