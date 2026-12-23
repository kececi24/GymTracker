<#
.SYNOPSIS
    Re-runs the WBS-11.1 Trivy scans on the feature-complete build for WBS-10.4.

.DESCRIPTION
    Three scans mirror the CI job:
      * repository secret scan over a clean `git archive HEAD` snapshot;
      * dependency vulnerability scan over the same snapshot (HIGH, CRITICAL);
      * vulnerability scan of a locally built gymtracker-api:local image.

    Trivy runs from the pinned aquasec/trivy:0.69.3 container, so no host
    installation is required. Results are written to artifacts/wbs-10.4/ as:
      trivy-secret.json
      trivy-dependency.json
      trivy-image.json
      scan-report.md
      scan-summary.json

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/restore-and-scan/scan-regression.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/restore-and-scan/scan-regression.ps1 -SkipImageBuild
#>
[CmdletBinding()]
param(
    [string]$ArtifactDirectory = '',
    [string]$ImageTag = 'gymtracker-api:local',
    [string]$TrivyImage = 'aquasec/trivy:0.69.3',
    [string]$AptGetOptions = '',
    [switch]$SkipImageBuild,
    [switch]$KeepImageTar
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if ([string]::IsNullOrWhiteSpace($ArtifactDirectory)) {
    $ArtifactDirectory = Join-Path $repoRoot 'artifacts\wbs-10.4'
}
New-Item -ItemType Directory -Force -Path $ArtifactDirectory | Out-Null
# Docker rejects relative bind-mount sources, so always scan from an absolute path.
$ArtifactDirectory = (Resolve-Path -LiteralPath $ArtifactDirectory).Path

$snapshotDirectory = Join-Path $ArtifactDirectory 'snapshot'
$snapshotTar = Join-Path $ArtifactDirectory 'snapshot.tar'
$imageTar = Join-Path $ArtifactDirectory 'gymtracker-api-image.tar'
$reportPath = Join-Path $ArtifactDirectory 'scan-report.md'
$summaryPath = Join-Path $ArtifactDirectory 'scan-summary.json'

$errorMessage = $null
$overall = 'FAIL'

# See restore-regression.ps1 for why every external command goes through this
# helper: Windows PowerShell 5.1 turns native stderr into a terminating error
# when $ErrorActionPreference is 'Stop'.
function Invoke-Native {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [string[]]$Arguments = @()
    )
    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $rawOutput = & $FilePath @Arguments 2>&1
        $exitCode = $LASTEXITCODE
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

function Invoke-Docker {
    param([string[]]$Arguments = @())
    return Invoke-Native -FilePath 'docker' -Arguments $Arguments
}

function Assert-DockerAvailable {
    $result = Invoke-Docker -Arguments @('info', '--format', '{{.ServerVersion}}')
    if ($result.ExitCode -ne 0) {
        throw 'Docker daemon is not reachable. Start Docker Desktop and retry.'
    }
}

function Write-Utf8File {
    param([string]$Path, [string]$Content)
    $encoding = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $encoding)
}

function Get-OptionalProperty {
    param($Object, [string]$Name)
    if ($null -eq $Object) { return $null }
    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property) { return $null }
    return $property.Value
}

