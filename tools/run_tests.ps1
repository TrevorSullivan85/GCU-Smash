# Run headless tests. Usage: tools\run_tests.ps1   (set $env:GODOT to override)
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

$godot = $env:GODOT
if (-not $godot) {
    $cmd = Get-Command godot -ErrorAction SilentlyContinue
    if ($cmd) { $godot = $cmd.Source }
}
if (-not $godot) {
    $steam = (Get-ItemProperty "HKCU:\Software\Valve\Steam" -ErrorAction SilentlyContinue).SteamPath
    if ($steam) {
        $candidate = Join-Path $steam "steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe"
        if (Test-Path $candidate) { $godot = $candidate }
    }
}
if (-not $godot) { Write-Error "Godot not found; set `$env:GODOT"; exit 2 }

# Import first so class_name scripts are registered in a fresh checkout.
& $godot --headless --path . --import *> $null

$log = & $godot --headless --path . -s res://tests/run_tests.gd 2>&1 | ForEach-Object { "$_" }
$code = $LASTEXITCODE
$log | Write-Output
if ($log -match "SCRIPT ERROR|Parse Error|Failed to load script") {
    Write-Output "Script errors detected -- failing run."
    exit 1
}
exit $code
