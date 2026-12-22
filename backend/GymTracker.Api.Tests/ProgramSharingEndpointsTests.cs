using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymTracker.Api.Data;
using GymTracker.Api.Endpoints;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class ProgramSharingEndpointsTests(PostgresApiFactory factory)
{
    [Theory]
    [InlineData("GET", "/api/shared-programs")]
    [InlineData("GET", "/api/shared-programs/00000000-0000-0000-0000-000000000001")]
    [InlineData("POST", "/api/shared-programs/00000000-0000-0000-0000-000000000001/imports")]
    [InlineData("PUT", "/api/programs/00000000-0000-0000-0000-000000000001/publication")]
    public async Task SharingEndpoints_RequireAuthentication(string method, string path)
    {
        using var client = factory.CreateClient();
        using var request = new HttpRequestMessage(new HttpMethod(method), path);
        if (method == "PUT")
        {
            request.Content = JsonContent.Create(new ProgramPublicationRequest(true));
        }

        if (method == "POST")
        {
            request.Headers.Add("Idempotency-Key", Guid.NewGuid().ToString("D"));
        }

        using var response = await client.SendAsync(request);
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task ImportRequiresAValidIdempotencyHeader_AndOpenApiMarksItRequired()
    {
        using var client = factory.CreateAuthenticatedClient($"sharing-header-{Guid.NewGuid():N}");
        using var missing = await client.PostAsync(
            "/api/shared-programs/00000000-0000-0000-0000-000000000001/imports", content: null);
        using var malformedRequest = new HttpRequestMessage(
            HttpMethod.Post,
            "/api/shared-programs/00000000-0000-0000-0000-000000000001/imports");
        malformedRequest.Headers.Add("Idempotency-Key", "not-a-uuid");
        using var malformed = await client.SendAsync(malformedRequest);
        Assert.Equal(HttpStatusCode.BadRequest, missing.StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, malformed.StatusCode);

        using var openApi = await client.GetFromJsonAsync<JsonDocument>("/openapi/v1.json");
        Assert.NotNull(openApi);
        var operation = openApi.RootElement.GetProperty("paths")
            .GetProperty("/api/shared-programs/{programId}/imports")
            .GetProperty("post");
        var keyParameter = operation.GetProperty("parameters").EnumerateArray()
            .Single(parameter => parameter.GetProperty("name").GetString() == "Idempotency-Key");
        Assert.Equal("header", keyParameter.GetProperty("in").GetString());
        Assert.True(keyParameter.GetProperty("required").GetBoolean());
    }

    [Fact]
    public async Task PublicationPinsOneVersion_AndPublicViewsExcludePrivateFields()
    {
        var ownerUid = $"sharing-owner-{Guid.NewGuid():N}";
        var traineeUid = $"sharing-reader-{Guid.NewGuid():N}";
        using var owner = factory.CreateAuthenticatedClient(ownerUid);
        using var trainee = factory.CreateAuthenticatedClient(traineeUid);
        var plan = await CreateProgramAsync(owner, "Public Strength Routine", "PRIVATE DESCRIPTION", "barbell-back-squat", 3, 10);

        try
        {
            using var publish = await SetPublicationAsync(owner, plan.Id, published: true);
            Assert.Equal(HttpStatusCode.OK, publish.StatusCode);

            using var publicDetailResponse = await trainee.GetAsync($"/api/shared-programs/{plan.Id}");
            Assert.Equal(HttpStatusCode.OK, publicDetailResponse.StatusCode);
            var publicJson = await publicDetailResponse.Content.ReadAsStringAsync();
            using (var publicDocument = JsonDocument.Parse(publicJson))
            {
                var root = publicDocument.RootElement;
                Assert.Equal(plan.Id, root.GetProperty("id").GetGuid());
                Assert.Equal("Public Strength Routine", root.GetProperty("title").GetString());
                Assert.False(root.TryGetProperty("description", out _));
                Assert.False(root.TryGetProperty("ownerUid", out _));
                Assert.False(root.TryGetProperty("email", out _));
                Assert.False(root.TryGetProperty("displayName", out _));
                Assert.False(root.TryGetProperty("sourceTemplateId", out _));
                Assert.False(root.TryGetProperty("versions", out _));
                Assert.False(root.TryGetProperty("createdAtUtc", out _));
                var exercise = Assert.Single(root.GetProperty("exercises").EnumerateArray());
                Assert.Equal("barbell-back-squat", exercise.GetProperty("exerciseId").GetString());
                Assert.Equal("Barbell Back Squat", exercise.GetProperty("exerciseName").GetString());
                Assert.Equal(3, exercise.GetProperty("targetSets").GetInt32());
                Assert.Equal(10, exercise.GetProperty("targetReps").GetInt32());
            }

            var secondVersionRequest = new UpsertProgramRequest(
                "Private Future Version",
                "PRIVATE UPDATED DESCRIPTION",
                null,
                [new ProgramExerciseInput("push-up", 4, 12, null, 45)]);
            using var edit = await owner.PutAsJsonAsync($"/api/programs/{plan.Id}", secondVersionRequest);
            Assert.Equal(HttpStatusCode.OK, edit.StatusCode);

            var publicAfterEdit = await trainee.GetFromJsonAsync<SharedProgramResponse>($"/api/shared-programs/{plan.Id}");
            Assert.NotNull(publicAfterEdit);
            Assert.Equal("Public Strength Routine", publicAfterEdit.Title);
            Assert.Equal("barbell-back-squat", Assert.Single(publicAfterEdit.Exercises).ExerciseId);

            using var repeatedPublish = await SetPublicationAsync(owner, plan.Id, published: true);
            Assert.Equal(HttpStatusCode.OK, repeatedPublish.StatusCode);
            var stillPinned = await trainee.GetFromJsonAsync<SharedProgramResponse>($"/api/shared-programs/{plan.Id}");
            Assert.NotNull(stillPinned);
            Assert.Equal("Public Strength Routine", stillPinned.Title);
            Assert.Equal("barbell-back-squat", Assert.Single(stillPinned.Exercises).ExerciseId);

            using var forbiddenPublish = await SetPublicationAsync(trainee, plan.Id, published: false);
            Assert.Equal(HttpStatusCode.Forbidden, forbiddenPublish.StatusCode);

            using var unpublish = await SetPublicationAsync(owner, plan.Id, published: false);
            Assert.Equal(HttpStatusCode.OK, unpublish.StatusCode);
            using var hiddenDetail = await trainee.GetAsync($"/api/shared-programs/{plan.Id}");
            Assert.Equal(HttpStatusCode.NotFound, hiddenDetail.StatusCode);
            using var blockedImport = await ImportAsync(trainee, plan.Id, Guid.NewGuid());
            Assert.Equal(HttpStatusCode.NotFound, blockedImport.StatusCode);

            using var republish = await SetPublicationAsync(owner, plan.Id, published: true);
            Assert.Equal(HttpStatusCode.OK, republish.StatusCode);
            var republishedDetail = await trainee.GetFromJsonAsync<SharedProgramResponse>($"/api/shared-programs/{plan.Id}");
            Assert.NotNull(republishedDetail);
            Assert.Equal("Private Future Version", republishedDetail.Title);
            Assert.Equal("push-up", Assert.Single(republishedDetail.Exercises).ExerciseId);

            var pages = await ReadAllPublishedPagesAsync(trainee, pageSize: 2);
            Assert.Contains(pages, item => item.Id == plan.Id && item.Title == "Private Future Version");
            Assert.DoesNotContain(pages, item => item.Title == "Public Strength Routine");

            using var invalidPage = await trainee.GetAsync("/api/shared-programs?pageSize=51");
            Assert.Equal(HttpStatusCode.BadRequest, invalidPage.StatusCode);

            using var archive = await owner.DeleteAsync($"/api/programs/{plan.Id}");
            Assert.Equal(HttpStatusCode.NoContent, archive.StatusCode);
            using var archivedDetail = await trainee.GetAsync($"/api/shared-programs/{plan.Id}");
            Assert.Equal(HttpStatusCode.NotFound, archivedDetail.StatusCode);
            using var archivedImport = await ImportAsync(trainee, plan.Id, Guid.NewGuid());
            Assert.Equal(HttpStatusCode.NotFound, archivedImport.StatusCode);
        }
        finally
        {
            using var cleanup = await owner.DeleteAsync($"/api/programs/{plan.Id}");
        }
    }

    [Fact]
    public async Task PublishingAPreviewedVersion_RejectsStalePreviews_AndReplacesThePublicVersionInOneRequest()
    {
        using var owner = factory.CreateAuthenticatedClient($"sharing-preview-owner-{Guid.NewGuid():N}");
        using var reader = factory.CreateAuthenticatedClient($"sharing-preview-reader-{Guid.NewGuid():N}");
        var first = await CreateProgramAsync(owner, "Previewed Version", null, "barbell-back-squat", 3, 10);
        var path = $"/api/shared-programs/{first.Id}";

        async Task<Guid> SaveOnAnotherDeviceAsync(string name)
        {
            using var edit = await owner.PutAsJsonAsync($"/api/programs/{first.Id}", new UpsertProgramRequest(
                name, null, null, [new ProgramExerciseInput("push-up", 4, 12, null, 45)]));
            Assert.Equal(HttpStatusCode.OK, edit.StatusCode);
            return (await edit.Content.ReadFromJsonAsync<ProgramDetailResponse>())!.CurrentVersionId;
        }

        try
        {
            var secondVersionId = await SaveOnAnotherDeviceAsync("Second Version");

            // The first device still shows the original version, so nothing may become public.
            using var stale = await SetPublicationAsync(owner, first.Id, published: true, first.CurrentVersionId);
            Assert.Equal(HttpStatusCode.Conflict, stale.StatusCode);
            using var stillPrivate = await reader.GetAsync(path);
            Assert.Equal(HttpStatusCode.NotFound, stillPrivate.StatusCode);

            using var publish = await SetPublicationAsync(owner, first.Id, published: true, secondVersionId);
            Assert.Equal(HttpStatusCode.OK, publish.StatusCode);
            Assert.Equal("Second Version", (await reader.GetFromJsonAsync<SharedProgramResponse>(path))!.Title);

            var thirdVersionId = await SaveOnAnotherDeviceAsync("Third Version");
            var fourthVersionId = await SaveOnAnotherDeviceAsync("Fourth Version");
            using var staleUpdate = await SetPublicationAsync(owner, first.Id, published: true, thirdVersionId);
            Assert.Equal(HttpStatusCode.Conflict, staleUpdate.StatusCode);
            Assert.Equal("Second Version", (await reader.GetFromJsonAsync<SharedProgramResponse>(path))!.Title);

            using var retry = await SetPublicationAsync(owner, first.Id, published: true, secondVersionId);
            Assert.Equal(HttpStatusCode.OK, retry.StatusCode);
            Assert.Equal("Second Version", (await reader.GetFromJsonAsync<SharedProgramResponse>(path))!.Title);

            using var update = await SetPublicationAsync(owner, first.Id, published: true, fourthVersionId);
            Assert.Equal(HttpStatusCode.OK, update.StatusCode);
            Assert.Equal("Fourth Version", (await reader.GetFromJsonAsync<SharedProgramResponse>(path))!.Title);
        }
        finally
        {
            using var cleanup = await owner.DeleteAsync($"/api/programs/{first.Id}");
        }
    }

    [Fact]
    public async Task ImportCreatesIndependentCopy_AndRetriesReplayWithoutSourceAccess()
    {
        var ownerUid = $"sharing-source-{Guid.NewGuid():N}";
        var importerUid = $"sharing-importer-{Guid.NewGuid():N}";
        var anotherImporterUid = $"sharing-another-importer-{Guid.NewGuid():N}";
        using var owner = factory.CreateAuthenticatedClient(ownerUid);
        using var importer = factory.CreateAuthenticatedClient(importerUid);
        using var anotherImporter = factory.CreateAuthenticatedClient(anotherImporterUid);
        var source = await CreateProgramAsync(owner, "Shared Template Program", "PRIVATE PLAN NOTES", "barbell-back-squat", 3, 8,
            templateId: "full-body-foundation");
        var otherSource = await CreateProgramAsync(owner, "Different Public Program", null, "push-up", 2, 15);
        var importKey = Guid.NewGuid();

        try
        {
            using var publish = await SetPublicationAsync(owner, source.Id, published: true);
            using var publishOther = await SetPublicationAsync(owner, otherSource.Id, published: true);
            Assert.Equal(HttpStatusCode.OK, publish.StatusCode);
            Assert.Equal(HttpStatusCode.OK, publishOther.StatusCode);

            using var initialImport = await ImportAsync(importer, source.Id, importKey);
            Assert.Equal(HttpStatusCode.Created, initialImport.StatusCode);
            var initialResult = await ReadImportResponseAsync(initialImport);
            Assert.Equal($"/api/programs/{initialResult.ProgramId}", initialImport.Headers.Location?.OriginalString);
            Assert.False(initialResult.Replayed);

            var imported = await importer.GetFromJsonAsync<ProgramDetailResponse>($"/api/programs/{initialResult.ProgramId}");
            Assert.NotNull(imported);
            Assert.Equal(importerUid, imported.OwnerUid);
            Assert.NotEqual(source.Id, imported.Id);
            Assert.NotNull(imported.CurrentVersion);
            Assert.NotEqual(source.CurrentVersionId, imported.CurrentVersionId);
            Assert.Equal(1, imported.CurrentVersionNumber);
            Assert.Null(imported.Description);
            Assert.Null(imported.SourceTemplateId);
            Assert.Null(imported.CurrentVersion.Description);
            Assert.Equal("Shared Template Program", imported.Name);

            await using (var scope = factory.Services.CreateAsyncScope())
            {
                var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
                var sourceExerciseIds = await db.ProgramVersionExercises.AsNoTracking()
                    .Where(item => item.ProgramVersionId == source.CurrentVersionId)
                    .Select(item => item.Id)
                    .ToListAsync();
                var importedExerciseIds = await db.ProgramVersionExercises.AsNoTracking()
                    .Where(item => item.ProgramVersionId == imported.CurrentVersionId)
                    .Select(item => item.Id)
                    .ToListAsync();
                Assert.NotEmpty(sourceExerciseIds);
                Assert.NotEmpty(importedExerciseIds);
                Assert.Empty(sourceExerciseIds.Intersect(importedExerciseIds));
            }

            var importedEdit = new UpsertProgramRequest(
                "My Independent Copy",
                "My private edit",
                null,
                [new ProgramExerciseInput("pull-up", 5, 6, null, 90)]);
            using var editImported = await importer.PutAsJsonAsync($"/api/programs/{imported.Id}", importedEdit);
            Assert.Equal(HttpStatusCode.OK, editImported.StatusCode);

            var sourceEdit = new UpsertProgramRequest(
                "Source Owner's New Routine",
                "Still private",
                null,
            [new ProgramExerciseInput("walking-lunge", 4, 12, 20m, 60)]);
            using var editSource = await owner.PutAsJsonAsync($"/api/programs/{source.Id}", sourceEdit);
            Assert.Equal(HttpStatusCode.OK, editSource.StatusCode);

            using var unpublish = await SetPublicationAsync(owner, source.Id, published: false);
            Assert.Equal(HttpStatusCode.OK, unpublish.StatusCode);

            using var replay = await ImportAsync(importer, source.Id, importKey);
            Assert.Equal(HttpStatusCode.OK, replay.StatusCode);
            var replayResult = await ReadImportResponseAsync(replay);
            Assert.True(replayResult.Replayed);
            Assert.Equal(initialResult.ProgramId, replayResult.ProgramId);

            using var differentSourceKey = await ImportAsync(importer, otherSource.Id, importKey);
            Assert.Equal(HttpStatusCode.Conflict, differentSourceKey.StatusCode);
            using var newImportKey = await ImportAsync(importer, source.Id, Guid.NewGuid());
            Assert.Equal(HttpStatusCode.NotFound, newImportKey.StatusCode);

            using var sameKeyDifferentCaller = await ImportAsync(anotherImporter, otherSource.Id, importKey);
            Assert.Equal(HttpStatusCode.Created, sameKeyDifferentCaller.StatusCode);
            var otherResult = await ReadImportResponseAsync(sameKeyDifferentCaller);
            Assert.NotEqual(initialResult.ProgramId, otherResult.ProgramId);

            using var archiveSource = await owner.DeleteAsync($"/api/programs/{source.Id}");
            Assert.Equal(HttpStatusCode.NoContent, archiveSource.StatusCode);
            var retainedCopy = await importer.GetFromJsonAsync<ProgramDetailResponse>($"/api/programs/{initialResult.ProgramId}");
            Assert.NotNull(retainedCopy);
            Assert.Equal("My Independent Copy", retainedCopy.Name);
            Assert.Equal("pull-up", Assert.Single(retainedCopy.CurrentVersion.Exercises).ExerciseId);

            var readerProfile = await importer.GetFromJsonAsync<UserProfileResponse>($"/api/users/{importerUid}/profile");
            Assert.NotNull(readerProfile);
            Assert.Equal(string.Empty, readerProfile.DisplayName);
            Assert.Equal("UTC", readerProfile.DisplayTimezone);
            Assert.False(readerProfile.OnboardingCompleted);
        }
        finally
        {
            using var cleanup = await owner.DeleteAsync($"/api/programs/{source.Id}");
            using var cleanupOther = await owner.DeleteAsync($"/api/programs/{otherSource.Id}");
        }
    }

    [Fact]
    public async Task ConcurrentImportAndProgramCreation_InitializeFirstAccountExactlyOnce()
    {
        var sourceOwnerAUid = $"sharing-race-source-a-{Guid.NewGuid():N}";
        var sourceOwnerBUid = $"sharing-race-source-b-{Guid.NewGuid():N}";
        var importerUid = $"sharing-race-importer-{Guid.NewGuid():N}";
        using var sourceOwnerA = factory.CreateAuthenticatedClient(sourceOwnerAUid);
        using var sourceOwnerB = factory.CreateAuthenticatedClient(sourceOwnerBUid);
        using var importer = factory.CreateAuthenticatedClient(importerUid);
        var sourceA = await CreateProgramAsync(sourceOwnerA, "Race Source A", null, "barbell-back-squat", 3, 10);
        var sourceB = await CreateProgramAsync(sourceOwnerB,
            "Race Source B", null, "push-up", 3, 15);

        try
        {
            using var publishA = await SetPublicationAsync(sourceOwnerA, sourceA.Id, published: true);
            using var publishB = await SetPublicationAsync(sourceOwnerB, sourceB.Id, published: true);
            Assert.Equal(HttpStatusCode.OK, publishA.StatusCode);
            Assert.Equal(HttpStatusCode.OK, publishB.StatusCode);

            await using (var scope = factory.Services.CreateAsyncScope())
            {
                var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
                Assert.False(await db.UserAccounts.AsNoTracking().AnyAsync(account => account.FirebaseUid == importerUid));
            }

            var start = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
            var importATask = Task.Run(async () =>
            {
                await start.Task;
                return await ImportAsync(importer, sourceA.Id, Guid.NewGuid());
            });
            var importBTask = Task.Run(async () =>
            {
                await start.Task;
                return await ImportAsync(importer, sourceB.Id, Guid.NewGuid());
            });
            var createProgramTask = Task.Run(async () =>
            {
                await start.Task;
                return await importer.PostAsJsonAsync("/api/programs", new UpsertProgramRequest(
                    "Normal first-use program",
                    null,
                    null,
                    [new ProgramExerciseInput("conventional-deadlift", 3, 8, 60m, 120)]));
            });
            start.SetResult(true);

            using var importA = await importATask;
            using var importB = await importBTask;
            using var normalCreate = await createProgramTask;
            Assert.Equal(HttpStatusCode.Created, importA.StatusCode);
            Assert.Equal(HttpStatusCode.Created, importB.StatusCode);
            Assert.Equal(HttpStatusCode.Created, normalCreate.StatusCode);

            var profile = await importer.GetFromJsonAsync<UserProfileResponse>($"/api/users/{importerUid}/profile");
            Assert.NotNull(profile);
            Assert.Equal(importerUid, profile.FirebaseUid);
            Assert.Equal(string.Empty, profile.DisplayName);
            Assert.Equal("UTC", profile.DisplayTimezone);
            Assert.False(profile.OnboardingCompleted);

            await using var verifyScope = factory.Services.CreateAsyncScope();
            var verifyDb = verifyScope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            Assert.Equal(1, await verifyDb.UserAccounts.AsNoTracking().CountAsync(account => account.FirebaseUid == importerUid));
            Assert.Equal(3, await verifyDb.TrainingPrograms.AsNoTracking().CountAsync(program => program.OwnerUid == importerUid));
        }
        finally
        {
            using var cleanupA = await sourceOwnerA.DeleteAsync($"/api/programs/{sourceA.Id}");
            using var cleanupB = await sourceOwnerB.DeleteAsync($"/api/programs/{sourceB.Id}");
        }
    }

    [Fact]
    public async Task ConcurrentEditUnpublishAndArchive_KeepImportsPinnedAndStopLaterImports()
    {
        var ownerUid = $"sharing-concurrent-owner-{Guid.NewGuid():N}";
        var importerUid = $"sharing-concurrent-importer-{Guid.NewGuid():N}";
        using var owner = factory.CreateAuthenticatedClient(ownerUid);
        using var importer = factory.CreateAuthenticatedClient(importerUid);
        var editRaceSource = await CreateProgramAsync(owner, "Pinned Race Version", null, "barbell-back-squat", 3, 10);
        var unpublishRaceSource = await CreateProgramAsync(owner, "Unpublish Race Version", null, "push-up", 3, 12);
        var archiveRaceSource = await CreateProgramAsync(owner, "Archive Race Version", null, "conventional-deadlift", 2, 8);

        try
        {
            using var publishEditRace = await SetPublicationAsync(owner, editRaceSource.Id, published: true);
            using var publishUnpublishRace = await SetPublicationAsync(owner, unpublishRaceSource.Id, published: true);
            using var publishArchiveRace = await SetPublicationAsync(owner, archiveRaceSource.Id, published: true);
            Assert.Equal(HttpStatusCode.OK, publishEditRace.StatusCode);
            Assert.Equal(HttpStatusCode.OK, publishUnpublishRace.StatusCode);
            Assert.Equal(HttpStatusCode.OK, publishArchiveRace.StatusCode);

            var startEdit = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
            var pinnedImportTask = Task.Run(async () =>
            {
                await startEdit.Task;
                return await ImportAsync(importer, editRaceSource.Id, Guid.NewGuid());
            });
            var editTask = Task.Run(async () =>
            {
                await startEdit.Task;
                return await owner.PutAsJsonAsync($"/api/programs/{editRaceSource.Id}", new UpsertProgramRequest(
                    "Private Concurrent Edit",
                    "Private details",
                    null,
                    [new ProgramExerciseInput("pull-up", 5, 6, null, 90)]));
            });
            startEdit.SetResult(true);
            using var pinnedImport = await pinnedImportTask;
            using var concurrentEdit = await editTask;
            Assert.Equal(HttpStatusCode.Created, pinnedImport.StatusCode);
            Assert.Equal(HttpStatusCode.OK, concurrentEdit.StatusCode);
            var pinnedImportResult = await ReadImportResponseAsync(pinnedImport);
            var pinnedCopy = await importer.GetFromJsonAsync<ProgramDetailResponse>($"/api/programs/{pinnedImportResult.ProgramId}");
            Assert.NotNull(pinnedCopy);
            Assert.Equal("Pinned Race Version", pinnedCopy.Name);
            Assert.Equal("barbell-back-squat", Assert.Single(pinnedCopy.CurrentVersion.Exercises).ExerciseId);
            Assert.Equal(3, pinnedCopy.CurrentVersion.Exercises[0].TargetSets);

            var startUnpublish = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
            var unpublishImportTask = Task.Run(async () =>
            {
                await startUnpublish.Task;
                return await ImportAsync(importer, unpublishRaceSource.Id, Guid.NewGuid());
            });
            var unpublishTask = Task.Run(async () =>
            {
                await startUnpublish.Task;
                return await SetPublicationAsync(owner, unpublishRaceSource.Id, published: false);
            });
            startUnpublish.SetResult(true);
            using var importDuringUnpublish = await unpublishImportTask;
            using var unpublish = await unpublishTask;
            Assert.Equal(HttpStatusCode.OK, unpublish.StatusCode);
            Assert.Contains(importDuringUnpublish.StatusCode, new[] { HttpStatusCode.Created, HttpStatusCode.NotFound });
            using var afterUnpublish = await ImportAsync(importer, unpublishRaceSource.Id, Guid.NewGuid());
            Assert.Equal(HttpStatusCode.NotFound, afterUnpublish.StatusCode);

            var startArchive = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
            var archiveImportTask = Task.Run(async () =>
            {
                await startArchive.Task;
                return await ImportAsync(importer, archiveRaceSource.Id, Guid.NewGuid());
            });
            var archiveTask = Task.Run(async () =>
            {
                await startArchive.Task;
                return await owner.DeleteAsync($"/api/programs/{archiveRaceSource.Id}");
            });
            startArchive.SetResult(true);
            using var importDuringArchive = await archiveImportTask;
            using var archive = await archiveTask;
            Assert.Equal(HttpStatusCode.NoContent, archive.StatusCode);
            Assert.Contains(importDuringArchive.StatusCode, new[] { HttpStatusCode.Created, HttpStatusCode.NotFound });
            using var afterArchive = await ImportAsync(importer, archiveRaceSource.Id, Guid.NewGuid());
            Assert.Equal(HttpStatusCode.NotFound, afterArchive.StatusCode);
            using var archivedBrowse = await importer.GetAsync($"/api/shared-programs/{archiveRaceSource.Id}");
            Assert.Equal(HttpStatusCode.NotFound, archivedBrowse.StatusCode);
        }
        finally
        {
            using var cleanupEdit = await owner.DeleteAsync($"/api/programs/{editRaceSource.Id}");
            using var cleanupUnpublish = await owner.DeleteAsync($"/api/programs/{unpublishRaceSource.Id}");
            using var cleanupArchive = await owner.DeleteAsync($"/api/programs/{archiveRaceSource.Id}");
        }
    }

    [Fact]
    public async Task RejectedFirstUseWrites_DoNotCreateAnAccount()
    {
        var uid = $"sharing-rejected-first-use-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);

        using var invalidProgram = await client.PostAsJsonAsync("/api/programs", new UpsertProgramRequest(
            " ", null, null, [new ProgramExerciseInput("barbell-back-squat", 3, 10, 40m, 90)]));
        using var invalidWorkout = await client.PostAsJsonAsync("/api/workouts", new
        {
            performedAtUtc = DateTimeOffset.UtcNow,
            programVersionId = (Guid?)null,
            sets = Array.Empty<object>()
        });
        using var invalidSchedule = await client.PostAsJsonAsync("/api/scheduled-sessions", new
        {
            localStart = "not-a-local-time"
        });

        Assert.Equal(HttpStatusCode.BadRequest, invalidProgram.StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, invalidWorkout.StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, invalidSchedule.StatusCode);
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        Assert.False(await db.UserAccounts.AsNoTracking().AnyAsync(account => account.FirebaseUid == uid));
    }

    private static async Task<ProgramDetailResponse> CreateProgramAsync(
        HttpClient client,
        string name,
        string? description,
        string exerciseId,
        int targetSets,
        int targetReps,
        string? templateId = null)
    {
        using var response = await client.PostAsJsonAsync("/api/programs", new UpsertProgramRequest(
            name,
            description,
            templateId,
            [new ProgramExerciseInput(exerciseId, targetSets, targetReps, 40m, 90)]));
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var program = await response.Content.ReadFromJsonAsync<ProgramDetailResponse>();
        Assert.NotNull(program);
        return program;
    }

    private static async Task<HttpResponseMessage> SetPublicationAsync(
        HttpClient client, Guid programId, bool published, Guid? versionId = null)
    {
        if (published)
        {
            var terms = await client.GetFromJsonAsync<JsonElement>("/api/community/terms");
            using var accepted = await client.PutAsJsonAsync("/api/community/terms", new { version = terms.GetProperty("version").GetString() });
            accepted.EnsureSuccessStatusCode();
        }
        return await client.PutAsJsonAsync($"/api/programs/{programId}/publication", new ProgramPublicationRequest(published, versionId));
    }

    private static async Task<HttpResponseMessage> ImportAsync(HttpClient client, Guid programId, Guid idempotencyKey)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, $"/api/shared-programs/{programId}/imports");
        request.Headers.Add("Idempotency-Key", idempotencyKey.ToString("D"));
        return await client.SendAsync(request);
    }

    private static async Task<ProgramImportResponse> ReadImportResponseAsync(HttpResponseMessage response)
    {
        var result = await response.Content.ReadFromJsonAsync<ProgramImportResponse>();
        Assert.NotNull(result);
        return result;
    }

    private static async Task<List<SharedProgramSummaryResponse>> ReadAllPublishedPagesAsync(HttpClient client, int pageSize)
    {
        var results = new List<SharedProgramSummaryResponse>();
        Guid? cursor = null;
        var seen = new HashSet<Guid>();
        do
        {
            var path = $"/api/shared-programs?pageSize={pageSize}" +
                (cursor is null ? string.Empty : $"&afterId={cursor.Value:D}");
            var page = await client.GetFromJsonAsync<SharedProgramPageResponse>(path);
            Assert.NotNull(page);
            foreach (var item in page.Items)
            {
                Assert.True(seen.Add(item.Id), "Keyset pagination returned a duplicate program.");
                results.Add(item);
            }

            cursor = page.NextCursor;
        }
        while (cursor is not null);

        return results;
    }
}
