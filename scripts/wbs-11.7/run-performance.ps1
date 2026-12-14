<#
.SYNOPSIS
    Runs the WBS-11.7 non-AI performance measurement against a seeded Compose database.

.DESCRIPTION
    Starts (or reuses) the Compose stack, then starts a dedicated API container
    on 127.0.0.1:8081 with development tokens enabled. The public Compose API on
    8080 keeps development tokens disabled.

    The dedicated container seeds 100 deterministic users and 10,000 workout
    sets through the real API, then measures ten concurrent simulated users for
    five minutes. Results are written to artifacts/wbs-11.7/:
      seed.log
      load.log
      load-results.json
      load-report.md
      environment.json

    The script fails when the overall p95 exceeds the target or the error rate
    exceeds 0.5%. AI and sign-in endpoints are excluded, matching NFR-04.

.PARAMETER BaseUrl
    Base URL of the dedicated development-token API. Default http://127.0.0.1:8081.

.PARAMETER Users
    Seeded user count. Default 100.

.PARAMETER WorkoutsPerUser
    Workouts per seeded user. Default 50; with two sets each this yields 10,000 sets.

.PARAMETER LoadUsers
    Concurrent simulated users during the measurement. Default 10.

.PARAMETER DurationSeconds
    Measurement window. Default 300.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/wbs-11.7/run-performance.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/wbs-11.7/run-performance.ps1 -SkipComposeBuild -SkipSeed
#>
[CmdletBinding()]
param(
    [string]$BaseUrl = 'http://127.0.0.1:8081',
    [int]$ApiPort = 8081,
    [int]$Users = 100,
    [int]$WorkoutsPerUser = 50,
    [int]$SetsPerWorkout = 2,
    [int]$LoadUsers = 10,
    [int]$DurationSeconds = 300,
    [int]$WarmupSeconds = 20,
    [int]$ThinkTimeMs = 200,
    [string]$ApiContainer = 'gymtracker-wbs117-api',
    [string]$ApiImage = 'gymtracker-api:local',
    [switch]$SkipComposeBuild,
    [switch]$SkipSeed
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$artifactDirectory = Join-Path $repoRoot 'artifacts\wbs-11.7'
New-Item -ItemType Directory -Force -Path $artifactDirectory | Out-Null
$clientProject = Join-Path $repoRoot 'scripts\wbs-11.7\load-client\LoadClient.csproj'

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

function Write-Utf8 {
    param([string]$Path, [string]$Content)
    [System.IO.File]::WriteAllText($Path, $Content, (New-Object System.Text.UTF8Encoding($false)))
}

function Wait-ForHealth {
    param([string]$Url, [int]$TimeoutSeconds = 120)
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        try {
            $response = Invoke-WebRequest -UseBasicParsing -Uri $Url -TimeoutSec 5
            if ($response.StatusCode -eq 200) {
                return
            }
        }
        catch {
            Start-Sleep -Seconds 2
        }
    }
    throw "Service at $Url did not become healthy within $TimeoutSeconds seconds."
}

function Get-ComposeNetwork {
    $containerId = (Invoke-NativeChecked -FilePath 'docker' -Arguments @('compose', 'ps', '-q', 'db') -Description 'docker compose ps db').Output.Trim()
    if ([string]::IsNullOrWhiteSpace($containerId)) {
        throw 'The Compose database container is not running.'
    }
    $network = (Invoke-NativeChecked -FilePath 'docker' -Arguments @('inspect', '-f', '{{range $name, $_ := .NetworkSettings.Networks}}{{$name}}{{end}}', $containerId) -Description 'inspect db network').Output.Trim()
    if ([string]::IsNullOrWhiteSpace($network)) {
        throw 'Could not determine the Compose network for the database container.'
    }
    return $network
}

function Get-DotEnvPassword {
    $envPath = Join-Path $repoRoot '.env'
    if (-not (Test-Path $envPath)) {
        Copy-Item (Join-Path $repoRoot '.env.example') $envPath
        Write-Host 'Created .env from .env.example.'
    }
    $line = Get-Content $envPath | Where-Object { $_ -match '^\s*POSTGRES_PASSWORD\s*=' } | Select-Object -First 1
    if ($null -eq $line) {
        throw 'POSTGRES_PASSWORD is missing from .env.'
    }
    $password = ($line -replace '^\s*POSTGRES_PASSWORD\s*=\s*', '').Trim()
    if ([string]::IsNullOrWhiteSpace($password)) {
        throw 'POSTGRES_PASSWORD is empty in .env.'
    }
    return $password
}

function Stop-ApiContainer {
    Invoke-Native -FilePath 'docker' -Arguments @('rm', '-f', $ApiContainer) | Out-Null
}

function Get-DatabaseCounts {
    param([string]$Password)
    $counts = [ordered]@{}
    $tables = @('user_accounts', 'training_programs', 'scheduled_sessions', 'workout_records', 'workout_sets')
    foreach ($table in $tables) {
        $query = "select count(*) from $table;"
        $result = Invoke-Native -FilePath 'docker' -Arguments @('compose', 'exec', '-T', 'db', 'psql', '-U', 'gymtracker', '-d', 'gymtracker', '-t', '-A', '-c', $query)
        if ($result.ExitCode -eq 0) {
            $counts[$table] = [long]($result.Output.Trim())
        }
        else {
            $counts[$table] = $null
        }
    }
    return $counts
}

$password = Get-DotEnvPassword
$composeStarted = $false
$apiStarted = $false
$loadExitCode = 1

