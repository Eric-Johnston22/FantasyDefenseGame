# Runs the project's checks: core/ purity check, then all GUT tests headless.
# Usage (from anywhere):  powershell -ExecutionPolicy Bypass -File scripts\run-tests.ps1
# Godot path: set $env:GODOT to the *_console.exe, otherwise the default install below is used.

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
$game = Join-Path $repo "game"
$godot = $env:GODOT
if (-not $godot) {
    $godot = "C:\Users\ericm\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
}
if (-not (Test-Path $godot)) { Write-Error "Godot not found at '$godot'. Set `$env:GODOT."; exit 2 }

# 1. core/ must stay pure simulation: no nodes, scene tree, input or node paths
#    (game-programming skill: sim/presentation split).
$bad = @()
$patterns = @('extends\s+Node', 'get_tree\(', '\bInput\.', '\$[A-Za-z_"]', 'get_node\(', 'Engine\.get_main_loop')
Get-ChildItem (Join-Path $game "core") -Recurse -Filter *.gd -ErrorAction SilentlyContinue | ForEach-Object {
    $file = $_
    $lines = Get-Content $file.FullName
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($line.TrimStart().StartsWith("#")) { continue }
        foreach ($p in $patterns) {
            if ($line -match $p) { $bad += "$($file.FullName):$($i + 1): $($line.Trim())" }
        }
    }
}
if ($bad.Count -gt 0) {
    Write-Host "core/ purity check FAILED (core/ must not touch nodes, the scene tree or input):" -ForegroundColor Red
    $bad | ForEach-Object { Write-Host "  $_" }
    exit 1
}
Write-Host "core/ purity check passed" -ForegroundColor Green

# 2. Import (registers class_names and resources), then run GUT using game/.gutconfig.json.
& $godot --headless --path $game --import 2>&1 | Out-Null
& $godot --headless --path $game -s res://addons/gut/gut_cmdln.gd
exit $LASTEXITCODE
