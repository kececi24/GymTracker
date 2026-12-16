<#
.SYNOPSIS
    Rehearses a PostgreSQL backup/restore cycle with realistic user data for WBS-10.4.

.DESCRIPTION
    Starts two disposable PostgreSQL 17 containers:
      * a source database created with the real EF Core migration path and
        seeded with user data from seed.sql;
      * an empty restore database.

    It dumps the source with pg_dump (custom format), restores the dump with
    pg_restore, then compares every user table by row count and by a full-table
    MD5 digest. A few human-readable sample records are compared as well.

    The script writes:
      artifacts/wbs-10.4/restore-report.md
      artifacts/wbs-10.4/restore-summary.json

    It requires Docker Desktop but no host installation of psql, pg_dump,
    pg_restore, or Trivy. PostgreSQL client tools run inside the containers.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/restore-and-scan/restore-regression.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/restore-and-scan/restore-regression.ps1 -KeepDump
#>
[CmdletBinding()]
param(
    [string]$ArtifactDirectory = '',
    [int]$SourcePort = 55432,
    [int]$RestorePort = 55433,
    [string]$SourceContainer = 'gymtracker-wbs104-source',
    [string]$RestoreContainer = 'gymtracker-wbs104-restore',
    [string]$Database = 'gymtracker',
    [string]$RestoreDatabase = 'gymtracker_restore',
    [string]$DatabaseUser = 'gymtracker',
    [string]$DatabasePassword = 'wbs104-local-password',
    [string]$PostgresImage = 'postgres:17',
    [switch]$KeepDump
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

$seedPath = Join-Path $PSScriptRoot 'seed.sql'
$projectPath = Join-Path $repoRoot 'backend\GymTracker.Api'
$dumpPath = Join-Path $ArtifactDirectory 'gymtracker.dump'
$reportPath = Join-Path $ArtifactDirectory 'restore-report.md'
$summaryPath = Join-Path $ArtifactDirectory 'restore-summary.json'
$containerDumpPath = '/tmp/wbs104.dump'

$sourceStarted = $false
$restoreStarted = $false
$errorMessage = $null
$overall = 'FAIL'

# Windows PowerShell 5.1 turns native stderr into a terminating error when
# $ErrorActionPreference is 'Stop', even when the process succeeds. Every
# external command goes through this helper so exit codes are handled
# explicitly instead of relying on stream redirection quirks.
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

function Invoke-DockerChecked {
    param([string[]]$Arguments = @(), [string]$Description)
    $result = Invoke-Docker -Arguments $Arguments
    if ($result.ExitCode -ne 0) {
        throw "$Description failed (exit $($result.ExitCode)): $($result.Output)"
    }
}

function Assert-DockerAvailable {
    $result = Invoke-Docker -Arguments @('info', '--format', '{{.ServerVersion}}')
    if ($result.ExitCode -ne 0) {
        throw 'Docker daemon is not reachable. Start Docker Desktop and retry.'
    }
}

function Remove-ContainerIfExists {
    param([string]$Name)
    Invoke-Docker -Arguments @('rm', '--force', $Name) | Out-Null
}

function Wait-ForPostgres {
    param([string]$Container, [string]$DatabaseName, [int]$TimeoutSeconds = 120)
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        $probe = Invoke-Docker -Arguments @('exec', $Container, 'pg_isready', '-U', $DatabaseUser, '-d', $DatabaseName)
        if ($probe.ExitCode -eq 0) {
            return
        }
        Start-Sleep -Seconds 2
    }
    throw "PostgreSQL in container '$Container' did not become ready within $TimeoutSeconds seconds."
}

