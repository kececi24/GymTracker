[CmdletBinding()]
param(
    [string[]]$TestArguments = @(),

    [ValidateNotNullOrEmpty()]
    [string]$PostgresImage = 'postgres:17'
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$containerName = 'gymtracker-tests-' + [guid]::NewGuid().ToString('N').Substring(0, 12)
$previousConnection = $env:ConnectionStrings__GymTracker
$containerId = $null
$testExitCode = 1

Get-Command docker, dotnet -ErrorAction Stop | Out-Null
Push-Location $repoRoot
try {
    $createdId = docker create --name $containerName --publish '127.0.0.1::5432' `
        --env 'POSTGRES_DB=gymtracker' --env 'POSTGRES_USER=gymtracker' `
        --env 'POSTGRES_PASSWORD=gymtracker-ci' $PostgresImage
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not create the test PostgreSQL container. Check that Docker is running.'
    }
    $containerId = $createdId

    docker start $containerId | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "Could not start PostgreSQL container $containerName."
    }

    $ready = $false
    $deadline = [DateTime]::UtcNow.AddSeconds(60)
    while ([DateTime]::UtcNow -lt $deadline) {
        docker exec $containerId pg_isready -h 127.0.0.1 -U gymtracker -d gymtracker | Out-Null
        if ($LASTEXITCODE -eq 0) {
            $ready = $true
            break
        }
        Start-Sleep -Seconds 1
    }
    if (-not $ready) {
        docker logs --tail 30 $containerId
        throw 'Test PostgreSQL did not become ready within 60 seconds.'
    }

    $portMapping = docker port $containerId 5432/tcp
    if ($LASTEXITCODE -ne 0 -or $portMapping -notmatch '^127\.0\.0\.1:(\d+)$') {
        throw "Could not determine the host port for $containerName."
    }
    $port = $Matches[1]
    $env:ConnectionStrings__GymTracker = "Host=127.0.0.1;Port=$port;Database=gymtracker;Username=gymtracker;Password=gymtracker-ci"

    dotnet test GymTracker.slnx @TestArguments
    $testExitCode = $LASTEXITCODE
}
finally {
    $env:ConnectionStrings__GymTracker = $previousConnection
    Pop-Location
    if ($containerId) {
        docker rm --force --volumes $containerId | Out-Null
        if ($LASTEXITCODE -ne 0) {
            Write-Warning "Could not remove $containerName. Retry with docker rm --force --volumes $containerName."
            if ($testExitCode -eq 0) {
                $testExitCode = 1
            }
        }
    }
}

exit $testExitCode
