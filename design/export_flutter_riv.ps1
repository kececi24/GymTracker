param(
    [switch]$CopyToFlutter,
    [string]$FlutterAssetPath = "",
    [string]$RiveExe = ""
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $ProjectRoot
if (-not $FlutterAssetPath) {
    $FlutterAssetPath = Join-Path $RepoRoot "mobile\assets\rive\gymvia_animations.riv"
}
if (-not $RiveExe) {
    $onPath = Get-Command rive -ErrorAction SilentlyContinue
    $RiveExe = if ($onPath) { $onPath.Source } else { Join-Path $HOME ".rive\bin\rive.exe" }
}
$StageDir = Join-Path $ProjectRoot "build\.flutter_export"
$OutFile = Join-Path $ProjectRoot "build\gymvia_animations.riv"

Write-Host "Staging animations-only Rive bundle (excluding prototype screens)..." -ForegroundColor Cyan

if (Test-Path $StageDir) {
    Remove-Item -Recurse -Force $StageDir
}
New-Item -ItemType Directory -Force -Path $StageDir | Out-Null

# 1. Copy shared data contracts, fonts, and images
Copy-Item -Recurse -Force (Join-Path $ProjectRoot "data") (Join-Path $StageDir "data")
Copy-Item -Recurse -Force (Join-Path $ProjectRoot "fonts") (Join-Path $StageDir "fonts")
Copy-Item -Recurse -Force (Join-Path $ProjectRoot "images") (Join-Path $StageDir "images")

# 2. Copy ONLY the 9 reusable animated components (no prototype screens!)
$ComponentFiles = @(
    "components\mascot\gimo_mascot.rml",
    "components\mascot\gimo_side_run.rml",
    "components\mascot\green_spin_overlay.rml",
    "components\workout\set_check_button.rml",
    "components\workout\rest_timer.rml",
    "components\workout\celebration_overlay.rml",
    "components\ui\focus_muscles_body.rml",
    "components\ui\theme_orb_button.rml",
    "components\ui\biceps_logo.rml"
)

foreach ($rel in $ComponentFiles) {
    $src = Join-Path $ProjectRoot $rel
    $dst = Join-Path $StageDir $rel
    $dstParent = Split-Path -Parent $dst
    if (-not (Test-Path $dstParent)) {
        New-Item -ItemType Directory -Force -Path $dstParent | Out-Null
    }
    Copy-Item -Force $src $dst
}

# 3. Write minimal animations-only rive.yaml (main = GimoMascot)
@"
name: gymvia_animations
main: GimoMascot

output:
  dir: out
"@ | Set-Content -Path (Join-Path $StageDir "rive.yaml") -Encoding UTF8

# 4. Compile & publish local .riv
Push-Location $StageDir
try {
    & $RiveExe --publish=local .
    if ($LASTEXITCODE -ne 0) {
        throw "rive --publish=local failed with exit code $LASTEXITCODE"
    }
} finally {
    Pop-Location
}

$BuiltRiv = Join-Path $StageDir "out\gymvia_animations.riv"
if (-not (Test-Path $BuiltRiv)) {
    throw "Expected output not found at $BuiltRiv"
}

Copy-Item -Force $BuiltRiv $OutFile
Remove-Item -Recurse -Force $StageDir

$SizeKb = [Math]::Round((Get-Item $OutFile).Length / 1KB, 1)
Write-Host ""
Write-Host "Exported animations-only bundle: $OutFile ($SizeKb KB)" -ForegroundColor Green

if ($CopyToFlutter) {
    $FlutterDir = Split-Path -Parent $FlutterAssetPath
    if (-not (Test-Path $FlutterDir)) {
        New-Item -ItemType Directory -Force -Path $FlutterDir | Out-Null
    }
    Copy-Item -Force $OutFile $FlutterAssetPath
    Write-Host "Copied to Flutter asset: $FlutterAssetPath" -ForegroundColor Green
}
