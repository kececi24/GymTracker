using System.Data.Common;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using GymTracker.Api.Endpoints;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Internal;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class ProgramTemplateCacheTests(PostgresApiFactory factory)
{
    private const string ListPath = "/api/program-templates";
    private const string SeedDetailPath = ListPath + "/full-body-foundation";

    [Fact]
    public async Task ListAndDetailShareOneColdQueryAcrossConcurrentRequestsAndUsers()
    {
        var queries = new TemplateQueryCounter();
        using var app = CreateApp(queries);
        using var firstUser = CreateAuthenticatedClient(app);
        using var secondUser = CreateAuthenticatedClient(app);

        var results = await Task.WhenAll(
            firstUser.GetStringAsync(ListPath),
            secondUser.GetStringAsync(SeedDetailPath));

        Assert.Equal(1, queries.Count);
        using var list = JsonDocument.Parse(results[0]);
        var templates = list.RootElement.EnumerateArray().ToArray();
        Assert.Equal(
            ["full-body-foundation", "push-pull-legs-hypertrophy", "upper-lower-strength"],
            templates.Select(template => template.GetProperty("id").GetString()));
        Assert.Equal(templates[0].GetRawText(), results[1]);

        Assert.Equal(results[0], await secondUser.GetStringAsync(ListPath));
        Assert.Equal(results[1], await firstUser.GetStringAsync(ListPath + "/%20full-body-foundation%20"));
        Assert.Equal(1, queries.Count);
    }

    [Fact]
    public async Task AbsoluteExpiryReloadsDatabaseChangesAndExcludesCustomExercises()
    {
        var queries = new TemplateQueryCounter();
        var clock = new CacheClock();
        using var app = CreateApp(queries, clock);
        var uid = $"template-cache-{Guid.NewGuid():N}";
        var owner = new UserAccount { FirebaseUid = uid };
        var exercise = new Exercise
        {
            Id = uid,
            Name = "Private example",
            PrimaryMuscleGroup = "Core",
            Category = "Bodyweight",
            DefaultEquipment = "None",
            Description = "A custom exercise.",
            OwnerUid = uid
        };
        var template = new ProgramTemplate
        {
            Id = uid,
            Name = "Before refresh",
            Description = "A cache refresh fixture.",
            RecommendedExperienceLevel = "Beginner",
            Exercises =
            [
                new()
                {
                    TemplateId = uid, ExerciseId = "push-up", DisplayOrder = 1, TargetSets = 3, TargetReps = 8
                },
                new()
                {
                    TemplateId = uid, ExerciseId = uid, DisplayOrder = 2, TargetSets = 3, TargetReps = 8
                }
            ]
        };

        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        db.AddRange(owner, exercise, template);
        await db.SaveChangesAsync();

        try
        {
            using var client = CreateAuthenticatedClient(app);
            var path = $"{ListPath}/{uid}";
            var initial = await client.GetFromJsonAsync<ProgramTemplateDto>(path);
            Assert.NotNull(initial);
            Assert.Equal("Before refresh", initial.Name);
            Assert.Equal("push-up", Assert.Single(initial.Exercises).ExerciseId);
            Assert.Equal(1, queries.Count);

            template.Name = "After refresh";
            await db.SaveChangesAsync();

            clock.UtcNow = clock.UtcNow.AddSeconds(4);
            var warm = await client.GetFromJsonAsync<ProgramTemplateDto>(path);
            Assert.Equal("Before refresh", warm?.Name);
            Assert.Equal(1, queries.Count);

            clock.UtcNow = clock.UtcNow.AddSeconds(2);
            var refreshed = await client.GetFromJsonAsync<List<ProgramTemplateDto>>(ListPath);
            Assert.NotNull(refreshed);
            var refreshedTemplate = Assert.Single(refreshed, item => item.Id == uid);
            Assert.Equal("After refresh", refreshedTemplate.Name);
            Assert.Equal("push-up", Assert.Single(refreshedTemplate.Exercises).ExerciseId);
            Assert.Equal(2, queries.Count);
        }
        finally
        {
            db.RemoveRange(template, exercise, owner);
            await db.SaveChangesAsync();
        }
    }

    [Fact]
    public async Task WarmSnapshotPreservesAuthorizationAndNotFoundResponses()
    {
        var queries = new TemplateQueryCounter();
        using var app = CreateApp(queries);
        using var authenticated = CreateAuthenticatedClient(app);
        using var anonymous = app.CreateClient();
        using var warmup = await authenticated.GetAsync(SeedDetailPath);
        Assert.Equal(HttpStatusCode.OK, warmup.StatusCode);
        Assert.Equal(1, queries.Count);

        foreach (var path in new[] { ListPath, SeedDetailPath })
        {
            using var response = await anonymous.GetAsync(path);
            Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
        }

        foreach (var id in new[] { "unknown-template", "FULL-BODY-FOUNDATION", "%20", new string('x', 65) })
        {
            using var response = await authenticated.GetAsync($"{ListPath}/{id}");
            Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
            var error = await response.Content.ReadFromJsonAsync<ApiErrorResponse>();
            Assert.Equal("Program template not found.", error?.Error);
        }

        Assert.Equal(1, queries.Count);
    }

    private WebApplicationFactory<Program> CreateApp(TemplateQueryCounter queries, CacheClock? clock = null) =>
        factory.WithWebHostBuilder(builder => builder.ConfigureServices(services =>
        {
            services.AddDbContext<GymTrackerDbContext>(options => options.AddInterceptors(queries));
            if (clock is not null)
            {
                services.Configure<ProgramTemplateCacheOptions>(options => options.TtlSeconds = 5);
                services.Configure<MemoryCacheOptions>(options => options.Clock = clock);
            }
        }));

    private static HttpClient CreateAuthenticatedClient(WebApplicationFactory<Program> app)
    {
        var client = app.CreateClient();
        var uid = $"cache-reader-{Guid.NewGuid():N}";
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue(
            "Bearer", PostgresApiFactory.CreateFirebaseJwt(uid, $"{uid}@example.com"));
        return client;
    }

    private sealed class CacheClock : ISystemClock
    {
        public DateTimeOffset UtcNow { get; set; } = DateTimeOffset.UtcNow;
    }

    private sealed class TemplateQueryCounter : DbCommandInterceptor
    {
        private int count;
        public int Count => Volatile.Read(ref count);

        public override ValueTask<InterceptionResult<DbDataReader>> ReaderExecutingAsync(
            DbCommand command,
            CommandEventData eventData,
            InterceptionResult<DbDataReader> result,
            CancellationToken cancellationToken = default)
        {
            if (command.CommandText.Contains("FROM program_templates ", StringComparison.Ordinal))
            {
                Interlocked.Increment(ref count);
            }

            return base.ReaderExecutingAsync(command, eventData, result, cancellationToken);
        }
    }
}
