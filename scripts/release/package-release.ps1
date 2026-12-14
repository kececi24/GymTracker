<#
.SYNOPSIS
    Rebuilds the release package for an accepted tag from a clean checkout.

.DESCRIPTION
    WBS-10.3 release rehearsal. The script fails closed: it refuses to run when
    the tracked working tree is dirty or when the tag does not point at HEAD,
    then runs the CI-equivalent release checks before packaging.

    Produces, under artifacts/release/<tag>/:
      GymTracker-<tag>-<ApkMode>.apk   Android package built from the tag
      GymTracker-<tag>-source.zip      git archive of the tag (tracked files only)
      SHA256SUMS                       checksums for both artifacts
      release-manifest.json            tag, commit, toolchain, checks, hashes
      release-report.md                human-readable summary
      logs/                            captured output for every check

    The source archive is created twice and compared byte-for-byte to prove it
    is reproducible. The APK is not byte-reproducible (Gradle timestamps and
    debug signing); the report records the signing certificate and this
    limitation.

    When the Firebase configuration files are absent (they are gitignored), the
    script copies the inert CI placeholders from mobile/tool/firebase/ so the
    build still runs, and records that in the manifest.

.PARAMETER Tag
    Annotated tag to package. It must already exist and point at HEAD.

.PARAMETER ArtifactDirectory
    Output directory. Defaults to artifacts/release/<Tag>.

.PARAMETER ApkMode
    Release (default) or Debug.

.PARAMETER SkipChecks
    Skip the backend/mobile regression checks. Only use for a local re-run after
    the same tag already passed the checks.

.PARAMETER AllowDirty
    Bypass the clean-tree guard. Recorded in the manifest as a limitation.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/release/package-release.ps1 -Tag v0.1.0-rc.1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/release/package-release.ps1 -Tag v0.1.0-rc.1 -SkipChecks
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Tag,
    [string]$ArtifactDirectory = '',
    [ValidateSet('Release', 'Debug')][string]$ApkMode = 'Release',
    [switch]$SkipChecks,
    [switch]$AllowDirty
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if ([string]::IsNullOrWhiteSpace($ArtifactDirectory)) {
    $ArtifactDirectory = Join-Path $repoRoot (Join-Path 'artifacts\release' $Tag)
}
$ArtifactDirectory = [System.IO.Path]::GetFullPath($ArtifactDirectory)
$logDirectory = Join-Path $ArtifactDirectory 'logs'
New-Item -ItemType Directory -Force -Path $ArtifactDirectory | Out-Null
New-Item -ItemType Directory -Force -Path $logDirectory | Out-Null

$checks = [System.Collections.Generic.List[object]]::new()

# Prefer the repository-pinned Flutter SDK so the package does not depend on
# whichever Flutter happens to be first on PATH.
$fvmFlutter = Join-Path $repoRoot 'mobile\.fvm\flutter_sdk\bin\flutter.bat'
$fvmDart = Join-Path $repoRoot 'mobile\.fvm\flutter_sdk\bin\dart.bat'
if (Test-Path $fvmFlutter) {
    $flutterExe = $fvmFlutter
}
else {
    $flutterExe = 'flutter'
}
if (Test-Path $fvmDart) {
    $dartExe = $fvmDart
}
else {
    $dartExe = 'dart'
}

# Windows PowerShell 5.1 turns native stderr into a terminating error when
# $ErrorActionPreference is 'Stop'. Every external command goes through this
# helper so exit codes are handled explicitly.
function Invoke-Native {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [string[]]$Arguments = @(),
        [string]$WorkingDirectory = $repoRoot
    )
    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        Push-Location $WorkingDirectory
        try {
            $rawOutput = & $FilePath @Arguments 2>&1
            $exitCode = $LASTEXITCODE
        }
        finally {
            Pop-Location
        }
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }
    $lines = @($rawOutput | ForEach-Object { [string]$_ })
    return [pscustomobject]@{
        ExitCode = $exitCode
        Output   = ($lines -join [Environment]::NewLine)
    }
}

