using System.Net;
using System.Net.Http.Json;
using System.Data.Common;
using GymTracker.Api.Data;
using GymTracker.Api.Endpoints;
using Microsoft.AspNetCore.Hosting;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace GymTracker.Api.Tests;

// Test-first WBS-5.2 contract: /api/workouts stores a workout with an ordered list
// of individual sets. PUT replaces that list atomically (including removed sets).
// LoadKg uses the same canonical kilogram unit as program and AI draft contracts;
// null represents a bodyweight set. Test-local wire DTOs keep the contract checks
// independent of the production response types.
[Collection(PostgresApiCollection.Name)]
public sealed class WorkoutEndpointsTests(PostgresApiFactory factory)
{
    [Theory]
    [InlineData("GET", "/api/workouts")]
    [InlineData("POST", "/api/workouts")]
    [InlineData("GET", "/api/workouts/00000000-0000-0000-0000-000000000001")]
    [InlineData("PUT", "/api/workouts/00000000-0000-0000-0000-000000000001")]
    [InlineData("DELETE", "/api/workouts/00000000-0000-0000-0000-000000000001")]
    public async Task WorkoutEndpoints_RequireAuthentication(string method, string path)
    {
        using var client = factory.CreateClient();
        using var request = new HttpRequestMessage(new HttpMethod(method), path)
        {
            Content = JsonContent.Create(ValidWorkout())
        };
        using var response = await client.SendAsync(request);
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task WorkoutCrud_PersistsEditsAndDeletesIndividualSets()
    {
        using var client = NewClient();
        var initial = ValidWorkout();
        var created = await CreateWorkoutAsync(client, initial);
        Assert.NotEqual(Guid.Empty, created.Id);
        await AssertPersistedAsync(client, created.Id, initial);

        // Edit a set, remove another, and add a bodyweight set in one replacement.
        var edited = initial with
        {
            OperationId = Guid.NewGuid(),
            PerformedAtUtc = initial.PerformedAtUtc.AddHours(1),
            Sets = [new("barbell-back-squat", 6, 50m), new("push-up", 15, null)]
        };
        using var update = await client.PutAsJsonAsync($"/api/workouts/{created.Id}", edited);
        Assert.Equal(HttpStatusCode.OK, update.StatusCode);
        await AssertPersistedAsync(client, created.Id, edited);

        var history = await client.GetFromJsonAsync<List<WorkoutResponse>>("/api/workouts");
        Assert.NotNull(history);
        Assert.Equal(created.Id, Assert.Single(history).Id);

        using var delete = await client.DeleteAsync($"/api/workouts/{created.Id}");
        Assert.Equal(HttpStatusCode.NoContent, delete.StatusCode);
        using var missing = await client.GetAsync($"/api/workouts/{created.Id}");
        Assert.Equal(HttpStatusCode.NotFound, missing.StatusCode);
        var remaining = await client.GetFromJsonAsync<List<WorkoutResponse>>("/api/workouts");
        Assert.NotNull(remaining);
        Assert.Empty(remaining);
    }

    [Fact]
    public async Task WorkoutCreate_ReplayingSameOperationReturnsOriginalWorkoutWithoutCreatingAnother()
    {
        using var client = NewClient();
        var request = ValidWorkout();

        using var firstResponse = await client.PostAsJsonAsync("/api/workouts", request);
        using var replayResponse = await client.PostAsJsonAsync("/api/workouts", request);
        Assert.Equal(HttpStatusCode.Created, firstResponse.StatusCode);
        Assert.Equal(HttpStatusCode.Created, replayResponse.StatusCode);
        var first = await firstResponse.Content.ReadFromJsonAsync<WorkoutResponse>();
        var replay = await replayResponse.Content.ReadFromJsonAsync<WorkoutResponse>();
        Assert.NotNull(first);
        Assert.NotNull(replay);
        Assert.Equal(first.Id, replay.Id);
        Assert.Equal(first.Sets.ToArray(), replay.Sets.ToArray());

        var history = await client.GetFromJsonAsync<List<WorkoutResponse>>("/api/workouts");
        Assert.NotNull(history);
        Assert.Equal(first.Id, Assert.Single(history).Id);
    }

    [Fact]
    public async Task WorkoutCreate_ConcurrentReplayCreatesOnlyOneWorkout()
    {
        using var client = NewClient();
        var request = ValidWorkout();

        var responses = await Task.WhenAll(
            client.PostAsJsonAsync("/api/workouts", request),
            client.PostAsJsonAsync("/api/workouts", request));
        using var firstResponse = responses[0];
        using var secondResponse = responses[1];
        Assert.Equal(HttpStatusCode.Created, firstResponse.StatusCode);
        Assert.Equal(HttpStatusCode.Created, secondResponse.StatusCode);
        var first = await firstResponse.Content.ReadFromJsonAsync<WorkoutResponse>();
        var second = await secondResponse.Content.ReadFromJsonAsync<WorkoutResponse>();
        Assert.NotNull(first);
        Assert.NotNull(second);
        Assert.Equal(first.Id, second.Id);

        var history = await client.GetFromJsonAsync<List<WorkoutResponse>>("/api/workouts");
        Assert.NotNull(history);
        Assert.Single(history);
    }

    [Fact]
    public async Task WorkoutUpdate_ReplayingSameOperationReturnsOriginalResult_AndKeyReuseWithDifferentPayloadConflicts()
    {
        using var client = NewClient();
        var original = ValidWorkout();
        var workout = await CreateWorkoutAsync(client, original);
        var update = original with
        {
            OperationId = Guid.NewGuid(),
            PerformedAtUtc = original.PerformedAtUtc.AddHours(1),
            Sets = [new("push-up", 20, null)]
        };

        using var firstResponse = await client.PutAsJsonAsync($"/api/workouts/{workout.Id}", update);
        using var replayResponse = await client.PutAsJsonAsync($"/api/workouts/{workout.Id}", update);
        Assert.Equal(HttpStatusCode.OK, firstResponse.StatusCode);
        Assert.Equal(HttpStatusCode.OK, replayResponse.StatusCode);
        var first = await firstResponse.Content.ReadFromJsonAsync<WorkoutResponse>();
        var replay = await replayResponse.Content.ReadFromJsonAsync<WorkoutResponse>();
        Assert.NotNull(first);
        Assert.NotNull(replay);
        Assert.Equal(first.Id, replay.Id);
        Assert.Equal(first.PerformedAtUtc, replay.PerformedAtUtc);
        Assert.Equal(first.ProgramVersionId, replay.ProgramVersionId);
        Assert.Equal(first.Sets.ToArray(), replay.Sets.ToArray());

        using var keyReuse = await client.PutAsJsonAsync($"/api/workouts/{workout.Id}",
            update with { Sets = [new("push-up", 21, null)] });
        Assert.Equal(HttpStatusCode.Conflict, keyReuse.StatusCode);
        await AssertPersistedAsync(client, workout.Id, update);
    }

    [Fact]
    public async Task WorkoutUpdate_ReplayingOlderWriteDoesNotOverwriteLatestSyncedEdit()
    {
        using var client = NewClient();
        var initial = ValidWorkout();
        var workout = await CreateWorkoutAsync(client, initial);
        var path = $"/api/workouts/{workout.Id}";
        var earlierEdit = initial with { OperationId = Guid.NewGuid(), Sets = [new("push-up", 12, null)] };
        var latestEdit = initial with { OperationId = Guid.NewGuid(), Sets = [new("push-up", 18, null)] };

        using var first = await client.PutAsJsonAsync(path, earlierEdit);
        using var second = await client.PutAsJsonAsync(path, latestEdit);
        Assert.Equal(HttpStatusCode.OK, first.StatusCode);
        Assert.Equal(HttpStatusCode.OK, second.StatusCode);

        using var replay = await client.PutAsJsonAsync(path, earlierEdit);
        Assert.Equal(HttpStatusCode.OK, replay.StatusCode);
        var receipt = await replay.Content.ReadFromJsonAsync<WorkoutResponse>();
        Assert.NotNull(receipt);
        Assert.Equal(earlierEdit.Sets.ToArray(), receipt.Sets.ToArray());
        await AssertPersistedAsync(client, workout.Id, latestEdit);
    }

    [Fact]
    public async Task WorkoutWrites_RequireNonEmptyOperationId()
    {
        using var client = NewClient();
        var request = ValidWorkout() with { OperationId = Guid.Empty };

        using var create = await client.PostAsJsonAsync("/api/workouts", request);
        Assert.Equal(HttpStatusCode.BadRequest, create.StatusCode);
        var history = await client.GetFromJsonAsync<List<WorkoutResponse>>("/api/workouts");
        Assert.NotNull(history);
        Assert.Empty(history);
    }

    [Fact]
    public async Task WorkoutUpdate_GrowsAndShrinksSetList_AndNormalizesTimeToUtc()
    {
        using var client = NewClient();
        var initial = ValidWorkout();
        var workout = await CreateWorkoutAsync(client, initial);
        var expanded = initial with
        {
            OperationId = Guid.NewGuid(),
            PerformedAtUtc = initial.PerformedAtUtc.ToOffset(TimeSpan.FromHours(3)),
            Sets = [.. initial.Sets, new("push-up", 15, null)]
        };
        using var grow = await client.PutAsJsonAsync($"/api/workouts/{workout.Id}", expanded);
        Assert.Equal(HttpStatusCode.OK, grow.StatusCode);
        await AssertPersistedAsync(client, workout.Id, expanded);
        var persisted = await client.GetFromJsonAsync<WorkoutResponse>($"/api/workouts/{workout.Id}");
        Assert.NotNull(persisted);
        Assert.Equal(TimeSpan.Zero, persisted.PerformedAtUtc.Offset);

        var reduced = initial with { OperationId = Guid.NewGuid(), Sets = [new("push-up", 20, null)] };
        using var shrink = await client.PutAsJsonAsync($"/api/workouts/{workout.Id}", reduced);
        Assert.Equal(HttpStatusCode.OK, shrink.StatusCode);
        await AssertPersistedAsync(client, workout.Id, reduced);
    }

    [Fact]
    public async Task WorkoutUpdate_DatabaseFailureRollsBackRecordAndSets()
    {
        using var client = NewClient();
        var initial = ValidWorkout();
        var workout = await CreateWorkoutAsync(client, initial);
        var interceptor = new FailAfterWorkoutWriteInterceptor();
        using var failingApp = factory.WithWebHostBuilder(builder => builder.ConfigureServices(services =>
            services.AddDbContext<GymTrackerDbContext>(options => options.AddInterceptors(interceptor))));
        using var failingClient = failingApp.CreateClient();
        failingClient.DefaultRequestHeaders.Authorization = client.DefaultRequestHeaders.Authorization;
        var changed = initial with
        {
            OperationId = Guid.NewGuid(),
            PerformedAtUtc = initial.PerformedAtUtc.AddDays(1),
            Sets = [new("push-up", 25, null)]
        };

        // Throw after PostgreSQL executes a write, while SaveChanges' transaction
        // is still open. Validation-only failures cannot verify this rollback path.
        using var response = await failingClient.PutAsJsonAsync($"/api/workouts/{workout.Id}", changed);
        Assert.Equal(HttpStatusCode.InternalServerError, response.StatusCode);
        Assert.True(interceptor.WriteExecuted);
        await AssertPersistedAsync(client, workout.Id, initial);
    }

    [Fact]
    public async Task QueuedDelete_ReplaysOnlyTheSameOwnedOperationAndTarget()
    {
        using var owner = NewClient();
        using var other = NewClient();
        var create = ValidWorkout();
        var first = await CreateWorkoutAsync(owner, create);
        var second = await CreateWorkoutAsync(owner, ValidWorkout());
        var key = Guid.NewGuid();

        static async Task<HttpStatusCode> Delete(HttpClient client, Guid id, Guid operationId)
        {
            using var request = new HttpRequestMessage(HttpMethod.Delete, $"/api/workouts/{id}")
            {
                Content = JsonContent.Create(new { operationId })
            };
            using var response = await client.SendAsync(request);
            return response.StatusCode;
        }

        Assert.Equal(HttpStatusCode.BadRequest, await Delete(owner, first.Id, Guid.Empty));
        Assert.Equal(HttpStatusCode.Conflict, await Delete(owner, first.Id, create.OperationId));
        Assert.Equal(HttpStatusCode.Forbidden, await Delete(other, first.Id, key));
        var duplicates = await Task.WhenAll(Delete(owner, first.Id, key), Delete(owner, first.Id, key));
        Assert.All(duplicates, status => Assert.Equal(HttpStatusCode.NoContent, status));

        // A lost response can be retried after the row is gone, but unrelated 404s stay visible.
        Assert.Equal(HttpStatusCode.NoContent, await Delete(owner, first.Id, key));
        Assert.Equal(HttpStatusCode.NotFound, await Delete(owner, first.Id, Guid.NewGuid()));
        Assert.Equal(HttpStatusCode.NotFound, await Delete(other, first.Id, key));
        Assert.Equal(HttpStatusCode.Conflict, await Delete(owner, second.Id, key));
        var remaining = await owner.GetFromJsonAsync<List<WorkoutResponse>>("/api/workouts");
        Assert.Equal(second.Id, Assert.Single(remaining!).Id);
    }

    [Fact]
    public async Task WorkoutHistory_IsPrivate_AndNonOwnerCannotReadOrMutateRecords()
    {
        using var owner = NewClient();
        using var stranger = NewClient();
        var initial = ValidWorkout();
        var created = await CreateWorkoutAsync(owner, initial);
        var strangersWorkout = await CreateWorkoutAsync(stranger, initial);

        var history = await stranger.GetFromJsonAsync<List<WorkoutResponse>>("/api/workouts");
        Assert.NotNull(history);
        Assert.Equal(strangersWorkout.Id, Assert.Single(history).Id);
        using var read = await stranger.GetAsync($"/api/workouts/{created.Id}");
        using var update = await stranger.PutAsJsonAsync($"/api/workouts/{created.Id}",
            initial with { OperationId = Guid.NewGuid(), Sets = [new("push-up", 99, null)] });
        using var delete = await stranger.DeleteAsync($"/api/workouts/{created.Id}");
        Assert.Equal(HttpStatusCode.Forbidden, read.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, update.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, delete.StatusCode);
        await AssertPersistedAsync(owner, created.Id, initial);
    }

    [Fact]
    public async Task Workout_RetainsOriginalProgramVersion_AfterProgramEditAndArchive()
    {
        using var client = NewClient();
        var program = await CreateProgramAsync(client);
        var input = ValidWorkout() with { ProgramVersionId = program.CurrentVersionId };
        var workout = await CreateWorkoutAsync(client, input);

        using var update = await client.PutAsJsonAsync($"/api/programs/{program.Id}",
            new UpsertProgramRequest("Changed routine", null, null,
                [new ProgramExerciseInput("push-up", 4, 12, null, 60)]));
        Assert.Equal(HttpStatusCode.OK, update.StatusCode);
        var edited = await update.Content.ReadFromJsonAsync<ProgramDetailResponse>();
        Assert.NotNull(edited);
        Assert.NotEqual(program.CurrentVersionId, edited.CurrentVersionId);
        await AssertPersistedAsync(client, workout.Id, input);

        using var archive = await client.DeleteAsync($"/api/programs/{program.Id}");
        Assert.Equal(HttpStatusCode.NoContent, archive.StatusCode);
        await AssertPersistedAsync(client, workout.Id, input);
        var snapshot = await client.GetFromJsonAsync<ProgramVersionResponse>(
            $"/api/program-versions/{program.CurrentVersionId}");
        Assert.NotNull(snapshot);
        Assert.Equal(program.CurrentVersion.Name, snapshot.Name);
        Assert.Equal(program.CurrentVersion.Exercises.ToArray(), snapshot.Exercises.ToArray());
    }

    [Theory]
    [InlineData("empty-sets")]
    [InlineData("unknown-exercise")]
    [InlineData("zero-repetitions")]
    [InlineData("negative-repetitions")]
    [InlineData("negative-load")]
    [InlineData("unknown-version")]
    public async Task InvalidWorkoutWrites_LeaveNoPartialRecordOrSetChanges(string invalidField)
    {
        using var client = NewClient();
        var initial = ValidWorkout();
        var existing = await CreateWorkoutAsync(client, initial);
        // The first set is valid, so rejection of the second must not leave it saved.
        var first = new WorkoutSetInput("push-up", 12, null);
        var invalid = (invalidField switch
        {
            "empty-sets" => initial with { Sets = [] },
            "unknown-exercise" => initial with { Sets = [first, new("missing-exercise", 10, 40m)] },
            "zero-repetitions" => initial with { Sets = [first, new("barbell-back-squat", 0, 40m)] },
            "negative-repetitions" => initial with { Sets = [first, new("barbell-back-squat", -1, 40m)] },
            "negative-load" => initial with { Sets = [first, new("barbell-back-squat", 10, -1m)] },
            "unknown-version" => initial with { ProgramVersionId = Guid.NewGuid(), Sets = [first] },
            _ => throw new ArgumentOutOfRangeException(nameof(invalidField))
        }) with
        { OperationId = Guid.NewGuid() };
        using var create = await client.PostAsJsonAsync("/api/workouts", invalid);
        using var update = await client.PutAsJsonAsync($"/api/workouts/{existing.Id}",
            invalid with { OperationId = Guid.NewGuid() });
        Assert.Equal(HttpStatusCode.BadRequest, create.StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, update.StatusCode);
        await AssertPersistedAsync(client, existing.Id, initial);
        var history = await client.GetFromJsonAsync<List<WorkoutResponse>>("/api/workouts");
        Assert.NotNull(history);
        Assert.Equal(existing.Id, Assert.Single(history).Id);
    }

    [Fact]
    public async Task WorkoutWrites_RejectAnotherOwnersProgramVersion_WithoutChangingRecords()
    {
        using var owner = NewClient();
        using var stranger = NewClient();
        var program = await CreateProgramAsync(owner);
        var initial = ValidWorkout();
        var existing = await CreateWorkoutAsync(stranger, initial);
        var forbidden = initial with { OperationId = Guid.NewGuid(), ProgramVersionId = program.CurrentVersionId };
        using var create = await stranger.PostAsJsonAsync("/api/workouts", forbidden);
        using var update = await stranger.PutAsJsonAsync($"/api/workouts/{existing.Id}", forbidden);
        Assert.Equal(HttpStatusCode.Forbidden, create.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, update.StatusCode);
        await AssertPersistedAsync(stranger, existing.Id, initial);
        var history = await stranger.GetFromJsonAsync<List<WorkoutResponse>>("/api/workouts");
        Assert.NotNull(history);
        Assert.Equal(existing.Id, Assert.Single(history).Id);
    }

    [Fact]
    public async Task WorkoutWrites_RejectLoadWithEmbeddedUnit_WithoutPersistingAnything()
    {
        using var client = NewClient();
        // Canonical loadKg accepts a numeric kilogram value, not a quantity string.
        using var response = await client.PostAsJsonAsync("/api/workouts", new
        {
            performedAtUtc = ValidWorkout().PerformedAtUtc,
            operationId = Guid.NewGuid(),
            sets = new[] { new { exerciseId = "barbell-back-squat", repetitions = 10, loadKg = "40 lb" } }
        });
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var history = await client.GetFromJsonAsync<List<WorkoutResponse>>("/api/workouts");
        Assert.NotNull(history);
        Assert.Empty(history);
    }

    [Fact]
    public async Task MissingWorkout_Returns404_ForReadUpdateAndDelete()
    {
        using var client = NewClient();
        var path = $"/api/workouts/{Guid.NewGuid()}";
        using var read = await client.GetAsync(path);
        using var update = await client.PutAsJsonAsync(path, ValidWorkout());
        using var delete = await client.DeleteAsync(path);
        Assert.Equal(HttpStatusCode.NotFound, read.StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, update.StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, delete.StatusCode);
    }

    private HttpClient NewClient() => factory.CreateAuthenticatedClient($"workout-{Guid.NewGuid():N}");

    private static WorkoutInput ValidWorkout() => new(
        new DateTimeOffset(2026, 11, 9, 18, 0, 0, TimeSpan.Zero), null,
        [new("barbell-back-squat", 10, 40m), new("barbell-back-squat", 8, 45m)], Guid.NewGuid());

    private static async Task<ProgramDetailResponse> CreateProgramAsync(HttpClient client)
    {
        using var response = await client.PostAsJsonAsync("/api/programs",
            new UpsertProgramRequest("Original routine", null, "full-body-foundation", null));
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var program = await response.Content.ReadFromJsonAsync<ProgramDetailResponse>();
        Assert.NotNull(program);
        return program;
    }

    private static async Task<WorkoutResponse> CreateWorkoutAsync(HttpClient client, WorkoutInput input)
    {
        using var response = await client.PostAsJsonAsync("/api/workouts", input);
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var workout = await response.Content.ReadFromJsonAsync<WorkoutResponse>();
        Assert.NotNull(workout);
        Assert.Equal($"/api/workouts/{workout.Id}", response.Headers.Location?.OriginalString);
        return workout;
    }

    private static async Task AssertPersistedAsync(HttpClient client, Guid id, WorkoutInput expected)
    {
        var actual = await client.GetFromJsonAsync<WorkoutResponse>($"/api/workouts/{id}");
        Assert.NotNull(actual);
        Assert.Equal(id, actual.Id);
        Assert.Equal(expected.PerformedAtUtc, actual.PerformedAtUtc);
        Assert.Equal(expected.ProgramVersionId, actual.ProgramVersionId);
        Assert.Equal(expected.Sets.ToArray(), actual.Sets.ToArray());
    }

    public sealed record WorkoutSetInput(string ExerciseId, int Repetitions, decimal? LoadKg);
    public sealed record WorkoutInput(
        DateTimeOffset PerformedAtUtc, Guid? ProgramVersionId, IReadOnlyList<WorkoutSetInput> Sets,
        Guid OperationId);
    public sealed record WorkoutResponse(
        Guid Id, DateTimeOffset PerformedAtUtc, Guid? ProgramVersionId, IReadOnlyList<WorkoutSetInput> Sets);

    private sealed class InjectedWorkoutWriteException : Exception;

    private sealed class FailAfterWorkoutWriteInterceptor : DbCommandInterceptor
    {
        public bool WriteExecuted { get; private set; }

        public override ValueTask<int> NonQueryExecutedAsync(
            DbCommand command, CommandExecutedEventData eventData, int result,
            CancellationToken cancellationToken = default)
        {
            if (command.CommandText.Contains("UPDATE workout_", StringComparison.Ordinal))
            {
                WriteExecuted = true;
                throw new InjectedWorkoutWriteException();
            }
            return ValueTask.FromResult(result);
        }

        public override async ValueTask<DbDataReader> ReaderExecutedAsync(
            DbCommand command, CommandExecutedEventData eventData, DbDataReader result,
            CancellationToken cancellationToken = default)
        {
            if (command.CommandText.Contains("UPDATE workout_", StringComparison.Ordinal))
            {
                WriteExecuted = true;
                await result.DisposeAsync();
                throw new InjectedWorkoutWriteException();
            }
            return result;
        }
    }
}
