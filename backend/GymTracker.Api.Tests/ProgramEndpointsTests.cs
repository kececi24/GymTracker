using System.Globalization;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using GymTracker.Api.Endpoints;
using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class ProgramEndpointsTests(PostgresApiFactory factory)
{
    private static readonly JsonSerializerOptions WebJsonOptions = new(JsonSerializerDefaults.Web);

    public static IEnumerable<object[]> BlankMuscleGroupFilters =>
    [
        [""],
        ["   "],
        [new string(' ', 70)]
    ];

    public static IEnumerable<object[]> NonMatchingOrInvalidMuscleGroupFilters =>
    [
        ["Leg"],
        ["%"],
        ["____"],
        ["Calves"],
        ["Legs' OR '1'='1"],
        ["Legs\0"],
        ["\0"],
        [" \0 "],
        [new string('a', 64)],
        [new string('a', 65)],
        [$"  {new string('a', 65)}  "],
        [new string('\u0130', 64)]
    ];

    public static IEnumerable<object[]> InvalidExerciseIds =>
    [
        ["non-existent-exercise"],
        ["BARBELL-BACK-SQUAT"],
        ["   "],
        [new string('a', 64)],
        [new string('a', 65)],
        [$"  {new string('a', 65)}  "],
        ["barbell/back-squat"]
    ];

    public static IEnumerable<object[]> InvalidTemplateIds =>
    [
        ["non-existent-template"],
        ["FULL-BODY-FOUNDATION"],
        ["   "],
        [new string('a', 64)],
        [new string('a', 65)],
        [$"  {new string('a', 65)}  "],
        ["full-body/foundation"]
    ];

    [Theory]
    [InlineData("GET", "/api/exercises")]
    [InlineData("GET", "/api/exercises/barbell-back-squat")]
    [InlineData("GET", "/api/program-templates")]
    [InlineData("GET", "/api/program-templates/full-body-foundation")]
    [InlineData("GET", "/api/programs")]
    [InlineData("POST", "/api/programs")]
    [InlineData("GET", "/api/programs/00000000-0000-0000-0000-000000000001")]
    [InlineData("PUT", "/api/programs/00000000-0000-0000-0000-000000000001")]
    [InlineData("DELETE", "/api/programs/00000000-0000-0000-0000-000000000001")]
    [InlineData("GET", "/api/programs/00000000-0000-0000-0000-000000000001/versions/1")]
    [InlineData("GET", "/api/program-versions/00000000-0000-0000-0000-000000000001")]
    public async Task ProgramEndpoints_RequireAuthentication(string method, string path)
    {
        using var client = factory.CreateClient();
        using var request = new HttpRequestMessage(new HttpMethod(method), path);
        if (method is "POST" or "PUT")
        {
            request.Content = JsonContent.Create(new UpsertProgramRequest("Test", null, "full-body-foundation", null));
        }

        using var response = await client.SendAsync(request);
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);

        var error = await response.Content.ReadFromJsonAsync<ApiErrorResponse>();
        Assert.NotNull(error);
        Assert.False(string.IsNullOrWhiteSpace(error.Error));
    }

    [Theory]
    [InlineData("/api/exercises")]
    [InlineData("/api/exercises/barbell-back-squat")]
    [InlineData("/api/program-templates")]
    [InlineData("/api/program-templates/full-body-foundation")]
    public async Task CatalogueAndTemplateEndpoints_RejectExpiredAndWrongProjectTokens(string path)
    {
        var invalidTokens = new[]
        {
            PostgresApiFactory.CreateFirebaseJwt(
                uid: "cat-expired-user",
                email: "cat-expired@example.com",
                expiresAtUtc: DateTimeOffset.UtcNow.AddMinutes(-5)),
            PostgresApiFactory.CreateFirebaseJwt(
                uid: "cat-wrong-project-user",
                email: "cat-wrong-project@example.com",
                projectId: "wrong-firebase-project"),
            PostgresApiFactory.CreateFirebaseJwt(
                uid: "cat-invalid-issuer-user",
                email: "cat-invalid-issuer@example.com",
                issuerOverride: "https://evil.example.com/gymtracker-pilot")
        };

        foreach (var jwt in invalidTokens)
        {
            using var client = factory.CreateClient();
            client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", jwt);

            using var response = await client.GetAsync(path);
            Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);

            var error = await response.Content.ReadFromJsonAsync<ApiErrorResponse>();
            Assert.NotNull(error);
            Assert.False(string.IsNullOrWhiteSpace(error.Error));
        }
    }

    [Fact]
    public async Task ListExercises_ReturnsExpandedCatalogueAndPreservesSeededExercises()
    {
        using var client = factory.CreateAuthenticatedClient($"cat-list-all-{Guid.NewGuid():N}");

        using var response = await client.GetAsync("/api/exercises");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var exercises = await response.Content.ReadFromJsonAsync<List<ExerciseDto>>();
        Assert.NotNull(exercises);
        Assert.Equal(80, exercises.Count);
        Assert.All(exercises, ex =>
        {
            Assert.False(string.IsNullOrWhiteSpace(ex.Id));
            Assert.False(string.IsNullOrWhiteSpace(ex.Name));
            Assert.False(string.IsNullOrWhiteSpace(ex.PrimaryMuscleGroup));
            Assert.False(string.IsNullOrWhiteSpace(ex.Category));
            Assert.False(string.IsNullOrWhiteSpace(ex.DefaultEquipment));
            Assert.False(string.IsNullOrWhiteSpace(ex.Description));
        });

        Assert.Equal(exercises.Count, exercises.Select(e => e.Id).Distinct(StringComparer.Ordinal).Count());
        Assert.Contains(exercises, e => e.PrimaryMuscleGroup == "Neck");
        Assert.Contains(exercises, e => e.PrimaryMuscles!.Contains("Calves"));
        Assert.All(exercises, e =>
        {
            Assert.NotEmpty(e.Instructions!);
            Assert.NotNull(e.PrimaryTarget);
        });

        var seededIds = CatalogSeedData.Exercises.Select(e => e.Id).ToHashSet();
        var seeded = exercises.Where(e => seededIds.Contains(e.Id)).ToArray();
        Assert.Equal(16, seeded.Count(e => e.Category == "Resistance"));
        Assert.Equal(4, seeded.Count(e => e.Category == "Bodyweight"));
        var expectedOrder = CatalogSeedData.Exercises
            .OrderBy(e => e.PrimaryMuscleGroup, StringComparer.Ordinal)
            .ThenBy(e => e.Name, StringComparer.Ordinal)
            .ThenBy(e => e.Id, StringComparer.Ordinal)
            .Select(e => e.Id)
            .ToArray();

        Assert.Equal(expectedOrder, seeded.Select(e => e.Id).ToArray());
    }

    [Fact]
    public async Task ListExercises_FiltersExactlyByPrimaryTargetAndRetainsHistoricalDetail()
    {
        using var client = factory.CreateAuthenticatedClient($"catalogue-targets-{Guid.NewGuid():N}");
        foreach (var target in ExerciseTargets.All)
        {
            var rows = await client.GetFromJsonAsync<List<ExerciseDto>>(
                $"/api/exercises?primaryTargetId={target.Id}");
            Assert.NotNull(rows);
            Assert.NotEmpty(rows);
            Assert.All(rows, row =>
            {
                Assert.Equal(target, row.PrimaryTarget);
                Assert.DoesNotContain(target.Id, row.SecondaryTargetIds!);
            });
        }

        var biceps = await client.GetFromJsonAsync<List<ExerciseDto>>("/api/exercises?primaryTargetId=BICEPS");
        Assert.Contains(biceps!, exercise => exercise.Id == "dumbbell-bicep-curl");
        Assert.DoesNotContain(biceps!, exercise => exercise.Id == "tricep-rope-pushdown");
        Assert.Empty((await client.GetFromJsonAsync<List<ExerciseDto>>("/api/exercises?primaryTargetId=arms"))!);

        // A prior catalogue entry remains resolvable even though its logging requires duration.
        var treadmill = Convert.ToHexStringLower(System.Security.Cryptography.MD5.HashData(
            System.Text.Encoding.UTF8.GetBytes("Walking_Treadmill")));
        var historical = await client.GetFromJsonAsync<ExerciseDto>($"/api/exercises/fedb-{treadmill}");
        Assert.NotNull(historical);
        Assert.False(historical.IsSelectable);
        Assert.Equal("cardio", historical.PrimaryTarget!.Id);
    }

    [Fact]
    public async Task GetExerciseById_ExposesImportedMetadataWithoutDuplicatingLegacyExercises()
    {
        using var client = factory.CreateAuthenticatedClient($"cat-import-{Guid.NewGuid():N}");
        var list = await client.GetFromJsonAsync<List<ExerciseDto>>("/api/exercises");
        Assert.NotNull(list);
        var shrug = Assert.Single(list, exercise => exercise.Name == "Dumbbell Shrug");
        Assert.Contains("Trapezius", shrug.PrimaryMuscles!);
        Assert.Equal("Dumbbell", shrug.DefaultEquipment);

        var detail = await client.GetFromJsonAsync<ExerciseDto>($"/api/exercises/{shrug.Id}");
        Assert.NotNull(detail);
        Assert.Equal("free-exercise-db", detail.Source);
        Assert.Equal("Dumbbell_Shrug", detail.SourceId);
        Assert.NotEmpty(detail.Instructions!);
        Assert.False(string.IsNullOrWhiteSpace(detail.Difficulty));

        var pushup = Assert.Single(list, exercise => exercise.Name is "Pushups" or "Push-Up");
        Assert.Equal("push-up", pushup.Id);
        var legacyDetail = await client.GetFromJsonAsync<ExerciseDto>("/api/exercises/push-up");
        Assert.NotNull(legacyDetail);
        Assert.Equal("Pushups", legacyDetail.SourceId);
    }

    [Theory]
    [InlineData("Arms", 3, new[] { "dumbbell-bicep-curl", "parallel-bar-dip", "tricep-rope-pushdown" })]
    [InlineData("Back", 4, new[] { "barbell-bent-over-row", "conventional-deadlift", "pull-up", "lat-pulldown" })]
    [InlineData("Chest", 4, new[] { "barbell-bench-press", "cable-chest-fly", "incline-dumbbell-press", "push-up" })]
    [InlineData("Core", 2, new[] { "cable-woodchopper", "hanging-leg-raise" })]
    [InlineData("Legs", 4, new[] { "barbell-back-squat", "walking-lunge", "leg-press", "romanian-deadlift" })]
    [InlineData("Shoulders", 3, new[] { "dumbbell-lateral-raise", "overhead-barbell-press", "face-pull" })]
    public async Task ListExercises_FiltersAllSixMuscleGroupsWithExpectedCountsAndSortOrder(
        string muscleGroup,
        int expectedCount,
        string[] expectedOrderedIds)
    {
        using var client = factory.CreateAuthenticatedClient($"cat-filter-group-{Guid.NewGuid():N}");

        using var response = await client.GetAsync($"/api/exercises?muscleGroup={Uri.EscapeDataString(muscleGroup)}");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var exercises = await response.Content.ReadFromJsonAsync<List<ExerciseDto>>();
        Assert.NotNull(exercises);
        Assert.True(exercises.Count > expectedCount);
        Assert.All(exercises, ex => Assert.Equal(muscleGroup, ex.PrimaryMuscleGroup));
        Assert.Equal(expectedOrderedIds, exercises.Select(e => e.Id).Where(expectedOrderedIds.Contains).ToArray());
    }

    [Theory]
    [InlineData("legs", "Legs", 4)]
    [InlineData("LEGS", "Legs", 4)]
    [InlineData("  lEgS  ", "Legs", 4)]
    [InlineData("\tShoulders\t", "Shoulders", 3)]
    [InlineData("  cOrE  ", "Core", 2)]
    public async Task ListExercises_MuscleGroupFilterIsCaseInsensitiveAndTrimmed(
        string rawFilter,
        string expectedMuscleGroup,
        int expectedCount)
    {
        using var client = factory.CreateAuthenticatedClient($"cat-filter-case-{Guid.NewGuid():N}");

        using var response = await client.GetAsync($"/api/exercises?muscleGroup={Uri.EscapeDataString(rawFilter)}");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var exercises = await response.Content.ReadFromJsonAsync<List<ExerciseDto>>();
        Assert.NotNull(exercises);
        Assert.True(exercises.Count > expectedCount);
        Assert.All(exercises, ex => Assert.Equal(expectedMuscleGroup, ex.PrimaryMuscleGroup));
    }

    [Theory]
    [MemberData(nameof(BlankMuscleGroupFilters))]
    public async Task ListExercises_BlankOrWhitespaceMuscleGroupReturnsFullCatalogue(string blankFilter)
    {
        using var client = factory.CreateAuthenticatedClient($"cat-filter-blank-{Guid.NewGuid():N}");

        using var response = await client.GetAsync($"/api/exercises?muscleGroup={Uri.EscapeDataString(blankFilter)}");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var exercises = await response.Content.ReadFromJsonAsync<List<ExerciseDto>>();
        Assert.NotNull(exercises);
        Assert.Equal(80, exercises.Count);
    }

    [Theory]
    [MemberData(nameof(NonMatchingOrInvalidMuscleGroupFilters))]
    public async Task ListExercises_RejectsPartialWildcardUnknownOverlongAndNullByteFiltersWithEmptyList(string filter)
    {
        using var client = factory.CreateAuthenticatedClient($"cat-filter-invalid-{Guid.NewGuid():N}");

        using var response = await client.GetAsync($"/api/exercises?muscleGroup={Uri.EscapeDataString(filter)}");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var exercises = await response.Content.ReadFromJsonAsync<List<ExerciseDto>>();
        Assert.NotNull(exercises);
        Assert.Empty(exercises);
    }

    [Fact]
    public async Task ListExercises_RawNullByteInQueryStringViaTestServer_ReturnsEmptyList()
    {
        var jwt = PostgresApiFactory.CreateFirebaseJwt(
            uid: $"cat-filter-raw-nul-{Guid.NewGuid():N}",
            email: "cat-filter-raw-nul@example.com");

        var httpContext = await factory.Server.SendAsync(context =>
        {
            context.Request.Method = HttpMethods.Get;
            context.Request.Path = new PathString("/api/exercises");
            context.Request.QueryString = new QueryString("?muscleGroup=Legs\0");
            context.Request.Headers.Authorization = $"Bearer {jwt}";
        });

        Assert.Equal(StatusCodes.Status200OK, httpContext.Response.StatusCode);
        if (httpContext.Response.Body.CanSeek)
        {
            httpContext.Response.Body.Position = 0;
        }

        var exercises = await JsonSerializer.DeserializeAsync<List<ExerciseDto>>(httpContext.Response.Body, WebJsonOptions);
        Assert.NotNull(exercises);
        Assert.Empty(exercises);
    }

    [Fact]
    public async Task ListExercises_UnderTurkishLocale_HandlesMuscleGroupFilter()
    {
        // Enable ExecutionContext propagation so tr-TR flows into the TestServer request pipeline.
        // Note: none of the 6 seeded muscle groups contain 'I'; NormalizeMuscleGroupFilter_IsCultureInvariantUnderTurkishLocale
        // directly enforces dotted/dotless-I invariance under tr-TR.
        var originalCulture = CultureInfo.CurrentCulture;
        var originalUiCulture = CultureInfo.CurrentUICulture;
        var originalPreserveExecutionContext = factory.Server.PreserveExecutionContext;
        var turkishCulture = CultureInfo.GetCultureInfo("tr-TR");

        try
        {
            factory.Server.PreserveExecutionContext = true;
            CultureInfo.CurrentCulture = turkishCulture;
            CultureInfo.CurrentUICulture = turkishCulture;

            using var client = factory.CreateAuthenticatedClient($"cat-filter-tr-{Guid.NewGuid():N}");

            using var shouldersResponse = await client.GetAsync("/api/exercises?muscleGroup=SHOULDERS");
            Assert.Equal(HttpStatusCode.OK, shouldersResponse.StatusCode);
            var shoulders = await shouldersResponse.Content.ReadFromJsonAsync<List<ExerciseDto>>();
            Assert.NotNull(shoulders);
            Assert.Contains(shoulders, exercise => exercise.Id == "dumbbell-lateral-raise");
            Assert.All(shoulders, ex => Assert.Equal("Shoulders", ex.PrimaryMuscleGroup));

            using var legsResponse = await client.GetAsync($"/api/exercises?muscleGroup={Uri.EscapeDataString("  Legs  ")}");
            Assert.Equal(HttpStatusCode.OK, legsResponse.StatusCode);
            var legs = await legsResponse.Content.ReadFromJsonAsync<List<ExerciseDto>>();
            Assert.NotNull(legs);
            Assert.Contains(legs, exercise => exercise.Id == "barbell-back-squat");
            Assert.All(legs, ex => Assert.Equal("Legs", ex.PrimaryMuscleGroup));

            using var unknownResponse = await client.GetAsync("/api/exercises?muscleGroup=HIGH-INTENSITY");
            Assert.Equal(HttpStatusCode.OK, unknownResponse.StatusCode);
            var unknown = await unknownResponse.Content.ReadFromJsonAsync<List<ExerciseDto>>();
            Assert.NotNull(unknown);
            Assert.Empty(unknown);
        }
        finally
        {
            factory.Server.PreserveExecutionContext = originalPreserveExecutionContext;
            CultureInfo.CurrentCulture = originalCulture;
            CultureInfo.CurrentUICulture = originalUiCulture;
        }
    }

    [Fact]
    public void NormalizeMuscleGroupFilter_IsCultureInvariantUnderTurkishLocale()
    {
        var originalCulture = CultureInfo.CurrentCulture;
        var originalUiCulture = CultureInfo.CurrentUICulture;
        var turkishCulture = CultureInfo.GetCultureInfo("tr-TR");

        try
        {
            CultureInfo.CurrentCulture = turkishCulture;
            CultureInfo.CurrentUICulture = turkishCulture;

            Assert.Null(ProgramEndpoints.NormalizeMuscleGroupFilter(null));
            Assert.Null(ProgramEndpoints.NormalizeMuscleGroupFilter(string.Empty));
            Assert.Null(ProgramEndpoints.NormalizeMuscleGroupFilter("   "));
            Assert.Null(ProgramEndpoints.NormalizeMuscleGroupFilter("\t\r\n"));
            Assert.Equal("legs", ProgramEndpoints.NormalizeMuscleGroupFilter("  Legs  "));
            Assert.Equal("isometric-core", ProgramEndpoints.NormalizeMuscleGroupFilter("  ISOMETRIC-CORE  "));
            Assert.Equal("high-intensity", ProgramEndpoints.NormalizeMuscleGroupFilter("  HIGH-INTENSITY  "));
        }
        finally
        {
            CultureInfo.CurrentCulture = originalCulture;
            CultureInfo.CurrentUICulture = originalUiCulture;
        }
    }

    [Fact]
    public async Task FilterExercisesByNormalizedMuscleGroup_UsesPosixCCollationInGeneratedSql()
    {
        using var scope = factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();

        var sql = ProgramEndpoints
            .FilterExercisesByNormalizedMuscleGroup(db.Exercises.AsNoTracking(), "isometric-core")
            .ToQueryString();

        Assert.Contains("COLLATE \"C\"", sql, StringComparison.Ordinal);
        Assert.Contains("lower(", sql, StringComparison.OrdinalIgnoreCase);
        Assert.DoesNotContain("LIKE", sql, StringComparison.OrdinalIgnoreCase);

        var matchesAsciiI = await db.Database
            .SqlQueryRaw<bool>("SELECT lower('ISOMETRIC-CORE' COLLATE \"C\") = 'isometric-core' AS \"Value\"")
            .SingleAsync();
        Assert.True(matchesAsciiI);
    }

    [Theory]
    [InlineData("barbell-back-squat", "barbell-back-squat")]
    [InlineData(" barbell-back-squat ", "barbell-back-squat")]
    [InlineData("hanging-leg-raise", "hanging-leg-raise")]
    public async Task GetExerciseById_ReturnsExactSeededExerciseAndTrimsWhitespace(string routeId, string expectedId)
    {
        using var client = factory.CreateAuthenticatedClient($"cat-ex-detail-{Guid.NewGuid():N}");

        using var response = await client.GetAsync($"/api/exercises/{Uri.EscapeDataString(routeId)}");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var actual = await response.Content.ReadFromJsonAsync<ExerciseDto>();
        Assert.NotNull(actual);

        var expected = CatalogSeedData.Exercises.Single(e => e.Id == expectedId);
        Assert.Equal(expected.Id, actual.Id);
        Assert.Equal(expected.Name, actual.Name);
        Assert.Equal(expected.PrimaryMuscleGroup, actual.PrimaryMuscleGroup);
        Assert.Equal(expected.Category, actual.Category);
        Assert.Equal(expected.DefaultEquipment, actual.DefaultEquipment);
        Assert.Equal(expected.Description, actual.Description);
    }

    [Theory]
    [MemberData(nameof(InvalidExerciseIds))]
    public async Task GetExerciseById_ReturnsNotFoundForMissingWrongCaseBlankEncodedSlashOrOverlongIds(string routeId)
    {
        using var client = factory.CreateAuthenticatedClient($"cat-ex-404-{Guid.NewGuid():N}");

        using var response = await client.GetAsync($"/api/exercises/{Uri.EscapeDataString(routeId)}");
        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);

        var error = await response.Content.ReadFromJsonAsync<ApiErrorResponse>();
        Assert.NotNull(error);
        Assert.Equal("Exercise not found.", error.Error);
    }

    [Theory]
    [InlineData("/api/exercises/barbell-back-squat\0")]
    [InlineData("/api/exercises/\0")]
    [InlineData("/api/exercises/ \0 ")]
    public async Task GetExerciseById_RawNullBytePathViaTestServer_ReturnsNotFound(string path)
    {
        var jwt = PostgresApiFactory.CreateFirebaseJwt(
            uid: $"cat-ex-raw-nul-{Guid.NewGuid():N}",
            email: "cat-ex-raw-nul@example.com");

        var httpContext = await factory.Server.SendAsync(context =>
        {
            context.Request.Method = HttpMethods.Get;
            context.Request.Path = new PathString(path);
            context.Request.Headers.Authorization = $"Bearer {jwt}";
        });

        Assert.Equal(StatusCodes.Status404NotFound, httpContext.Response.StatusCode);
        if (httpContext.Response.Body.CanSeek)
        {
            httpContext.Response.Body.Position = 0;
        }

        var error = await JsonSerializer.DeserializeAsync<ApiErrorResponse>(httpContext.Response.Body, WebJsonOptions);
        Assert.NotNull(error);
        Assert.Equal("Exercise not found.", error.Error);
    }

    [Fact]
    public async Task ListProgramTemplates_ReturnsThreeSeededTemplatesInIdOrderWithOrderedHydratedExercises()
    {
        using var client = factory.CreateAuthenticatedClient($"cat-tpl-list-{Guid.NewGuid():N}");

        using var response = await client.GetAsync("/api/program-templates");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var templates = await response.Content.ReadFromJsonAsync<List<ProgramTemplateDto>>();
        Assert.NotNull(templates);
        Assert.Equal(
            ["full-body-foundation", "push-pull-legs-hypertrophy", "upper-lower-strength"],
            templates.Select(t => t.Id).ToArray());

        foreach (var template in templates)
        {
            AssertTemplateMatchesSeed(template);
        }

        var fullBody = templates[0];
        var hangingLegRaise = Assert.Single(fullBody.Exercises, e => e.ExerciseId == "hanging-leg-raise");
        Assert.Equal("Bodyweight", hangingLegRaise.Category);
        Assert.Null(hangingLegRaise.TargetLoadKg);
    }

    [Fact]
    public async Task CatalogueAndTemplateQueries_ReadNewPostgresRecords()
    {
        var id = $"catalogue-query-{Guid.NewGuid():N}";
        var exercise = new Exercise
        {
            Id = id,
            Name = "Isometric Hold",
            PrimaryMuscleGroup = "Isometric Core",
            Category = "Bodyweight",
            DefaultEquipment = "None",
            Description = "Hold a steady position."
        };
        var template = new ProgramTemplate
        {
            Id = id,
            Name = "Isometric Session",
            Description = "A session built around a single hold.",
            RecommendedExperienceLevel = "Beginner",
            Exercises =
            [
                new ProgramTemplateExercise
                {
                    TemplateId = id,
                    ExerciseId = id,
                    DisplayOrder = 1,
                    TargetSets = 3,
                    TargetReps = 4,
                    RestSeconds = 45
                }
            ]
        };

        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        db.AddRange(exercise, template);
        await db.SaveChangesAsync();

        try
        {
            using var client = factory.CreateAuthenticatedClient(id);
            var filter = Uri.EscapeDataString("  ISOMETRIC CORE  ");
            var exercises = await client.GetFromJsonAsync<List<ExerciseDto>>($"/api/exercises?muscleGroup={filter}");
            Assert.NotNull(exercises);
            var listedExercise = Assert.Single(exercises);
            Assert.Empty(listedExercise.PrimaryMuscles!);
            Assert.Empty(listedExercise.SecondaryMuscles!);
            Assert.Equal(new ExerciseDto(id, exercise.Name, exercise.PrimaryMuscleGroup, exercise.Category,
                exercise.DefaultEquipment, exercise.Description),
                listedExercise with
                {
                    PrimaryMuscles = null,
                    SecondaryMuscles = null,
                    Instructions = null,
                    PrimaryTarget = null,
                    SecondaryTargetIds = null
                });

            using var app = factory.WithWebHostBuilder(_ => { });
            using var templateClient = app.CreateClient();
            templateClient.DefaultRequestHeaders.Authorization = client.DefaultRequestHeaders.Authorization;
            var templates = await templateClient.GetFromJsonAsync<List<ProgramTemplateDto>>("/api/program-templates");
            Assert.NotNull(templates);
            var listed = Assert.Single(templates, item => item.Id == id);
            var detail = await templateClient.GetFromJsonAsync<ProgramTemplateDto>($"/api/program-templates/{id}");
            Assert.NotNull(detail);
            AssertTemplatesEqual(listed, detail);
            Assert.Equal(template.Name, detail.Name);
            Assert.Equal(new ProgramExerciseSnapshotDto(id, exercise.Name, exercise.PrimaryMuscleGroup,
                exercise.Category, 1, 3, 4, null, 45, ExerciseTargets.Find(exercise.PrimaryTargetId)),
                Assert.Single(detail.Exercises));
        }
        finally
        {
            db.RemoveRange(template, exercise);
            await db.SaveChangesAsync();
        }
    }

    [Theory]
    [InlineData("full-body-foundation", "full-body-foundation")]
    [InlineData("push-pull-legs-hypertrophy", "push-pull-legs-hypertrophy")]
    [InlineData("upper-lower-strength", "upper-lower-strength")]
    [InlineData(" full-body-foundation ", "full-body-foundation")]
    public async Task GetProgramTemplateById_ReturnsHydratedTemplateAndTrimsWhitespace(string routeId, string expectedId)
    {
        using var client = factory.CreateAuthenticatedClient($"cat-tpl-detail-{Guid.NewGuid():N}");

        using var response = await client.GetAsync($"/api/program-templates/{Uri.EscapeDataString(routeId)}");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var template = await response.Content.ReadFromJsonAsync<ProgramTemplateDto>();
        Assert.NotNull(template);
        Assert.Equal(expectedId, template.Id);
        AssertTemplateMatchesSeed(template);

        if (expectedId == "full-body-foundation")
        {
            var hangingLegRaise = Assert.Single(template.Exercises, e => e.ExerciseId == "hanging-leg-raise");
            Assert.Equal("Bodyweight", hangingLegRaise.Category);
            Assert.Null(hangingLegRaise.TargetLoadKg);
        }
    }

    [Theory]
    [MemberData(nameof(InvalidTemplateIds))]
    public async Task GetProgramTemplateById_ReturnsNotFoundForMissingWrongCaseBlankEncodedSlashOrOverlongIds(string routeId)
    {
        using var client = factory.CreateAuthenticatedClient($"cat-tpl-404-{Guid.NewGuid():N}");

        using var response = await client.GetAsync($"/api/program-templates/{Uri.EscapeDataString(routeId)}");
        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);

        var error = await response.Content.ReadFromJsonAsync<ApiErrorResponse>();
        Assert.NotNull(error);
        Assert.Equal("Program template not found.", error.Error);
    }

    [Theory]
    [InlineData("/api/program-templates/full-body-foundation\0")]
    [InlineData("/api/program-templates/\0")]
    [InlineData("/api/program-templates/ \0 ")]
    public async Task GetProgramTemplateById_RawNullBytePathViaTestServer_ReturnsNotFound(string path)
    {
        var jwt = PostgresApiFactory.CreateFirebaseJwt(
            uid: $"cat-tpl-raw-nul-{Guid.NewGuid():N}",
            email: "cat-tpl-raw-nul@example.com");

        var httpContext = await factory.Server.SendAsync(context =>
        {
            context.Request.Method = HttpMethods.Get;
            context.Request.Path = new PathString(path);
            context.Request.Headers.Authorization = $"Bearer {jwt}";
        });

        Assert.Equal(StatusCodes.Status404NotFound, httpContext.Response.StatusCode);
        if (httpContext.Response.Body.CanSeek)
        {
            httpContext.Response.Body.Position = 0;
        }

        var error = await JsonSerializer.DeserializeAsync<ApiErrorResponse>(httpContext.Response.Body, WebJsonOptions);
        Assert.NotNull(error);
        Assert.Equal("Program template not found.", error.Error);
    }

    [Fact]
    public async Task CatalogueAndTemplates_AreSharedAndIdenticalAcrossAuthenticatedUsers()
    {
        using var userAClient = factory.CreateAuthenticatedClient($"cat-user-a-{Guid.NewGuid():N}");
        using var userBClient = factory.CreateAuthenticatedClient($"cat-user-b-{Guid.NewGuid():N}");

        var exercisesA = await userAClient.GetFromJsonAsync<List<ExerciseDto>>("/api/exercises");
        var exercisesB = await userBClient.GetFromJsonAsync<List<ExerciseDto>>("/api/exercises");
        Assert.NotNull(exercisesA);
        Assert.NotNull(exercisesB);
        Assert.Equal(JsonSerializer.Serialize(exercisesA), JsonSerializer.Serialize(exercisesB));

        var exerciseA = await userAClient.GetFromJsonAsync<ExerciseDto>("/api/exercises/barbell-back-squat");
        var exerciseB = await userBClient.GetFromJsonAsync<ExerciseDto>("/api/exercises/barbell-back-squat");
        Assert.NotNull(exerciseA);
        Assert.NotNull(exerciseB);
        Assert.Equal(JsonSerializer.Serialize(exerciseA), JsonSerializer.Serialize(exerciseB));

        var templatesA = await userAClient.GetFromJsonAsync<List<ProgramTemplateDto>>("/api/program-templates");
        var templatesB = await userBClient.GetFromJsonAsync<List<ProgramTemplateDto>>("/api/program-templates");
        Assert.NotNull(templatesA);
        Assert.NotNull(templatesB);
        Assert.Equal(templatesA.Count, templatesB.Count);
        for (var i = 0; i < templatesA.Count; i++)
        {
            AssertTemplatesEqual(templatesA[i], templatesB[i]);
        }

        var templateA = await userAClient.GetFromJsonAsync<ProgramTemplateDto>("/api/program-templates/full-body-foundation");
        var templateB = await userBClient.GetFromJsonAsync<ProgramTemplateDto>("/api/program-templates/full-body-foundation");
        Assert.NotNull(templateA);
        Assert.NotNull(templateB);
        AssertTemplatesEqual(templateA, templateB);
    }

    [Fact]
    public async Task OpenApiDocument_IncludesCatalogueAndTemplateContractsWithExpectedResponses()
    {
        using var client = factory.CreateClient();
        using var response = await client.GetAsync("/openapi/v1.json");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        using var document = await response.Content.ReadFromJsonAsync<JsonDocument>();
        Assert.NotNull(document);

        var paths = document.RootElement.GetProperty("paths");

        AssertOpenApiGetOperation(
            paths,
            path: "/api/exercises",
            expectedOperationId: "ListExercises",
            expectedParameterName: "muscleGroup",
            expectedParameterIn: "query",
            expectedStatusCodes: ["200", "401"]);

        AssertOpenApiGetOperation(
            paths,
            path: "/api/exercises/{exerciseId}",
            expectedOperationId: "GetExercise",
            expectedParameterName: "exerciseId",
            expectedParameterIn: "path",
            expectedStatusCodes: ["200", "401", "404"]);

        AssertOpenApiGetOperation(
            paths,
            path: "/api/program-templates",
            expectedOperationId: "ListProgramTemplates",
            expectedParameterName: null,
            expectedParameterIn: null,
            expectedStatusCodes: ["200", "401"]);

        AssertOpenApiGetOperation(
            paths,
            path: "/api/program-templates/{templateId}",
            expectedOperationId: "GetProgramTemplate",
            expectedParameterName: "templateId",
            expectedParameterIn: "path",
            expectedStatusCodes: ["200", "401", "404"]);
    }

    private static void AssertTemplateMatchesSeed(ProgramTemplateDto actual)
    {
        var seedTemplate = CatalogSeedData.Templates.Single(t => t.Id == actual.Id);
        Assert.Equal(seedTemplate.Name, actual.Name);
        Assert.Equal(seedTemplate.Description, actual.Description);
        Assert.Equal(seedTemplate.RecommendedExperienceLevel, actual.RecommendedExperienceLevel);

        var expectedExercises = CatalogSeedData.TemplateExercises
            .Where(te => te.TemplateId == actual.Id)
            .OrderBy(te => te.DisplayOrder)
            .ThenBy(te => te.ExerciseId, StringComparer.Ordinal)
            .ToArray();

        Assert.Equal([1, 2, 3, 4], actual.Exercises.Select(e => e.DisplayOrder).ToArray());
        Assert.Equal(expectedExercises.Length, actual.Exercises.Count);

        for (var i = 0; i < expectedExercises.Length; i++)
        {
            var expectedPrescribed = expectedExercises[i];
            var seedExercise = CatalogSeedData.Exercises.Single(e => e.Id == expectedPrescribed.ExerciseId);
            var actualExercise = actual.Exercises[i];

            Assert.Equal(expectedPrescribed.ExerciseId, actualExercise.ExerciseId);
            Assert.Equal(seedExercise.Name, actualExercise.ExerciseName);
            Assert.Equal(seedExercise.PrimaryMuscleGroup, actualExercise.PrimaryMuscleGroup);
            Assert.Equal(seedExercise.Category, actualExercise.Category);
            Assert.Equal(expectedPrescribed.DisplayOrder, actualExercise.DisplayOrder);
            Assert.Equal(expectedPrescribed.TargetSets, actualExercise.TargetSets);
            Assert.Equal(expectedPrescribed.TargetReps, actualExercise.TargetReps);
            Assert.Equal(expectedPrescribed.TargetLoadKg, actualExercise.TargetLoadKg);
            Assert.Equal(expectedPrescribed.RestSeconds, actualExercise.RestSeconds);
        }
    }

    private static void AssertTemplatesEqual(ProgramTemplateDto expected, ProgramTemplateDto actual)
    {
        Assert.Equal(expected.Id, actual.Id);
        Assert.Equal(expected.Name, actual.Name);
        Assert.Equal(expected.Description, actual.Description);
        Assert.Equal(expected.RecommendedExperienceLevel, actual.RecommendedExperienceLevel);
        Assert.Equal(expected.Exercises, actual.Exercises);
    }

    private static void AssertOpenApiGetOperation(
        JsonElement paths,
        string path,
        string expectedOperationId,
        string? expectedParameterName,
        string? expectedParameterIn,
        string[] expectedStatusCodes)
    {
        Assert.True(paths.TryGetProperty(path, out var pathItem), $"Missing OpenAPI path '{path}'.");
        Assert.True(pathItem.TryGetProperty("get", out var getOperation), $"Missing GET operation on '{path}'.");
        Assert.True(getOperation.TryGetProperty("operationId", out var operationId), $"Missing operationId on '{path}'.");
        Assert.Equal(expectedOperationId, operationId.GetString());

        if (expectedParameterName is not null)
        {
            Assert.True(getOperation.TryGetProperty("parameters", out var parameters), $"Missing parameters on '{path}'.");
            var matchingParameter = parameters.EnumerateArray().FirstOrDefault(parameter =>
                parameter.TryGetProperty("name", out var name)
                && name.GetString() == expectedParameterName
                && parameter.TryGetProperty("in", out var location)
                && location.GetString() == expectedParameterIn);
            Assert.True(
                matchingParameter.ValueKind == JsonValueKind.Object,
                $"Missing '{expectedParameterIn}' parameter '{expectedParameterName}' on '{path}'.");

            var isRequired = matchingParameter.TryGetProperty("required", out var requiredProp) && requiredProp.GetBoolean();
            if (expectedParameterIn == "path")
            {
                Assert.True(isRequired, $"Path parameter '{expectedParameterName}' on '{path}' must be required.");
            }
            else
            {
                Assert.False(isRequired, $"Query parameter '{expectedParameterName}' on '{path}' must be optional.");
            }
        }
        else if (getOperation.TryGetProperty("parameters", out var unexpectedParameters))
        {
            Assert.Equal(0, unexpectedParameters.GetArrayLength());
        }

        Assert.True(getOperation.TryGetProperty("responses", out var responses), $"Missing responses on '{path}'.");
        foreach (var statusCode in expectedStatusCodes)
        {
            Assert.True(responses.TryGetProperty(statusCode, out var response), $"Missing '{statusCode}' response on '{path}'.");
            Assert.True(
                response.TryGetProperty("content", out var content)
                && content.TryGetProperty("application/json", out var jsonMediaType)
                && jsonMediaType.TryGetProperty("schema", out _),
                $"Missing application/json schema on '{statusCode}' response for '{path}'.");
        }
    }

    [Theory]
    [InlineData("name")]
    [InlineData("empty-exercises")]
    [InlineData("unknown-exercise")]
    [InlineData("sets")]
    [InlineData("repetitions")]
    [InlineData("load")]
    [InlineData("rest")]
    public async Task InvalidProgramWrites_DoNotCreateProgramsOrVersions(string invalidField)
    {
        using var client = factory.CreateAuthenticatedClient($"program-validation-{Guid.NewGuid():N}");
        var valid = new UpsertProgramRequest("Original", "Keep this snapshot", null,
            [new ProgramExerciseInput("barbell-back-squat", 3, 10, 40m, 90)]);
        using var create = await client.PostAsJsonAsync("/api/programs", valid);
        Assert.Equal(HttpStatusCode.Created, create.StatusCode);
        var original = await create.Content.ReadFromJsonAsync<ProgramDetailResponse>();
        Assert.NotNull(original);

        var exercise = valid.Exercises![0];
        var invalid = invalidField switch
        {
            "name" => valid with { Name = " " },
            "empty-exercises" => valid with { Exercises = [] },
            "unknown-exercise" => valid with { Exercises = [exercise with { ExerciseId = "missing-exercise" }] },
            "sets" => valid with { Exercises = [exercise with { TargetSets = 0 }] },
            "repetitions" => valid with { Exercises = [exercise with { TargetReps = 0 }] },
            "load" => valid with { Exercises = [exercise with { TargetLoadKg = -1m }] },
            "rest" => valid with { Exercises = [exercise with { RestSeconds = -1 }] },
            _ => throw new ArgumentOutOfRangeException(nameof(invalidField))
        };
        using var rejectedCreate = await client.PostAsJsonAsync("/api/programs", invalid);
        using var rejectedEdit = await client.PutAsJsonAsync($"/api/programs/{original.Id}", invalid);
        Assert.Equal(HttpStatusCode.BadRequest, rejectedCreate.StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, rejectedEdit.StatusCode);

        var programs = await client.GetFromJsonAsync<List<ProgramSummaryResponse>>("/api/programs");
        Assert.NotNull(programs);
        Assert.Equal(original.Id, Assert.Single(programs).Id);
        var persisted = await client.GetFromJsonAsync<ProgramDetailResponse>($"/api/programs/{original.Id}");
        Assert.NotNull(persisted);
        Assert.Equal(original.CurrentVersionId, persisted.CurrentVersionId);
        Assert.Equal(original.Name, persisted.Name);
        Assert.Single(persisted.Versions);
        Assert.Equal(original.CurrentVersion.Exercises.ToArray(), persisted.CurrentVersion.Exercises.ToArray());
    }

    [Fact]
    public async Task CatalogueAndTemplates_ReturnSeededExercisesAndThreeTemplates()
    {
        var uid = $"cat-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);

        var exercises = await client.GetFromJsonAsync<List<ExerciseDto>>("/api/exercises");
        Assert.NotNull(exercises);
        Assert.True(exercises.Count >= 20);

        var legExercises = await client.GetFromJsonAsync<List<ExerciseDto>>("/api/exercises?muscleGroup=Legs");
        Assert.NotNull(legExercises);
        Assert.NotEmpty(legExercises);
        Assert.All(legExercises, ex => Assert.Equal("Legs", ex.PrimaryMuscleGroup));

        var templates = await client.GetFromJsonAsync<List<ProgramTemplateDto>>("/api/program-templates");
        Assert.NotNull(templates);
        Assert.True(templates.Count >= 3);
        Assert.All(templates, t => Assert.NotEmpty(t.Exercises));
    }

    [Fact]
    public async Task ProgramCrud_CreatesImmutableVersionSnapshotsOnEdit_AndPreservesPriorVersions()
    {
        var uid = $"prog-owner-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);

        // 1. Create program from predefined template (version 1)
        var createResponse = await client.PostAsJsonAsync(
            "/api/programs",
            new UpsertProgramRequest(
                Name: "My Foundation Program",
                Description: "Initial 3-day routine",
                TemplateId: "full-body-foundation",
                Exercises: null));
        Assert.Equal(HttpStatusCode.Created, createResponse.StatusCode);

        var createdProgram = await createResponse.Content.ReadFromJsonAsync<ProgramDetailResponse>();
        Assert.NotNull(createdProgram);
        Assert.Equal(1, createdProgram.CurrentVersionNumber);
        Assert.Equal("full-body-foundation", createdProgram.SourceTemplateId);
        var v1VersionId = createdProgram.CurrentVersionId;
        var v1ExerciseCount = createdProgram.CurrentVersion.Exercises.Count;
        Assert.Equal(4, v1ExerciseCount);

        // 2. Edit program (creates immutable version 2)
        var editResponse = await client.PutAsJsonAsync(
            $"/api/programs/{createdProgram.Id}",
            new UpsertProgramRequest(
                Name: "My Foundation Program v2",
                Description: "Updated strength focus",
                TemplateId: null,
                Exercises:
                [
                    new ProgramExerciseInput("barbell-back-squat", TargetSets: 5, TargetReps: 5, TargetLoadKg: 90m, RestSeconds: 180),
                    new ProgramExerciseInput("overhead-barbell-press", TargetSets: 4, TargetReps: 6, TargetLoadKg: 45m, RestSeconds: 120)
                ]));
        Assert.Equal(HttpStatusCode.OK, editResponse.StatusCode);

        var updatedProgram = await editResponse.Content.ReadFromJsonAsync<ProgramDetailResponse>();
        Assert.NotNull(updatedProgram);
        Assert.Equal(2, updatedProgram.CurrentVersionNumber);
        Assert.NotEqual(v1VersionId, updatedProgram.CurrentVersionId);
        Assert.Equal(2, updatedProgram.Versions.Count);
        Assert.Equal(2, updatedProgram.CurrentVersion.Exercises.Count);
        Assert.Equal(90m, updatedProgram.CurrentVersion.Exercises[0].TargetLoadKg);

        // 3. Verify prior version v1 remains immutable and intact when referenced by number or ID
        var v1ByNumber = await client.GetFromJsonAsync<ProgramVersionResponse>(
            $"/api/programs/{createdProgram.Id}/versions/1");
        Assert.NotNull(v1ByNumber);
        Assert.Equal(v1VersionId, v1ByNumber.VersionId);
        Assert.Equal(1, v1ByNumber.VersionNumber);
        Assert.Equal("My Foundation Program", v1ByNumber.Name);
        Assert.Equal(4, v1ByNumber.Exercises.Count);
        Assert.Equal(40m, v1ByNumber.Exercises[0].TargetLoadKg);

        var v1ById = await client.GetFromJsonAsync<ProgramVersionResponse>(
            $"/api/program-versions/{v1VersionId}");
        Assert.NotNull(v1ById);
        Assert.Equal(1, v1ById.VersionNumber);
        Assert.Equal(4, v1ById.Exercises.Count);

        // 4. Archive program and verify v1 snapshot still resolves for historical workout references
        var deleteResponse = await client.DeleteAsync($"/api/programs/{createdProgram.Id}");
        Assert.Equal(HttpStatusCode.NoContent, deleteResponse.StatusCode);

        var activeList = await client.GetFromJsonAsync<List<ProgramSummaryResponse>>("/api/programs");
        Assert.NotNull(activeList);
        Assert.DoesNotContain(activeList, p => p.Id == createdProgram.Id);

        var v1AfterArchive = await client.GetFromJsonAsync<ProgramVersionResponse>(
            $"/api/program-versions/{v1VersionId}");
        Assert.NotNull(v1AfterArchive);
        Assert.Equal(v1VersionId, v1AfterArchive.VersionId);
    }

    [Fact]
    public async Task ProgramEndpoints_RejectInvalidSetsUnknownExercisesAndNonOwnerAccess()
    {
        var ownerUid = $"owner-prog-{Guid.NewGuid():N}";
        var otherUid = $"other-prog-{Guid.NewGuid():N}";
        using var ownerClient = factory.CreateAuthenticatedClient(ownerUid);
        using var otherClient = factory.CreateAuthenticatedClient(otherUid);

        var invalidExerciseResponse = await ownerClient.PostAsJsonAsync(
            "/api/programs",
            new UpsertProgramRequest(
                Name: "Invalid Exercise Program",
                Description: null,
                TemplateId: null,
                Exercises: [new ProgramExerciseInput("non-existent-exercise", 3, 10, 40m, 90)]));
        Assert.Equal(HttpStatusCode.BadRequest, invalidExerciseResponse.StatusCode);

        var invalidSetsResponse = await ownerClient.PostAsJsonAsync(
            "/api/programs",
            new UpsertProgramRequest(
                Name: "Zero Sets Program",
                Description: null,
                TemplateId: null,
                Exercises: [new ProgramExerciseInput("barbell-back-squat", 0, 10, 40m, 90)]));
        Assert.Equal(HttpStatusCode.BadRequest, invalidSetsResponse.StatusCode);

        var validCreate = await ownerClient.PostAsJsonAsync(
            "/api/programs",
            new UpsertProgramRequest(
                Name: "Owner Private Program",
                Description: null,
                TemplateId: "upper-lower-strength",
                Exercises: null));
        var created = await validCreate.Content.ReadFromJsonAsync<ProgramDetailResponse>();
        Assert.NotNull(created);

        var otherPrograms = await otherClient.GetFromJsonAsync<List<ProgramSummaryResponse>>("/api/programs");
        Assert.NotNull(otherPrograms);
        Assert.Empty(otherPrograms);

        // Non-owner requests must return 403 Forbidden
        var otherGet = await otherClient.GetAsync($"/api/programs/{created.Id}");
        var otherGetVersion = await otherClient.GetAsync($"/api/program-versions/{created.CurrentVersionId}");
        var otherGetVersionByNumber = await otherClient.GetAsync($"/api/programs/{created.Id}/versions/1");
        var otherUpdate = await otherClient.PutAsJsonAsync(
            $"/api/programs/{created.Id}",
            new UpsertProgramRequest(
                Name: "Hijacked",
                Description: null,
                TemplateId: null,
                Exercises: [new ProgramExerciseInput("push-up", 3, 15, null, 60)]));
        var otherDelete = await otherClient.DeleteAsync($"/api/programs/{created.Id}");

        Assert.Equal(HttpStatusCode.Forbidden, otherGet.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, otherGetVersion.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, otherGetVersionByNumber.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, otherUpdate.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, otherDelete.StatusCode);

        var unchanged = await ownerClient.GetFromJsonAsync<ProgramDetailResponse>($"/api/programs/{created.Id}");
        Assert.NotNull(unchanged);
        Assert.Equal(created.Name, unchanged.Name);
        Assert.Equal(created.CurrentVersionId, unchanged.CurrentVersionId);
        Assert.Single(unchanged.Versions);
    }

    [Fact]
    public async Task AiWorkoutDraftPreviewEndpoint_ReturnsUnpersistedValidatedProposal()
    {
        var uid = $"ai-ep-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);

        var metadata = await client.GetFromJsonAsync<GymTracker.Api.Ai.AiProviderMetadata>("/api/ai/provider");
        Assert.NotNull(metadata);
        Assert.Equal("GoogleGemini", metadata.Provider);
        Assert.Equal("gemini-2.5-flash", metadata.ModelId);

        var response = await client.PostAsJsonAsync(
            "/api/ai/workout-draft-preview",
            new AiWorkoutDraftPreviewRequest("I did three sets of ten squats at 40 kg"));
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var preview = await response.Content.ReadFromJsonAsync<AiWorkoutDraftPreviewResponse>();
        Assert.NotNull(preview);
        Assert.True(preview.RequiresUserConfirmation);
        Assert.False(preview.Persisted);
        Assert.Equal("I did three sets of ten squats at 40 kg", preview.OriginalText);
        Assert.Single(preview.Proposal.Sets);
    }
}