try {
    Write-Host 'Ensuring the Compose stack is running...'
    if (-not $SkipComposeBuild) {
        Invoke-NativeChecked -FilePath 'docker' -Arguments @('compose', 'up', '--build', '-d') -Description 'docker compose up --build -d' | Out-Null
        $composeStarted = $true
    }
    else {
        Invoke-NativeChecked -FilePath 'docker' -Arguments @('compose', 'up', '-d') -Description 'docker compose up -d' | Out-Null
    }
    Wait-ForHealth -Url 'http://127.0.0.1:8080/health'
    $network = Get-ComposeNetwork
    Write-Host "Compose network: $network"

    Stop-ApiContainer
    $connectionString = "Host=db;Database=gymtracker;Username=gymtracker;Password=$password"
    $runArguments = @(
        'run', '-d', '--name', $ApiContainer,
        '--network', $network,
        '-p', "127.0.0.1:${ApiPort}:8080",
        '-e', "ConnectionStrings__GymTracker=$connectionString",
        '-e', 'Database__MigrateOnStartup=false',
        '-e', 'FirebaseAuth__AllowDevelopmentTokens=true',
        '-e', 'ASPNETCORE_ENVIRONMENT=Development',
        '-e', 'ASPNETCORE_HTTP_PORTS=8080',
        $ApiImage
    )
    Invoke-NativeChecked -FilePath 'docker' -Arguments $runArguments -Description 'start development-token API' | Out-Null
    $apiStarted = $true
    Wait-ForHealth -Url "$BaseUrl/health"

    if (-not $SkipSeed) {
        Write-Host 'Seeding 100 users and 10,000 workout sets through the API...'
        $seedArguments = @(
            'run', '--project', $clientProject, '--configuration', 'Release', '--',
            'seed', '--base-url', $BaseUrl,
            '--users', "$Users",
            '--workouts-per-user', "$WorkoutsPerUser",
            '--sets-per-workout', "$SetsPerWorkout"
        )
        $seed = Invoke-Native -FilePath 'dotnet' -Arguments $seedArguments
        Write-Utf8 -Path (Join-Path $artifactDirectory 'seed.log') -Content ($seed.Output + "`n")
        if ($seed.ExitCode -ne 0) {
            throw "Seeding failed (exit $($seed.ExitCode)). See artifacts/wbs-11.7/seed.log."
        }
        Write-Host $seed.Output
    }
    else {
        Write-Host 'Skipping seeding (-SkipSeed).'
    }

    $counts = Get-DatabaseCounts -Password $password
    Write-Host "Database counts: $($counts | ConvertTo-Json -Compress)"

    Write-Host "Measuring for $DurationSeconds seconds with $LoadUsers concurrent users..."
    $loadArguments = @(
        'run', '--project', $clientProject, '--configuration', 'Release', '--',
        'run', '--base-url', $BaseUrl,
        '--users', "$LoadUsers",
        '--duration-seconds', "$DurationSeconds",
        '--warmup-seconds', "$WarmupSeconds",
        '--think-time-ms', "$ThinkTimeMs",
        '--output', $artifactDirectory
    )
    $load = Invoke-Native -FilePath 'dotnet' -Arguments $loadArguments
    Write-Utf8 -Path (Join-Path $artifactDirectory 'load.log') -Content ($load.Output + "`n")
    Write-Host $load.Output
    $loadExitCode = $load.ExitCode

    $imageId = (Invoke-Native -FilePath 'docker' -Arguments @('inspect', '--format', '{{.Id}}', $ApiImage)).Output.Trim()
    $fvmFlutter = Join-Path $repoRoot 'mobile\.fvm\flutter_sdk\bin\flutter.bat'
    if (Test-Path $fvmFlutter) {
        $flutterExe = $fvmFlutter
    }
    else {
        $flutterExe = 'flutter'
    }
    $flutterOutput = (Invoke-Native -FilePath $flutterExe -Arguments @('--version')).Output
    $flutterVersion = ($flutterOutput.Split("`n") | Where-Object { $_ -match '^Flutter ' } | Select-Object -First 1)
    if ([string]::IsNullOrWhiteSpace($flutterVersion)) {
        $flutterVersion = 'unavailable'
    }
    else {
        $flutterVersion = $flutterVersion.Trim()
    }
    $environment = [pscustomobject]@{
        measuredAtUtc = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
        baseUrl       = $BaseUrl
        apiImage      = $ApiImage
        apiImageId    = $imageId
        seededUsers   = $Users
        workoutsPerUser = $WorkoutsPerUser
        setsPerWorkout = $SetsPerWorkout
        databaseCounts = $counts
        toolchain     = [pscustomobject]@{
            dotnet  = (Invoke-Native -FilePath 'dotnet' -Arguments @('--version')).Output.Trim()
            docker  = (Invoke-Native -FilePath 'docker' -Arguments @('version', '--format', '{{.Server.Version}}')).Output.Trim()
            flutter = $flutterVersion
        }
        loadExitCode  = $loadExitCode
    }
    Write-Utf8 -Path (Join-Path $artifactDirectory 'environment.json') -Content (($environment | ConvertTo-Json -Depth 6) + "`n")
}
finally {
    if ($apiStarted) {
        Stop-ApiContainer
    }
}

if ($loadExitCode -ne 0) {
    throw "The load measurement did not meet the target (exit $loadExitCode). See artifacts/wbs-11.7/load-report.md."
}

Write-Host "Performance evidence written to $artifactDirectory"
