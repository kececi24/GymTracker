<#
.SYNOPSIS
    Deploys the latest main from origin to the existing GymVia staging VM.
.PARAMETER EnvFile
    Deployment settings file. Defaults to .env at the repository root.
#>
#Requires -Version 7.0
[CmdletBinding()]
param([string]$EnvFile = '')

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$repoRoot = Split-Path -Parent $PSScriptRoot
if (!$EnvFile) {
    $EnvFile = Join-Path $repoRoot '.env'
}

function Invoke-Native {
    param([string]$Command, [string[]]$Arguments)
    & $Command @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Command failed with exit code $LASTEXITCODE."
    }
}

$settings = @{}
foreach ($line in Get-Content -LiteralPath $EnvFile) {
    if ($line -match '^\s*(GYMVIA_DEPLOY_[A-Z_]+)\s*=\s*(.*?)\s*$') {
        $name = $Matches[1]
        $value = $Matches[2]
        if ($value -match '^"(.*)"$' -or $value -match "^'(.*)'$") {
            $value = $Matches[1]
        }
        if ($settings.ContainsKey($name)) {
            throw "Duplicate $name in the deployment settings file."
        }
        $settings[$name] = $value
    }
}

foreach ($name in 'GYMVIA_DEPLOY_HOST', 'GYMVIA_DEPLOY_USER', 'GYMVIA_DEPLOY_SSH_KEY', 'GYMVIA_DEPLOY_PUBLIC_URL') {
    if ([string]::IsNullOrWhiteSpace($settings[$name])) {
        throw "Set $name in the deployment settings file."
    }
}
if ($settings['GYMVIA_DEPLOY_USER'] -cnotmatch '^[a-z_][a-z0-9_-]*$' -or
    $settings['GYMVIA_DEPLOY_HOST'] -notmatch '^[a-z0-9][a-z0-9.-]*$') {
    throw 'Use a valid Linux SSH username and an IPv4 address or hostname.'
}
$publicUrl = $null
if (![Uri]::TryCreate($settings['GYMVIA_DEPLOY_PUBLIC_URL'], [UriKind]::Absolute, [ref]$publicUrl) -or
    $publicUrl.Scheme -ne 'https' -or $publicUrl.UserInfo -or $publicUrl.Query -or
    $publicUrl.Fragment -or $publicUrl.AbsolutePath -ne '/') {
    throw 'GYMVIA_DEPLOY_PUBLIC_URL must be a base HTTPS URL.'
}
$sshKey = (Get-Item -LiteralPath $settings['GYMVIA_DEPLOY_SSH_KEY']).FullName
$target = "$($settings['GYMVIA_DEPLOY_USER'])@$($settings['GYMVIA_DEPLOY_HOST'])"
$sshOptions = @('-o', 'BatchMode=yes', '-o', 'IdentitiesOnly=yes', '-o', 'StrictHostKeyChecking=yes',
    '-o', 'ConnectTimeout=10', '-o', 'ServerAliveInterval=15', '-o', 'ServerAliveCountMax=4', '-i', $sshKey)

Get-Command git, docker, ssh, scp -ErrorAction Stop | Out-Null
if ((Invoke-Native docker @('version', '--format', '{{.Server.Os}}')) -ne 'linux') {
    throw 'Start Docker Desktop in Linux container mode.'
}
$origin = Invoke-Native git @('-C', $repoRoot, 'remote', 'get-url', 'origin')
if ((Invoke-Native ssh ($sshOptions + @($target,
        "command -v python3 >/dev/null && sudo -n docker info --format '{{.OSType}}/{{.Architecture}}'"))) -ne 'linux/x86_64') {
    throw 'The VM needs Python 3, passwordless sudo, and an x86-64 Linux Docker engine.'
}

$temporaryDirectory = [IO.Directory]::CreateTempSubdirectory('gymvia-deploy-').FullName
$remoteDirectory = $null
try {
    $source = Join-Path $temporaryDirectory 'source'
    Invoke-Native git @('clone', '--depth', '1', '--single-branch', '--branch', 'main', '--no-tags', '--', $origin, $source)
    $revision = Invoke-Native git @('-C', $source, 'rev-parse', 'HEAD')
    if ($revision -cnotmatch '^[0-9a-f]{40}$') {
        throw 'Could not resolve the cloned main commit.'
    }
    $image = "gymvia-api:staging-$revision"
    $archive = Join-Path $temporaryDirectory 'api.tar'
    Write-Host "Building staging API from main at $revision"
    Invoke-Native docker @('buildx', 'build', '--platform', 'linux/amd64', '--load',
        '--label', "org.opencontainers.image.revision=$revision",
        '-f', (Join-Path $source 'backend/GymTracker.Api/Dockerfile'), '-t', $image, $source)
    Invoke-Native docker @('image', 'save', '-o', $archive, $image)

    $uploadDirectory = Invoke-Native ssh ($sshOptions + @($target, 'mktemp -d /tmp/gymvia-deploy.XXXXXXXX'))
    if ($uploadDirectory -cnotmatch '^/tmp/gymvia-deploy\.[a-zA-Z0-9]{8}$') {
        throw 'Unexpected VM upload directory.'
    }
    $remoteDirectory = $uploadDirectory
    Invoke-Native scp ($sshOptions + @($archive, "${target}:$remoteDirectory/api.tar"))

    $helper = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'deploy-staging-api.py')
    $helper | & ssh @sshOptions $target "sudo -n python3 -u - $remoteDirectory/api.tar $revision"
    if ($LASTEXITCODE -ne 0) {
        throw "VM deployment failed with exit code $LASTEXITCODE. Review the VM output above."
    }

    $healthUrl = [Uri]::new($publicUrl, '/health')
    $health = Invoke-RestMethod -Uri $healthUrl -TimeoutSec 15 -MaximumRedirection 0
    if ($health.status -ne 'ok') {
        throw "Public health check did not return status=ok at $healthUrl."
    }
    Write-Host "Staging API $revision passed $healthUrl"
}
finally {
    if ($remoteDirectory) {
        try {
            Invoke-Native ssh ($sshOptions + @($target, "rm -f -- $remoteDirectory/api.tar && rmdir -- $remoteDirectory"))
        }
        catch {
            Write-Warning "Could not clean up the VM upload directory $remoteDirectory."
        }
    }
    Remove-Item -LiteralPath $temporaryDirectory -Recurse -Force
}