function Invoke-NativeChecked {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [string[]]$Arguments = @(),
        [string]$Description,
        [string]$WorkingDirectory = $repoRoot
    )
    $result = Invoke-Native -FilePath $FilePath -Arguments $Arguments -WorkingDirectory $WorkingDirectory
    if ($result.ExitCode -ne 0) {
        throw "$Description failed (exit $($result.ExitCode)):`n$($result.Output)"
    }
    return $result
}

function Invoke-Check {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$FilePath,
        [string[]]$Arguments = @(),
        [string]$WorkingDirectory = $repoRoot
    )
    $started = Get-Date
    $result = Invoke-Native -FilePath $FilePath -Arguments $Arguments -WorkingDirectory $WorkingDirectory
    $elapsed = (Get-Date) - $started
    $logPath = Join-Path $logDirectory "$Name.log"
    $header = "# $Name`n# $FilePath $($Arguments -join ' ')`n# exit=$($result.ExitCode) elapsed=$([int]$elapsed.TotalSeconds)s`n"
    [System.IO.File]::WriteAllText($logPath, $header + $result.Output + [Environment]::NewLine, (New-Object System.Text.UTF8Encoding($false)))
    $entry = [pscustomobject]@{
        Name    = $Name
        Command = "$FilePath $($Arguments -join ' ')"
        ExitCode = $result.ExitCode
        Passed  = ($result.ExitCode -eq 0)
        Seconds = [int]$elapsed.TotalSeconds
        Log     = "logs/$Name.log"
    }
    $checks.Add($entry)
    Write-Host ("[{0}] {1} ({2}s)" -f $(if ($entry.Passed) { 'PASS' } else { 'FAIL' }), $Name, $entry.Seconds)
    return $entry
}

function Get-ToolVersion {
    param([string]$FilePath, [string[]]$Arguments = @('--version'), [string]$MatchPattern = '')
    $result = Invoke-Native -FilePath $FilePath -Arguments $Arguments
    if ($result.ExitCode -ne 0) {
        return 'unavailable'
    }
    $lines = @($result.Output -split "`n" | Where-Object { $_.Trim().Length -gt 0 })
    if (-not [string]::IsNullOrWhiteSpace($MatchPattern)) {
        $lines = @($lines | Where-Object { $_ -match $MatchPattern })
    }
    $version = $lines | Select-Object -First 1
    if ([string]::IsNullOrWhiteSpace($version)) {
        return 'unavailable'
    }
    return $version.Trim()
}

function Get-FileSha256 {
    param([string]$Path)
    return (Get-FileHash -Algorithm SHA256 -Path $Path).Hash.ToLowerInvariant()
}

function Write-TextFile {
    param([string]$Path, [string]$Content)
    [System.IO.File]::WriteAllText($Path, $Content, (New-Object System.Text.UTF8Encoding($false)))
}

function Get-ApkCertificate {
    param([string]$ApkPath)
    $sdkRoots = @(
        $env:ANDROID_HOME,
        $env:ANDROID_SDK_ROOT,
        (Join-Path $env:LOCALAPPDATA 'Android\Sdk')
    ) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) -and (Test-Path $_) }
    foreach ($root in $sdkRoots) {
        $buildTools = Get-ChildItem (Join-Path $root 'build-tools') -Directory -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending
        foreach ($tool in $buildTools) {
            $apksigner = Join-Path $tool.FullName 'apksigner.bat'
            if (-not (Test-Path $apksigner)) {
                continue
            }
            $result = Invoke-Native -FilePath $apksigner -Arguments @('verify', '--print-certs', $ApkPath)
            if ($result.ExitCode -eq 0) {
                $lines = @($result.Output -split "`n" |
                    Where-Object { $_ -match 'Signer #1 certificate (DN|SHA-256 digest):' })
                if ($lines.Count -gt 0) {
                    return ($lines -join [Environment]::NewLine)
                }
            }
        }
    }
    $keytool = Get-Command 'keytool' -ErrorAction SilentlyContinue
    if ($null -ne $keytool) {
        $certificate = Invoke-Native -FilePath 'keytool' -Arguments @('-printcert', '-jarfile', $ApkPath)
        if ($certificate.ExitCode -eq 0) {
            return $certificate.Output.Trim()
        }
    }
    return 'unavailable'
}

