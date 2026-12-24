# Backend property and concurrency tests

Run these from the repository root with the .NET 10 SDK. Neither suite needs a database, API key, or running GymTracker service. The first restore needs network access to NuGet or a populated package cache. The full xUnit regression suite still needs [disposable PostgreSQL](../README.md#run-backend-tests-with-disposable-postgresql).

## FsCheck: generate workout histories and preferences

```sh
dotnet test backend/GymTracker.Api.Tests/GymTracker.Api.Tests.csproj --filter 'FullyQualifiedName~PropertyTests'
```

These four xUnit-discovered properties also run with the rest of `GymTracker.slnx`. Each uses up to 150 generated examples, with bounded histories and synthetic exercise IDs:

| Property | What would make it fail |
| --- | --- |
| Home streak | Duplicate, out-of-order or future sessions change the count, or an inactive streak expires on the wrong day. |
| Three-day badge | UTC dates are used instead of local dates, two sessions count as two days, or the award gets the wrong timestamp. |
| First-workout and ten-set badges | Future sessions affect progress or the badge timestamp does not match the first qualifying session. |
| Exercise-record preferences | Trimming or deduplication changes first-seen order, case distinctions, the five-ID limit, or the result of validating again. |

FsCheck normally varies its seed each run. On a failure, keep the shrunk input and the reported replay seed and gamma. To reproduce it, temporarily add `Replay = "<seed>,<gamma>"` to that method’s existing `[Property(...)]`, substitute the two printed numbers, then rerun the filter. Remove the fixed replay afterwards so regular runs keep varying their inputs. See [FsCheck’s runner options](https://fscheck.github.io/FsCheck/RunningTests.html).

## Coyote: explore concurrent AI budget reservations

From Bash on Linux or WSL, run:

```sh
bash backend/GymTracker.Coyote.Tests/run.sh
```

This is a separate test runner, not an xUnit project. The script installs the pinned .NET 10 Coyote CLI (1.8.0) in a fresh working directory and rewrites **copies** of `GymTracker.Api.dll` and the test assembly. It explores task and lock scheduling against the real `AiBudgetTracker`, using synthetic prices; it does not call an AI provider, read production spend, or test coordination across API replicas. The normal API build is never rewritten.

| Scenario | Invariant |
| --- | --- |
| `GlobalAndProviderRequestLimits` | Six callers compete for three slots; neither provider can exceed its own quota and the ledger must account for exactly the accepted calls. |
| `ImageChargesRespectSpendLimits` | Text and image calls at different prices contend for shared and per-provider caps. The totals must equal the accepted charges, including an exact fill at the cap. |
| `ResetAndReservationAreAtomic` | A reset, a new reservation, and a usage snapshot must describe a legal ordering; the next request must see the correct balance for the new period. |

Each scenario requests 50 iterations starting at seed `314159`, with a 3,000-step scheduling bound. Coyote runs in strict mode with memory-access scheduling enabled. The script attempts all three scenarios and returns nonzero for failed or incomplete testing. Passing this bounded exploration is not a proof for every possible schedule.

For a reported bug, retain the scenario name and the generated `.trace`. Local reports are under `backend/GymTracker.Coyote.Tests/bin/coyote/run.*/traces/<scenario>/`; on CI the separate `coyote` job uploads available reports on failure. An infrastructure or incomplete-exploration failure need not produce a replayable trace. On the same commit with the same package versions, for example:

```sh
bash backend/GymTracker.Coyote.Tests/run.sh replay ResetAndReservationAreAtomic /path/to/failure.trace
```

Use the actual failing method and trace path. See [Coyote’s test and replay guide](https://github.com/microsoft/coyote/blob/v1.8.0/docs/get-started/using-coyote.md) for the underlying commands.
