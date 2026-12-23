[CmdletBinding()]
param(
    [ValidateSet('Chrome', 'Android')]
    [string]$Target = 'Chrome',

    [string]$DeviceId
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$mobilePath = (Resolve-Path (Join-Path $PSScriptRoot '../../mobile')).Path

Get-Command flutter -ErrorAction Stop | Out-Null
$firebaseFiles = @('lib/firebase_options.dart')
if ($Target -eq 'Android') {
    if ([string]::IsNullOrWhiteSpace($DeviceId)) {
        throw 'Start an Android emulator and pass its ID with -DeviceId. Run flutter devices to find the ID.'
    }
    $firebaseFiles += 'android/app/google-services.json'
    $runArguments = @('-d', $DeviceId, '--dart-define=API_BASE_URL=http://10.0.2.2:8080')
}
else {
    if ($PSBoundParameters.ContainsKey('DeviceId')) {
        throw '-DeviceId is supported for the Android target.'
    }
    $runArguments = @('-d', 'chrome', '--web-port=7357', '--dart-define=API_BASE_URL=http://localhost:8080')
}

foreach ($firebaseFile in $firebaseFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $mobilePath $firebaseFile) -PathType Leaf)) {
        throw "Missing mobile/$firebaseFile. Follow Firebase local setup in README.md."
    }
}

& (Join-Path $PSScriptRoot 'start-backend.ps1')

Push-Location $mobilePath
try {
    flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) {
        throw 'Flutter dependency resolution failed.'
    }

    flutter run @runArguments
    $flutterExitCode = $LASTEXITCODE
}
finally {
    Pop-Location
}

exit $flutterExitCode