# --- Preflight ---------------------------------------------------------------

Write-Host "Release packaging for tag '$Tag'"
$headCommit = (Invoke-NativeChecked -FilePath 'git' -Arguments @('rev-parse', 'HEAD') -Description 'git rev-parse HEAD').Output.Trim()
$tagCheck = Invoke-Native -FilePath 'git' -Arguments @('rev-parse', '--verify', "refs/tags/$Tag")
if ($tagCheck.ExitCode -ne 0) {
    throw "Tag '$Tag' does not exist locally. Commit the release, create the annotated tag, and retry."
}
$tagCommit = (Invoke-NativeChecked -FilePath 'git' -Arguments @('rev-list', '-n', '1', $Tag) -Description "Resolve $Tag").Output.Trim()
if ($tagCommit -ne $headCommit) {
    throw "Tag '$Tag' points at $tagCommit but HEAD is $headCommit. Check out the tagged commit before packaging."
}

$status = Invoke-NativeChecked -FilePath 'git' -Arguments @('status', '--porcelain', '--untracked-files=no') -Description 'git status'
$dirty = -not [string]::IsNullOrWhiteSpace($status.Output)
if ($dirty -and -not $AllowDirty) {
    throw "Tracked working tree is dirty. Commit or stash the changes before packaging a release.`n$($status.Output)"
}
if ($dirty) {
    Write-Warning 'Tracked working tree is dirty and -AllowDirty was supplied; the manifest will record this.'
}

# --- Firebase configuration --------------------------------------------------

$firebaseDir = Join-Path $repoRoot 'mobile\tool\firebase'
$googleServices = Join-Path $repoRoot 'mobile\android\app\google-services.json'
$firebaseOptions = Join-Path $repoRoot 'mobile\lib\firebase_options.dart'
$usedPlaceholders = $false
if (-not (Test-Path $googleServices)) {
    Copy-Item (Join-Path $firebaseDir 'google-services.ci.json') $googleServices
    $usedPlaceholders = $true
}
if (-not (Test-Path $firebaseOptions)) {
    Copy-Item (Join-Path $firebaseDir 'firebase_options.ci.dart') $firebaseOptions
    $usedPlaceholders = $true
}

# --- Regression checks -------------------------------------------------------

if (-not $SkipChecks) {
    Invoke-Check -Name 'backend-format' -FilePath 'dotnet' -Arguments @('format', 'whitespace', 'GymTracker.slnx', '--verify-no-changes') | Out-Null
    Invoke-Check -Name 'backend-tests' -FilePath 'dotnet' -Arguments @('test', 'GymTracker.slnx', '--configuration', 'Release') | Out-Null
    Invoke-Check -Name 'mobile-pub-get' -FilePath $flutterExe -Arguments @('pub', 'get', '--enforce-lockfile') -WorkingDirectory (Join-Path $repoRoot 'mobile') | Out-Null
    Invoke-Check -Name 'mobile-format' -FilePath $dartExe -Arguments @('format', '--output=none', '--set-exit-if-changed', 'lib', 'test') -WorkingDirectory (Join-Path $repoRoot 'mobile') | Out-Null
    Invoke-Check -Name 'mobile-analyze' -FilePath $flutterExe -Arguments @('analyze') -WorkingDirectory (Join-Path $repoRoot 'mobile') | Out-Null
    Invoke-Check -Name 'mobile-tests' -FilePath $flutterExe -Arguments @('test') -WorkingDirectory (Join-Path $repoRoot 'mobile') | Out-Null
}
else {
    Write-Host 'Skipping regression checks (-SkipChecks).'
}