function Invoke-TrivyScan {
    param(
        [string]$Name,
        [string]$JsonFile,
        [string[]]$Arguments,
        [string]$FindingKind
    )

    $dockerArguments = @('run', '--rm') + $Arguments
    $result = Invoke-Docker -Arguments $dockerArguments
    $exitCode = $result.ExitCode
    $text = $result.Output.Trim()

    $errorPath = $JsonFile + '.error.txt'
    if (Test-Path $errorPath) {
        Remove-Item -Path $errorPath -Force
    }

    $scan = [pscustomobject]@{
        Name     = $Name
        JsonPath = $JsonFile
        ExitCode = $exitCode
        Findings = 0
        Detail   = @()
        Error    = $null
        Result   = 'FAIL'
    }

    if ([string]::IsNullOrWhiteSpace($text)) {
        $scan.Error = "Trivy produced no JSON output (exit $exitCode)."
        return $scan
    }

    try {
        $document = $text | ConvertFrom-Json
    }
    catch {
        Write-Utf8File -Path $errorPath -Content $text
        $scan.Error = "Could not parse Trivy JSON: $($_.Exception.Message). Raw output saved to $([System.IO.Path]::GetFileName($errorPath))."
        return $scan
    }

    Write-Utf8File -Path $JsonFile -Content $text

    $findings = 0
    $details = @()
    $resultsProperty = if ($document.PSObject.Properties['Results']) { $document.Results } else { @() }
    foreach ($targetResult in @($resultsProperty)) {
        if ($null -eq $targetResult) { continue }
        $target = [string](Get-OptionalProperty -Object $targetResult -Name 'Target')

        if ($FindingKind -eq 'secret') {
            $items = Get-OptionalProperty -Object $targetResult -Name 'Secrets'
        }
        else {
            $items = Get-OptionalProperty -Object $targetResult -Name 'Vulnerabilities'
        }

        if ($null -ne $items) {
            foreach ($item in @($items)) {
                $findings += 1
                if ($FindingKind -eq 'secret') {
                    $details += [pscustomobject]@{
                        Target   = $target
                        RuleId   = [string](Get-OptionalProperty -Object $item -Name 'RuleID')
                        Title    = [string](Get-OptionalProperty -Object $item -Name 'Title')
                        Severity = [string](Get-OptionalProperty -Object $item -Name 'Severity')
                    }
                }
                else {
                    $details += [pscustomobject]@{
                        Target   = $target
                        RuleId   = [string](Get-OptionalProperty -Object $item -Name 'VulnerabilityID')
                        Title    = [string](Get-OptionalProperty -Object $item -Name 'Title')
                        Severity = [string](Get-OptionalProperty -Object $item -Name 'Severity')
                    }
                }
            }
        }
    }

    $scan.Findings = $findings
    $scan.Detail = $details

    if ($exitCode -ne 0 -and $exitCode -ne 1) {
        $scan.Error = "Trivy exited with code $exitCode."
    }
    elseif ($exitCode -eq 1 -and $findings -eq 0) {
        $scan.Error = 'Trivy exited with code 1 but no findings were parsed.'
    }
    elseif ($exitCode -eq 0 -and $findings -eq 0) {
        $scan.Result = 'PASS'
    }
    elseif ($exitCode -eq 1 -and $findings -gt 0) {
        $scan.Result = 'FAIL'
    }

    return $scan
}

