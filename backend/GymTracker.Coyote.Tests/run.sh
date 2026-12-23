#!/usr/bin/env bash
set -euo pipefail
export COYOTE_CLI_TELEMETRY_OPTOUT=1 DOTNET_CLI_TELEMETRY_OPTOUT=1

# With no arguments, explore all scenarios. To replay a downloaded failure:
#   bash backend/GymTracker.Coyote.Tests/run.sh replay METHOD /path/to/failure.trace
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
methods=(GlobalAndProviderRequestLimits ImageChargesRespectSpendLimits ResetAndReservationAreAtomic)
trace=
if (( $# != 0 )); then
    if [[ $# != 3 || $1 != replay || ! -f $3 ]]; then
        echo "Usage: bash $0 [replay METHOD /path/to/existing.trace]" >&2
        exit 2
    fi
    method="$2"
    trace="$(cd -- "$(dirname -- "$3")" && pwd)/$(basename -- "$3")"
fi

# Never rewrite a normal build or a directory used by another invocation.
cd -- "$here"
mkdir -p bin/coyote
work="$(mktemp -d "$here/bin/coyote/run.XXXXXX")"
echo "Coyote working directory: $work"
dotnet publish GymTracker.Coyote.Tests.csproj -c Release -f net10.0 -o "$work/assemblies"
dotnet tool install Microsoft.Coyote.CLI --version 1.8.0 --framework net10.0 --tool-path "$work/tools"
cp rewrite.json "$work/"
cd -- "$work"
./tools/coyote rewrite rewrite.json

assembly=assemblies/GymTracker.Coyote.Tests.dll
if [[ -n $trace ]]; then
    exec ./tools/coyote replay "$assembly" "$trace" --method "$method"
fi

# Keep each scenario's trace independently; run the rest even if one finds a bug.
result=0
for method in "${methods[@]}"; do
    echo "Exploring $method"
    if ! ./tools/coyote test "$assembly" --method "$method" --iterations 50 --seed 314159 \
        --max-steps 3000 --enable-memory-access-races --strict --outdir "traces/$method"; then
        result=1
    fi
done
exit "$result"