$checksFailed = @($checks | Where-Object { -not $_.Passed })
if ($checksFailed.Count -gt 0) {
    throw "Release checks failed: $($checksFailed.Name -join ', '). Inspect logs/ and fix before packaging."
}

$keystoreProperties = Join-Path $repoRoot 'mobile\android\key.properties'
$hasKeystoreProperties = Test-Path $keystoreProperties

# --- APK ---------------------------------------------------------------------

$mobileDirectory = Join-Path $repoRoot 'mobile'
$apkArgument = "--$($ApkMode.ToLowerInvariant())"
Invoke-NativeChecked -FilePath $flutterExe -Arguments @('build', 'apk', $apkArgument) -Description "flutter build apk $apkArgument" -WorkingDirectory $mobileDirectory | Out-Null
$builtApk = Join-Path $mobileDirectory "build\app\outputs\flutter-apk\app-$($ApkMode.ToLowerInvariant()).apk"
if (-not (Test-Path $builtApk)) {
    throw "Expected APK was not produced: $builtApk"
}
$apkName = "GymTracker-$Tag-$ApkMode.apk"
$apkPath = Join-Path $ArtifactDirectory $apkName
Copy-Item -Force $builtApk $apkPath

$apkCertificate = Get-ApkCertificate -ApkPath $apkPath

# --- Source archive ----------------------------------------------------------

$archiveName = "GymTracker-$Tag-source.zip"
$archivePath = Join-Path $ArtifactDirectory $archiveName
$archivePrefix = "GymTracker-$Tag/"
Invoke-NativeChecked -FilePath 'git' -Arguments @('archive', '--format=zip', "--prefix=$archivePrefix", "-o", $archivePath, "$Tag^{commit}") -Description 'git archive' | Out-Null
$archiveSha = Get-FileSha256 $archivePath

$reproducibleArchive = $false
$reproducibleSha = ''
$tempArchive = Join-Path ([System.IO.Path]::GetTempPath()) ("gymtracker-archive-check-{0}.zip" -f ([Guid]::NewGuid().ToString('N')))
try {
    Invoke-NativeChecked -FilePath 'git' -Arguments @('archive', '--format=zip', "--prefix=$archivePrefix", "-o", $tempArchive, "$Tag^{commit}") -Description 'git archive (reproducibility check)' | Out-Null
    $reproducibleSha = Get-FileSha256 $tempArchive
    $reproducibleArchive = ($reproducibleSha -eq $archiveSha)
}
finally {
    if (Test-Path $tempArchive) {
        Remove-Item -Force $tempArchive
    }
}

# --- Checksums, manifest, report --------------------------------------------

$apkSha = Get-FileSha256 $apkPath
$checksums = @(
    "$apkSha  $apkName",
    "$archiveSha  $archiveName"
) -join "`n"
Write-TextFile -Path (Join-Path $ArtifactDirectory 'SHA256SUMS') -Content ($checksums + "`n")