function Invoke-Psql {
    param([string]$Container, [string]$DatabaseName, [string]$Sql)
    # The SQL is passed through a temporary file because Windows PowerShell 5.1
    # strips embedded double quotes from arguments handed to native commands,
    # which would break quoted identifiers such as "__EFMigrationsHistory".
    $tempFile = Join-Path $env:TEMP ("wbs104-psql-" + [guid]::NewGuid().ToString('N') + '.sql')
    $encoding = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($tempFile, $Sql, $encoding)
    try {
        $command = 'docker exec -i {0} psql -U {1} -d {2} -At -v ON_ERROR_STOP=1 -f - < "{3}"' -f `
            $Container, $DatabaseUser, $DatabaseName, $tempFile
        $result = Invoke-Native -FilePath 'cmd.exe' -Arguments @('/c', $command)
    }
    finally {
        Remove-Item -Path $tempFile -Force -ErrorAction SilentlyContinue
    }
    if ($result.ExitCode -ne 0) {
        throw "psql failed in container '$Container' (exit $($result.ExitCode)): $($result.Output)"
    }
    return $result.Output.Trim()
}

function Get-TableNames {
    param([string]$Container, [string]$DatabaseName)
    $raw = Invoke-Psql -Container $Container -DatabaseName $DatabaseName `
        -Sql "SELECT tablename FROM pg_tables WHERE schemaname = 'public' AND tablename <> '__EFMigrationsHistory' ORDER BY tablename"
    return @($raw -split "`r?`n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
}

function Get-TableStats {
    param([string]$Container, [string]$DatabaseName, [string]$Table)
    $sql = "SELECT count(*) || '|' || coalesce(md5(string_agg(row_to_json(t)::text, E'\n' ORDER BY row_to_json(t)::text)), '') " +
        "FROM public.`"$Table`" t"
    $raw = Invoke-Psql -Container $Container -DatabaseName $DatabaseName -Sql $sql
    $parts = $raw -split '\|'
    if ($parts.Count -ne 2) {
        throw "Unexpected table statistics output for '$Table': $raw"
    }
    return [pscustomobject]@{
        Table  = $Table
        Rows   = [long]$parts[0]
        Digest = [string]$parts[1]
    }
}

function Get-MigrationState {
    param([string]$Container, [string]$DatabaseName)
    $raw = Invoke-Psql -Container $Container -DatabaseName $DatabaseName `
        -Sql 'SELECT count(*) || ''|'' || max("MigrationId") FROM "__EFMigrationsHistory"'
    $parts = $raw -split '\|'
    return [pscustomobject]@{
        Count  = [long]$parts[0]
        Latest = [string]$parts[1]
    }
}

function Format-ShortDigest {
    param([string]$Digest)
    if ([string]::IsNullOrEmpty($Digest)) { return '-' }
    return $Digest.Substring(0, 12)
}

function Format-MarkdownCell {
    param([string]$Value)
    if ($null -eq $Value) { return '' }
    return ($Value -replace '\|', '\|')
}

function Write-Utf8File {
    param([string]$Path, [string]$Content)
    $encoding = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $encoding)
}

try {
    Assert-DockerAvailable

    if (-not (Test-Path $seedPath)) {
        throw "Seed file not found: $seedPath"
    }
    if (-not (Test-Path $projectPath)) {
        throw "API project not found: $projectPath"
    }

    $dockerServerResult = Invoke-Docker -Arguments @('version', '--format', '{{.Server.Version}}')
    $dockerVersion = $dockerServerResult.Output.Trim()
    $branchResult = Invoke-Native -FilePath 'git' -Arguments @('-C', $repoRoot, 'rev-parse', '--abbrev-ref', 'HEAD')
    $branch = $branchResult.Output.Trim()
    $revisionResult = Invoke-Native -FilePath 'git' -Arguments @('-C', $repoRoot, 'rev-parse', 'HEAD')
    $revision = $revisionResult.Output.Trim()
    $statusResult = Invoke-Native -FilePath 'git' -Arguments @('-C', $repoRoot, 'status', '--porcelain', '--untracked-files=no')
    $workingTreeDirty = -not [string]::IsNullOrWhiteSpace($statusResult.Output)

    Remove-ContainerIfExists -Name $SourceContainer
    Remove-ContainerIfExists -Name $RestoreContainer

    Write-Host "Starting source PostgreSQL container '$SourceContainer' on port $SourcePort..."
    Invoke-DockerChecked -Description 'Starting the source database' -Arguments @(
        'run', '--detach', '--name', $SourceContainer,
        '--env', "POSTGRES_DB=$Database",
        '--env', "POSTGRES_USER=$DatabaseUser",
        '--env', "POSTGRES_PASSWORD=$DatabasePassword",
        '--publish', "127.0.0.1:${SourcePort}:5432",
        $PostgresImage
    )
    $sourceStarted = $true
    Wait-ForPostgres -Container $SourceContainer -DatabaseName $Database

    Write-Host 'Applying EF Core migrations to the source database...'
    Push-Location $repoRoot
    try {
        $toolRestore = Invoke-Native -FilePath 'dotnet' -Arguments @('tool', 'restore')
        if ($toolRestore.ExitCode -ne 0) {
            throw "dotnet tool restore failed (exit $($toolRestore.ExitCode)): $($toolRestore.Output)"
        }
        $connectionString = "Host=127.0.0.1;Port=$SourcePort;Database=$Database;Username=$DatabaseUser;Password=$DatabasePassword"
        $migrationResult = Invoke-Native -FilePath 'dotnet' -Arguments @(
            'ef', 'database', 'update',
            '--project', 'backend\GymTracker.Api',
            '--connection', $connectionString
        )
        if ($migrationResult.ExitCode -ne 0) {
            throw "dotnet ef database update failed (exit $($migrationResult.ExitCode)): $($migrationResult.Output)"
        }
    }
    finally {
        Pop-Location
    }

    Write-Host 'Seeding realistic user data...'
    $seedCommand = 'docker exec -i {0} psql -q -v ON_ERROR_STOP=1 -U {1} -d {2} < "{3}"' -f `
        $SourceContainer, $DatabaseUser, $Database, $seedPath
    $seedResult = Invoke-Native -FilePath 'cmd.exe' -Arguments @('/c', $seedCommand)
    if ($seedResult.ExitCode -ne 0) {
        throw "Seeding failed (exit $($seedResult.ExitCode)): $($seedResult.Output)"
    }

    Write-Host 'Collecting source table statistics...'
    $tables = Get-TableNames -Container $SourceContainer -DatabaseName $Database
    if ($tables.Count -eq 0) {
        throw 'No user tables were found in the source database.'
    }
    $sourceStats = @{}
    foreach ($table in $tables) {
        $sourceStats[$table] = Get-TableStats -Container $SourceContainer -DatabaseName $Database -Table $table
    }
    $sourceMigrations = Get-MigrationState -Container $SourceContainer -DatabaseName $Database

    Write-Host 'Creating a custom-format dump...'
    Invoke-DockerChecked -Description 'pg_dump' -Arguments @(
        'exec', $SourceContainer, 'pg_dump', '-U', $DatabaseUser, '-d', $Database,
        '--format=custom', "--file=$containerDumpPath"
    )
    Invoke-DockerChecked -Description 'Copying the dump out of the container' -Arguments @(
        'cp', "${SourceContainer}:$containerDumpPath", $dumpPath
    )

    $dumpInfo = Get-Item -Path $dumpPath
    $dumpHash = (Get-FileHash -Path $dumpPath -Algorithm SHA256).Hash.ToLowerInvariant()

    Write-Host "Starting restore PostgreSQL container '$RestoreContainer' on port $RestorePort..."
    Invoke-DockerChecked -Description 'Starting the restore database' -Arguments @(
        'run', '--detach', '--name', $RestoreContainer,
        '--env', "POSTGRES_DB=$RestoreDatabase",
        '--env', "POSTGRES_USER=$DatabaseUser",
        '--env', "POSTGRES_PASSWORD=$DatabasePassword",
        '--publish', "127.0.0.1:${RestorePort}:5432",
        $PostgresImage
    )
    $restoreStarted = $true
    Wait-ForPostgres -Container $RestoreContainer -DatabaseName $RestoreDatabase

    Write-Host 'Restoring the dump into the empty database...'
    Invoke-DockerChecked -Description 'Copying the dump into the restore container' -Arguments @(
        'cp', $dumpPath, "${RestoreContainer}:$containerDumpPath"
    )
    Invoke-DockerChecked -Description 'pg_restore' -Arguments @(
        'exec', $RestoreContainer, 'pg_restore', '-U', $DatabaseUser, '-d', $RestoreDatabase,
        '--no-owner', '--no-privileges', '--exit-on-error', $containerDumpPath
    )

    Write-Host 'Comparing restored table statistics...'
    $comparison = @()
    $mismatches = @()
    foreach ($table in $tables) {
        $restored = Get-TableStats -Container $RestoreContainer -DatabaseName $RestoreDatabase -Table $table
        $source = $sourceStats[$table]
        $row = [pscustomobject]@{
            Table         = $table
            SourceRows    = $source.Rows
            RestoreRows   = $restored.Rows
            SourceDigest  = $source.Digest
            RestoreDigest = $restored.Digest
            Match         = ($source.Rows -eq $restored.Rows) -and ($source.Digest -eq $restored.Digest)
        }
        $comparison += $row
        if (-not $row.Match) {
            $mismatches += $table
        }
    }
    $restoreMigrations = Get-MigrationState -Container $RestoreContainer -DatabaseName $RestoreDatabase
    if ($sourceMigrations.Count -ne $restoreMigrations.Count -or $sourceMigrations.Latest -ne $restoreMigrations.Latest) {
        $mismatches += '__EFMigrationsHistory'
    }

    $sampleChecks = @(
        [pscustomobject]@{
            Name     = 'Owner profile'
            Sql      = "SELECT display_name || '|' || primary_goal || '|' || weight_kg FROM user_accounts WHERE firebase_uid = 'wbs104-owner-hamza'"
            Expected = 'Hamza Cevikbas|muscle_gain|78.40'
        },
        [pscustomobject]@{
            Name     = 'Published program snapshot'
            Sql      = "SELECT name || '|v' || current_version_number || '|published=' || (published_version_id IS NOT NULL) FROM training_programs WHERE id = '11111111-1111-4111-8111-111111111111'"
            Expected = 'Full Body Foundation|v2|published=true'
        },
        [pscustomobject]@{
            Name     = 'Owner workout volume'
            Sql      = "SELECT count(*) || ' sets, ' || sum(s.repetitions) || ' reps' FROM workout_records w JOIN workout_sets s ON s.workout_id = w.id WHERE w.owner_uid = 'wbs104-owner-hamza'"
            Expected = '12 sets, 67 reps'
        },
        [pscustomobject]@{
            Name     = 'Owner coach messages'
            Sql      = "SELECT count(*) FROM coach_messages m JOIN coach_conversations c ON c.id = m.conversation_id WHERE c.owner_uid = 'wbs104-owner-hamza'"
            Expected = '4'
        }
    )

    $sampleResults = @()
    $sampleMismatches = @()
    foreach ($check in $sampleChecks) {
        $sourceValue = Invoke-Psql -Container $SourceContainer -DatabaseName $Database -Sql $check.Sql
        $restoreValue = Invoke-Psql -Container $RestoreContainer -DatabaseName $RestoreDatabase -Sql $check.Sql
        $match = ($sourceValue -eq $restoreValue) -and ($sourceValue -eq $check.Expected)
        $sampleResults += [pscustomobject]@{
            Name         = $check.Name
            SourceValue  = $sourceValue
            RestoreValue = $restoreValue
            Expected     = $check.Expected
            Match        = $match
        }
        if (-not $match) {
            $sampleMismatches += $check.Name
        }
    }

    if ($mismatches.Count -eq 0 -and $sampleMismatches.Count -eq 0) {
        $overall = 'PASS'
    }
    else {
        $overall = 'FAIL'
    }

    $generatedAt = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    $nonEmptyTables = @($comparison | Where-Object { $_.SourceRows -gt 0 }).Count

    $markdown = New-Object System.Text.StringBuilder
    [void]$markdown.AppendLine('# WBS-10.4 database restore regression')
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
    [void]$markdown.AppendLine("| PostgreSQL image | ``$PostgresImage`` |")
    [void]$markdown.AppendLine("| Source database | $Database on 127.0.0.1:$SourcePort in a disposable container |")
    [void]$markdown.AppendLine("| Restore database | $RestoreDatabase on 127.0.0.1:$RestorePort in a disposable container |")
    [void]$markdown.AppendLine("| Dump format | PostgreSQL custom format (``pg_dump --format=custom``) |")
    [void]$markdown.AppendLine("| Dump size | $($dumpInfo.Length) bytes |")
    [void]$markdown.AppendLine("| Dump SHA-256 | ``$dumpHash`` |")
    [void]$markdown.AppendLine("| Applied migrations | $($sourceMigrations.Count); latest ``$($sourceMigrations.Latest)`` |")
    [void]$markdown.AppendLine('')
    [void]$markdown.AppendLine('## Table comparison')
    [void]$markdown.AppendLine('')
    [void]$markdown.AppendLine("Every table is compared by row count and by an MD5 digest of all rows (``row_to_json`` ordered by JSON text). $nonEmptyTables of $($comparison.Count) tables contain data after seeding.")
    [void]$markdown.AppendLine('')
    [void]$markdown.AppendLine('| Table | Source rows | Restored rows | Source digest | Restored digest | Match |')
    [void]$markdown.AppendLine('|---|---:|---:|---|---|---|')
    foreach ($row in $comparison) {
        $matchText = if ($row.Match) { 'Yes' } else { '**No**' }
        [void]$markdown.AppendLine("| ``$($row.Table)`` | $($row.SourceRows) | $($row.RestoreRows) | ``$(Format-ShortDigest $row.SourceDigest)`` | ``$(Format-ShortDigest $row.RestoreDigest)`` | $matchText |")
    }
    [void]$markdown.AppendLine('')
    [void]$markdown.AppendLine('## Sample records')
    [void]$markdown.AppendLine('')
    [void]$markdown.AppendLine('| Check | Expected | Source | Restored | Match |')
    [void]$markdown.AppendLine('|---|---|---|---|---|')
    foreach ($sample in $sampleResults) {
        $matchText = if ($sample.Match) { 'Yes' } else { '**No**' }
        [void]$markdown.AppendLine("| $($sample.Name) | $(Format-MarkdownCell $sample.Expected) | $(Format-MarkdownCell $sample.SourceValue) | $(Format-MarkdownCell $sample.RestoreValue) | $matchText |")
    }
    [void]$markdown.AppendLine('')
    if ($overall -eq 'PASS') {
        [void]$markdown.AppendLine('All row counts, full-table digests, migration state, and sample records matched. The restore completed with no errors.')
    }
    else {
        [void]$markdown.AppendLine("Mismatches: $((@($mismatches) + @($sampleMismatches)) -join ', ').")
    }

    Write-Utf8File -Path $reportPath -Content $markdown.ToString()

    $summary = [ordered]@{
        generatedAtUtc  = $generatedAt
        result          = $overall
        environment     = [ordered]@{
            dockerServer     = $dockerVersion
            postgresImage    = $PostgresImage
            branch           = $branch
            commit           = $revision
            workingTreeDirty = $workingTreeDirty
        }
        database        = [ordered]@{
            user            = $DatabaseUser
            sourceDatabase  = $Database
            sourcePort      = $SourcePort
            restoreDatabase = $RestoreDatabase
            restorePort     = $RestorePort
        }
        dump            = [ordered]@{
            format = 'postgres-custom'
            bytes  = $dumpInfo.Length
            sha256 = $dumpHash
        }
        migrations      = [ordered]@{
            count  = $sourceMigrations.Count
            latest = $sourceMigrations.Latest
        }
        tables          = $comparison
        samples         = $sampleResults
        mismatches      = @($mismatches) + @($sampleMismatches)
    }
    $json = $summary | ConvertTo-Json -Depth 8
    Write-Utf8File -Path $summaryPath -Content $json

    Write-Host "Restore rehearsal result: $overall"
    Write-Host "Report: $reportPath"
    Write-Host "Summary: $summaryPath"
}
catch {
    $errorMessage = $_.Exception.Message
    Write-Host "Restore rehearsal failed: $errorMessage" -ForegroundColor Red
}
finally {
    if ($sourceStarted) {
        Invoke-Docker -Arguments @('rm', '--force', $SourceContainer) | Out-Null
    }
    if ($restoreStarted) {
        Invoke-Docker -Arguments @('rm', '--force', $RestoreContainer) | Out-Null
    }
    if (-not $KeepDump -and (Test-Path $dumpPath)) {
        Remove-Item -Path $dumpPath -Force
    }
}

if (-not [string]::IsNullOrWhiteSpace($errorMessage)) {
    $failureReport = "# WBS-10.4 database restore regression`r`n`r`n**Result:** FAIL`r`n`r`n``````text`r`n$errorMessage`r`n``````"
    Write-Utf8File -Path $reportPath -Content $failureReport
    exit 1
}

if ($overall -ne 'PASS') {
    exit 1
}

exit 0
