[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$healthUrl = 'http://127.0.0.1:8080/health'

Get-Command docker -ErrorAction Stop | Out-Null
if (-not (Test-Path -LiteralPath (Join-Path $repoRoot '.env') -PathType Leaf) -and
    -not $env:POSTGRES_PASSWORD) {
    throw 'Copy .env.example to .env and set POSTGRES_PASSWORD before starting the backend.'
}

Push-Location $repoRoot
try {
    docker compose up --build -d
    if ($LASTEXITCODE -ne 0) {
        throw 'Docker Compose failed to start the backend.'
    }

    $deadline = [DateTime]::UtcNow.AddSeconds(90)
    do {
        try {
            $response = Invoke-RestMethod -Uri $healthUrl -TimeoutSec 3
            if ($response.status -eq 'ok') {
                Write-Host "GymTracker API is ready at $healthUrl."
                return
            }
        }
        catch {
            Write-Verbose $_.Exception.Message
        }
        Start-Sleep -Seconds 1
    } while ([DateTime]::UtcNow -lt $deadline)

    throw "The API did not become ready at $healthUrl. Run docker compose logs api from the repository root."
}
finally {
    Pop-Location
}