$manifest = [pscustomobject]@{
    tag                  = $Tag
    tagCommit            = $tagCommit
    headCommit           = $headCommit
    packagedAtUtc        = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    workingTreeDirty         = $dirty
    usedFirebasePlaceholders = $usedPlaceholders
    hasKeystoreProperties    = $hasKeystoreProperties
    apkMode                  = $ApkMode
    checksSkipped        = [bool]$SkipChecks
    checks               = $checks
    toolchain            = [pscustomobject]@{
        dotnet = Get-ToolVersion -FilePath 'dotnet'
        flutter = Get-ToolVersion -FilePath $flutterExe -MatchPattern '^Flutter '
        dart    = Get-ToolVersion -FilePath $dartExe
        java    = Get-ToolVersion -FilePath 'java' -Arguments @('-version')
        docker  = Get-ToolVersion -FilePath 'docker' -Arguments @('version', '--format', '{{.Server.Version}}')
    }
    artifacts            = @(
        [pscustomobject]@{ name = $apkName; bytes = (Get-Item $apkPath).Length; sha256 = $apkSha }
        [pscustomobject]@{ name = $archiveName; bytes = (Get-Item $archivePath).Length; sha256 = $archiveSha }
    )
    archiveReproducible  = $reproducibleArchive
    archiveSecondSha256  = $reproducibleSha
    apkCertificate       = $apkCertificate
}
$manifestJson = $manifest | ConvertTo-Json -Depth 8
Write-TextFile -Path (Join-Path $ArtifactDirectory 'release-manifest.json') -Content ($manifestJson + "`n")

$checkRows = @()
if ($checks.Count -eq 0) {
    $checkRows += '| _skipped_ | - | - | - | - |'
}
else {
    foreach ($check in $checks) {
        $state = if ($check.Passed) { 'PASS' } else { 'FAIL' }
        $checkRows += "| $($check.Name) | ``$($check.Command)`` | $state | $($check.Seconds) s | [$($check.Log)]($($check.Log)) |"
    }
}

$limitations = @()
if ($usedPlaceholders) {
    $limitations += 'The Firebase configuration files were absent, so the inert CI placeholders from `mobile/tool/firebase/` were used. The resulting APK cannot sign in to the live Firebase project.'
}
if ($ApkMode -eq 'Release' -and -not $hasKeystoreProperties) {
    $limitations += 'No `mobile/android/key.properties` was present, so the APK is signed with the local Android debug key and is not store-distributable. Provide the release keystore and rebuild for a distributable artifact. See the signing certificate in `release-manifest.json`.'
}
if ($dirty) {
    $limitations += 'The package was built from a dirty tracked working tree (`-AllowDirty`).'
}
if ($SkipChecks) {
    $limitations += 'Regression checks were skipped (`-SkipChecks`).'
}
if (-not $reproducibleArchive) {
    $limitations += 'The two source archives did not match byte-for-byte; investigate before accepting the release.'
}
if ($limitations.Count -eq 0) {
    $limitations += 'None recorded.'
}

$report = @"
# Release package $Tag

| Field | Value |
| --- | --- |
| Tag | ``$Tag`` |
| Commit | ``$tagCommit`` |
| Packaged (UTC) | $($manifest.packagedAtUtc) |
| APK | ``$apkName`` ($([math]::Round((Get-Item $apkPath).Length / 1MB, 2)) MB) |
| Source archive | ``$archiveName`` ($([math]::Round((Get-Item $archivePath).Length / 1MB, 2)) MB) |
| Source archive reproducible | $(if ($reproducibleArchive) { 'Yes (two runs, identical SHA-256)' } else { 'No' }) |

## Checks

| Check | Command | Result | Duration | Log |
| --- | --- | --- | --- | --- |
$($checkRows -join "`n")

## Checksums

~~~
$checksums
~~~

## Limitations

$($limitations | ForEach-Object { "- $_" } | Out-String)

## Rebuild

~~~powershell
git clone <repository> GymTracker-release
Set-Location GymTracker-release
git checkout $Tag
powershell -ExecutionPolicy Bypass -File scripts/release/package-release.ps1 -Tag $Tag
~~~
"@
Write-TextFile -Path (Join-Path $ArtifactDirectory 'release-report.md') -Content ($report.TrimEnd() + "`n")

Write-Host ''
Write-Host "Release package written to $ArtifactDirectory"
Write-Host "APK SHA-256:     $apkSha"
Write-Host "Archive SHA-256: $archiveSha"
Write-Host "Archive reproducible: $reproducibleArchive"