try {
    Assert-DockerAvailable

    if (-not $SkipImageBuild) {
        Write-Host "Building $ImageTag from backend/GymTracker.Api/Dockerfile (pulling base images)..."
        $buildArguments = @('build', '--pull')
        if (-not [string]::IsNullOrWhiteSpace($AptGetOptions)) {
            # Hosts with an unsynchronized clock can pass
            # "-o Acquire::Check-Date=false" to bypass apt release-date checks.
            $buildArguments += @('--build-arg', "APT_GET_OPTIONS=$AptGetOptions")
        }
        $buildArguments += @('--file', 'backend\GymTracker.Api\Dockerfile', '--tag', $ImageTag, $repoRoot)
        $buildResult = Invoke-Docker -Arguments $buildArguments
        if ($buildResult.ExitCode -ne 0) {
            throw "docker build failed (exit $($buildResult.ExitCode)): $($buildResult.Output)"
        }
    }

    $branchResult = Invoke-Native -FilePath 'git' -Arguments @('-C', $repoRoot, 'rev-parse', '--abbrev-ref', 'HEAD')
    $branch = $branchResult.Output.Trim()
    $revisionResult = Invoke-Native -FilePath 'git' -Arguments @('-C', $repoRoot, 'rev-parse', 'HEAD')
    $revision = $revisionResult.Output.Trim()
    $statusResult = Invoke-Native -FilePath 'git' -Arguments @('-C', $repoRoot, 'status', '--porcelain', '--untracked-files=no')
    $workingTreeDirty = -not [string]::IsNullOrWhiteSpace($statusResult.Output)
    $dockerServerResult = Invoke-Docker -Arguments @('version', '--format', '{{.Server.Version}}')
    $dockerVersion = $dockerServerResult.Output.Trim()
    $trivyVersionResult = Invoke-Docker -Arguments @('run', '--rm', $TrivyImage, '--version')
    $trivyVersion = $trivyVersionResult.Output.Trim()

    Write-Host 'Creating a clean git archive snapshot of HEAD...'
    if (Test-Path $snapshotDirectory) {
        Remove-Item -Path $snapshotDirectory -Recurse -Force
    }
    New-Item -ItemType Directory -Force -Path $snapshotDirectory | Out-Null
    if (Test-Path $snapshotTar) {
        Remove-Item -Path $snapshotTar -Force
    }
    $archiveResult = Invoke-Native -FilePath 'git' -Arguments @(
        '-C', $repoRoot, 'archive', '--format=tar', "--output=$snapshotTar", 'HEAD'
    )
    if ($archiveResult.ExitCode -ne 0) {
        throw "git archive failed (exit $($archiveResult.ExitCode)): $($archiveResult.Output)"
    }
    $extractResult = Invoke-Native -FilePath 'tar' -Arguments @('-xf', $snapshotTar, '-C', $snapshotDirectory)
    if ($extractResult.ExitCode -ne 0) {
        throw "Extracting the git archive failed (exit $($extractResult.ExitCode)): $($extractResult.Output)"
    }

    $snapshotMount = "${snapshotDirectory}:/src:ro"
    $artifactMount = "${ArtifactDirectory}:/scan:ro"

    Write-Host 'Scanning the repository snapshot for secrets...'
    $secretScan = Invoke-TrivyScan -Name 'Repository secrets' `
        -JsonFile (Join-Path $ArtifactDirectory 'trivy-secret.json') `
        -FindingKind 'secret' `
        -Arguments @(
            '--volume', $snapshotMount,
            $TrivyImage, 'fs',
            '--scanners', 'secret',
            '--exit-code', '1',
            '--no-progress', '--quiet',
            '--format', 'json',
            '/src'
        )

    Write-Host 'Scanning dependency lockfiles for HIGH/CRITICAL vulnerabilities...'
    $dependencyScan = Invoke-TrivyScan -Name 'Dependency vulnerabilities' `
        -JsonFile (Join-Path $ArtifactDirectory 'trivy-dependency.json') `
        -FindingKind 'vuln' `
        -Arguments @(
            '--volume', $snapshotMount,
            $TrivyImage, 'fs',
            '--scanners', 'vuln',
            '--severity', 'HIGH,CRITICAL',
            '--exit-code', '1',
            '--no-progress', '--quiet',
            '--format', 'json',
            '/src'
        )

    Write-Host 'Saving the API image for scanning...'
    if (Test-Path $imageTar) {
        Remove-Item -Path $imageTar -Force
    }
    $saveResult = Invoke-Docker -Arguments @('save', '--output', $imageTar, $ImageTag)
    if ($saveResult.ExitCode -ne 0) {
        throw "docker save failed (exit $($saveResult.ExitCode)): $($saveResult.Output)"
    }

    Write-Host 'Scanning the API image for HIGH/CRITICAL vulnerabilities...'
    $imageScan = Invoke-TrivyScan -Name 'API image' `
        -JsonFile (Join-Path $ArtifactDirectory 'trivy-image.json') `
        -FindingKind 'vuln' `
        -Arguments @(
            '--volume', $artifactMount,
            $TrivyImage, 'image',
            '--input', '/scan/gymtracker-api-image.tar',
            '--scanners', 'vuln',
            '--severity', 'HIGH,CRITICAL',
            '--exit-code', '1',
            '--no-progress', '--quiet',
            '--format', 'json'
        )

    $scans = @($secretScan, $dependencyScan, $imageScan)
    $failedScans = @($scans | Where-Object { $_.Result -ne 'PASS' })
    $overall = if ($failedScans.Count -eq 0) { 'PASS' } else { 'FAIL' }

    $generatedAt = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')

    $markdown = New-Object System.Text.StringBuilder
    [void]$markdown.AppendLine('# WBS-10.4 security scan regression')
    [void]$markdown.AppendLine('')
    [void]$markdown.AppendLine("**Generated:** $generatedAt  ")
    [void]$markdown.AppendLine("**Result:** $overall  ")
    [void]$markdown.AppendLine("**Branch:** ``$branch``  ")
    [void]$markdown.AppendLine("**Commit:** ``$revision``  ")
    [void]$markdown.AppendLine("**Tracked working tree dirty:** $workingTreeDirty")
    [void]$markdown.AppendLine('')
    [void]$markdown.AppendLine('## Environment')
    [void]$markdown.AppendLine('')
    [void]$markdown.AppendLine('| Item | Value |')
    [void]$markdown.AppendLine('|---|---|')
    [void]$markdown.AppendLine("| Docker server | $dockerVersion |")
    [void]$markdown.AppendLine("| Trivy image | ``$TrivyImage`` |")
    [void]$markdown.AppendLine("| Trivy version | ``$trivyVersion`` |")
    [void]$markdown.AppendLine("| Repository source | clean ``git archive HEAD`` snapshot (tracked files only) |")
    [void]$markdown.AppendLine("| Image | ``$ImageTag`` built from ``backend/GymTracker.Api/Dockerfile`` |")
    [void]$markdown.AppendLine('')
    [void]$markdown.AppendLine('## Scans')
    [void]$markdown.AppendLine('')
    [void]$markdown.AppendLine('| Scan | Scope | Findings (HIGH/CRITICAL where applicable) | Result |')
    [void]$markdown.AppendLine('|---|---|---:|---|')
    foreach ($scan in $scans) {
        $scope = switch ($scan.Name) {
            'Repository secrets' { 'Tracked repository files' }
            'Dependency vulnerabilities' { 'Dependency lockfiles in the tracked snapshot' }
            'API image' { 'Locally built API container image' }
            default { '-' }
        }
        $resultText = if ($scan.Result -eq 'PASS') { 'PASS' } else { '**FAIL**' }
        [void]$markdown.AppendLine("| $($scan.Name) | $scope | $($scan.Findings) | $resultText |")
    }
    [void]$markdown.AppendLine('')

    $hasDetails = @($scans | Where-Object { $_.Findings -gt 0 -or $_.Error }).Count -gt 0
    if ($hasDetails) {
        [void]$markdown.AppendLine('## Findings and errors')
        [void]$markdown.AppendLine('')
        [void]$markdown.AppendLine('| Scan | Target | Rule / vulnerability | Severity |')
        [void]$markdown.AppendLine('|---|---|---|---|')
        foreach ($scan in $scans) {
            foreach ($detail in @($scan.Detail)) {
                [void]$markdown.AppendLine("| $($scan.Name) | ``$($detail.Target)`` | $($detail.RuleId) $($detail.Title) | $($detail.Severity) |")
            }
            if ($scan.Error) {
                [void]$markdown.AppendLine("| $($scan.Name) | - | $($scan.Error) | - |")
            }
        }
        [void]$markdown.AppendLine('')
    }

    if ($overall -eq 'PASS') {
        [void]$markdown.AppendLine('All three scans reported zero findings, matching the CI security gates.')
    }
    else {
        [void]$markdown.AppendLine('At least one scan failed. Review the JSON artifacts before releasing.')
    }

    Write-Utf8File -Path $reportPath -Content $markdown.ToString()

    $summary = [ordered]@{
        generatedAtUtc = $generatedAt
        result         = $overall
        environment    = [ordered]@{
            dockerServer     = $dockerVersion
            trivyImage       = $TrivyImage
            trivyVersion     = $trivyVersion
            branch           = $branch
            commit           = $revision
            workingTreeDirty = $workingTreeDirty
            imageTag         = $ImageTag
        }
        scans          = @($scans | ForEach-Object {
            [ordered]@{
                name     = $_.Name
                exitCode = $_.ExitCode
                findings = $_.Findings
                result   = $_.Result
                error    = $_.Error
                json     = [System.IO.Path]::GetFileName($_.JsonPath)
            }
        })
    }
    $json = $summary | ConvertTo-Json -Depth 6
    Write-Utf8File -Path $summaryPath -Content $json

    Write-Host "Scan regression result: $overall"
    Write-Host "Report: $reportPath"
    Write-Host "Summary: $summaryPath"
}
catch {
    $errorMessage = $_.Exception.Message
    Write-Host "Scan regression failed: $errorMessage" -ForegroundColor Red
}
finally {
    if (Test-Path $snapshotTar) {
        Remove-Item -Path $snapshotTar -Force
    }
    if (Test-Path $snapshotDirectory) {
        Remove-Item -Path $snapshotDirectory -Recurse -Force
    }
    if (-not $KeepImageTar -and (Test-Path $imageTar)) {
        Remove-Item -Path $imageTar -Force
    }
}

if (-not [string]::IsNullOrWhiteSpace($errorMessage)) {
    $failureReport = "# WBS-10.4 security scan regression`r`n`r`n**Result:** FAIL`r`n`r`n``````text`r`n$errorMessage`r`n``````"
    Write-Utf8File -Path $reportPath -Content $failureReport
    exit 1
}

if ($overall -ne 'PASS') {
    exit 1
}

exit 0
