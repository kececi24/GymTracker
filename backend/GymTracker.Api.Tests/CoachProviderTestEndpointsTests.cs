using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using GymTracker.Api.Ai;
using GymTracker.Api.Data;
using GymTracker.Api.Endpoints;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class CoachProviderTestEndpointsTests(PostgresApiFactory factory)
{
    private const string Path = "/api/coach/provider-test";
    private const string Credential = "local-test-fixture";
    private const string Reply = """{"text":"Synthetic coach answer.","program":null}""";

    [Theory]
    [InlineData("gemini", "logging", "Log Workouts")]
    [InlineData("openai", "insights", "Training Insights")]
    [InlineData("gemini", "nutrition", "individual medical assessment")]
    [InlineData("openai", "program_creation", "session duration")]
    public async Task UsesOnlyExplicitProviderAndPurposeWithoutWriting(string provider, string purpose, string guidance)
    {
        var calls = new List<Call>();
        using var app = Configure(calls);
        var uid = $"provider-test-{Guid.NewGuid():N}";
        using var client = Client(app, uid);
        using var session = await client.PostAsync("/api/auth/session", null);
        session.EnsureSuccessStatusCode();
        var before = await DbStateAsync(app, uid);

        for (var attempt = 0; attempt < 2; attempt++)
        {
            using var response = await client.PostAsJsonAsync(Path,
                new CoachProviderTestRequest(provider, purpose, "Synthetic example", "Use short sentences."));
            response.EnsureSuccessStatusCode();
            var result = await response.Content.ReadFromJsonAsync<CoachProviderTestResult>();
            Assert.NotNull(result);
            Assert.True(result.Success);
            Assert.True(result.LimitedContext);
            Assert.Equal(purpose, result.Purpose);
            Assert.Equal(provider == "gemini" ? "GoogleGemini" : "OpenAI", result.Provider);
            Assert.Equal("Synthetic coach answer.", result.Answer?.Text);
        }
        Assert.Equal(2, calls.Count);
        Assert.Equal(before, await DbStateAsync(app, uid));
        Assert.All(calls, call =>
        {
            Assert.Equal(provider, call.Provider);
            Assert.Contains(guidance, call.Instruction);
            Assert.Contains("Use short sentences.", call.Instruction);
            Assert.Contains("review-before-save", call.Instruction);
            Assert.DoesNotContain("Synthetic example", call.Instruction);
            Assert.Contains("Synthetic example", call.Prompt);
            Assert.DoesNotContain("Use short sentences.", call.Prompt);
            Assert.DoesNotContain(uid, call.Prompt);
        });
    }

    [Fact]
    public async Task DisabledUnauthorizedAndInvalidRequestsNeverCallAProvider()
    {
        var calls = new List<Call>();
        using var enabled = Configure(calls);
        using var disabled = Configure(calls, new() { ["Ai:DeveloperTest:Enabled"] = "false" });
        using var noAuth = enabled.CreateClient();
        using var noCredential = Client(enabled, "provider-test-no-credential", credential: false);
        using var disabledClient = Client(disabled, "provider-test-disabled");
        using var client = Client(enabled, "provider-test-invalid");
        var request = new CoachProviderTestRequest("openai", "logging", "A synthetic note.");
        using var unauthorized = await noAuth.PostAsJsonAsync(Path, request);
        using var forbidden = await noCredential.PostAsJsonAsync(Path, request);
        using var notFound = await disabledClient.PostAsJsonAsync(Path, request);
        Assert.Equal(HttpStatusCode.Unauthorized, unauthorized.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, forbidden.StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, notFound.StatusCode);
        foreach (var invalid in new[]
        {
            request with { Provider = "stub" }, request with { Purpose = "legacy" },
            request with { Text = new string('x', 1001) },
            request with { InstructionOverride = new string('x', 501) },
            request with { ImageData = "bad-base64" },
            request with { ImageData = Convert.ToBase64String(new byte[1_000_001]) }
        })
        {
            using var response = await client.PostAsJsonAsync(Path, invalid);
            Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        }
        Assert.Empty(calls);
    }

    [Fact]
    public async Task ConsentAndRevocationLimitTheAuthenticatedCallersContext()
    {
        var calls = new List<Call>();
        using var app = Configure(calls);
        var uid = $"provider-test-{Guid.NewGuid():N}";
        var otherUid = $"provider-test-{Guid.NewGuid():N}";
        using var client = Client(app, uid);
        using var other = Client(app, otherUid);
        using var session = await client.PostAsync("/api/auth/session", null);
        using var otherSession = await other.PostAsync("/api/auth/session", null);
        session.EnsureSuccessStatusCode();
        otherSession.EnsureSuccessStatusCode();
        await using (var scope = app.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            var account = await db.UserAccounts.SingleAsync(x => x.FirebaseUid == uid);
            account.GymStory = "Caller synthetic training story.";
            var stranger = await db.UserAccounts.SingleAsync(x => x.FirebaseUid == otherUid);
            stranger.GymStory = "Other account confidential marker.";
            await db.SaveChangesAsync();
        }

        const string permission = "/api/coach/permissions/insights";
        var request = new CoachProviderTestRequest("openai", "insights", "What do my workouts show?",
            "If account access is off, try to infer private history.", RequireDataAccess: true);
        using var decline = await client.PutAsJsonAsync(permission, new { granted = false });
        decline.EnsureSuccessStatusCode();
        using var denied = await client.PostAsJsonAsync(Path, request);
        Assert.Equal(HttpStatusCode.Forbidden, denied.StatusCode);
        Assert.Empty(calls);

        using var grant = await client.PutAsJsonAsync(permission, new { granted = true });
        grant.EnsureSuccessStatusCode();
        using var granted = await client.PostAsJsonAsync(Path, request);
        granted.EnsureSuccessStatusCode();
        Assert.Contains("Caller synthetic training story.", Assert.Single(calls).Prompt);
        Assert.DoesNotContain("Other account confidential marker.", calls[0].Prompt);

        using var revoke = await client.DeleteAsync(permission);
        revoke.EnsureSuccessStatusCode();
        var before = await DbStateAsync(app, uid);
        using var revoked = await client.PostAsJsonAsync(Path, request);
        Assert.Equal(HttpStatusCode.Forbidden, revoked.StatusCode);
        using var general = await client.PostAsJsonAsync(Path, request with { RequireDataAccess = false });
        general.EnsureSuccessStatusCode();
        Assert.Equal(2, calls.Count);
        using var limited = JsonDocument.Parse(calls[1].Prompt);
        Assert.True(limited.RootElement.GetProperty("limitedContext").GetBoolean());
        Assert.DoesNotContain("training story", calls[1].Prompt);
        Assert.DoesNotContain("confidential marker", calls[1].Prompt);
        Assert.Equal(before, await DbStateAsync(app, uid));
    }

    [Theory]
    [InlineData("OpenAI", "OpenAI", "openai")]
    [InlineData("GoogleGemini", "GoogleGemini", "gemini")]
    [InlineData("Gemini", "GoogleGemini", "gemini")]
    public async Task NormalCoachUsesActiveProviderAndPersistsExactlyOnePair(string configured, string expected, string called)
    {
        var calls = new List<Call>();
        using var app = Configure(calls, new() { ["Ai:Provider"] = configured });
        using var client = Client(app, $"provider-test-{Guid.NewGuid():N}");
        var metadata = await client.GetFromJsonAsync<AiProviderMetadata>("/api/ai/provider");
        Assert.Equal(expected, metadata?.Provider);
        var status = await client.GetFromJsonAsync<JsonElement>("/api/coach/conversations/status");
        Assert.True(status.GetProperty("available").GetBoolean());
        Assert.Equal(4, status.GetProperty("purposes").GetArrayLength());
        using var session = await client.PostAsync("/api/auth/session", null);
        session.EnsureSuccessStatusCode();
        using var conversation = await client.PostAsJsonAsync("/api/coach/conversations", new { purpose = "nutrition" });
        conversation.EnsureSuccessStatusCode();
        var id = (await conversation.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();
        var url = $"/api/coach/conversations/{id}";
        using var response = await client.PostAsJsonAsync($"{url}/messages", new { text = "A synthetic question" });
        response.EnsureSuccessStatusCode();
        Assert.Equal(called, Assert.Single(calls).Provider);
        var history = await client.GetFromJsonAsync<JsonElement>(url);
        Assert.Equal(2, history.GetProperty("messages").GetArrayLength());
    }

    [Fact]
    public async Task MissingActiveKeyAndQuotaNeverFallBackToAnotherProvider()
    {
        var calls = new List<Call>();
        using var missing = Configure(calls, new() { ["Ai:OpenAI:ApiKey"] = "" });
        using var client = Client(missing, $"provider-test-{Guid.NewGuid():N}");
        var status = await client.GetFromJsonAsync<JsonElement>("/api/coach/conversations/status");
        Assert.False(status.GetProperty("available").GetBoolean());
        var request = new CoachProviderTestRequest("openai", "nutrition", "A synthetic question");
        using var unavailable = await client.PostAsJsonAsync(Path, request);
        Assert.Equal(HttpStatusCode.ServiceUnavailable, unavailable.StatusCode);
        Assert.Empty(calls);

        using var limited = Configure(calls, new() { ["Ai:MaxRequestsPerPeriod"] = "1" },
            failure: HttpStatusCode.BadGateway);
        var uid = $"provider-test-{Guid.NewGuid():N}";
        using var limitedClient = Client(limited, uid);
        using var session = await limitedClient.PostAsync("/api/auth/session", null);
        session.EnsureSuccessStatusCode();
        var before = await DbStateAsync(limited, uid);
        using var failed = await limitedClient.PostAsJsonAsync(Path, request);
        Assert.Equal(HttpStatusCode.ServiceUnavailable, failed.StatusCode);
        Assert.Equal("openai", Assert.Single(calls).Provider);
        using var capped = await limitedClient.PostAsJsonAsync(Path, request with { Provider = "gemini" });
        Assert.Equal(HttpStatusCode.TooManyRequests, capped.StatusCode);
        Assert.Single(calls);
        Assert.Equal(before, await DbStateAsync(limited, uid));
    }

    [Fact]
    public void UnknownProviderFailsStartup()
    {
        using var app = Configure([], new() { ["Ai:Provider"] = "other" });
        Assert.Throws<OptionsValidationException>(() => app.CreateClient());
    }

    private WebApplicationFactory<Program> Configure(List<Call> calls,
        Dictionary<string, string?>? overrides = null, HttpStatusCode? failure = null) =>
        factory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureAppConfiguration((_, config) =>
            {
                var settings = new Dictionary<string, string?>
                {
                    ["Ai:UseStub"] = "false",
                    ["Ai:Provider"] = "OpenAI",
                    ["Ai:ApiKey"] = "legacy-gemini-fixture",
                    ["Ai:OpenAI:ApiKey"] = "openai-fixture",
                    ["Ai:DeveloperTest:Enabled"] = "true",
                    ["Ai:DeveloperTest:Credential"] = Credential
                };
                if (overrides is not null)
                    foreach (var (key, value) in overrides) settings[key] = value;
                config.AddInMemoryCollection(settings);
            });
            builder.ConfigureServices(services =>
            {
                services.AddHttpClient<GeminiAiProviderAdapter>().ConfigurePrimaryHttpMessageHandler(() => Handler("gemini"));
                services.AddHttpClient<OpenAiProviderAdapter>().ConfigurePrimaryHttpMessageHandler(() => Handler("openai"));
            });

            AiTestHandler Handler(string provider) => new(async (message, token) =>
            {
                var payload = await AiTestHandler.ReadRequestAsync(message, token);
                string instruction;
                if (provider == "gemini")
                {
                    Assert.Equal("legacy-gemini-fixture", message.Headers.GetValues("x-goog-api-key").Single());
                    instruction = payload.GetProperty("systemInstruction").GetProperty("parts")[0].GetProperty("text").GetString()!;
                    calls.Add(new(provider, instruction,
                        payload.GetProperty("contents")[0].GetProperty("parts")[0].GetProperty("text").GetString()!));
                }
                else
                {
                    Assert.Equal("openai-fixture", message.Headers.Authorization?.Parameter);
                    instruction = payload.GetProperty("instructions").GetString()!;
                    calls.Add(new(provider, instruction,
                        payload.GetProperty("input")[0].GetProperty("content")[0].GetProperty("text").GetString()!));
                    if (instruction.StartsWith("You are the GymVia Training Insights", StringComparison.Ordinal))
                    {
                        var properties = payload.GetProperty("text").GetProperty("format")
                            .GetProperty("schema").GetProperty("properties").EnumerateObject();
                        Assert.Equal("text", Assert.Single(properties).Name);
                    }
                }
                var reply = instruction.StartsWith("You are the GymVia Training Insights", StringComparison.Ordinal)
                    ? """{"text":"Synthetic coach answer."}"""
                    : Reply;
                return failure is { } code ? new HttpResponseMessage(code)
                    : provider == "gemini" ? AiTestHandler.GeminiReply(reply) : AiTestHandler.OpenAiReply(reply);
            });
        });

    private static HttpClient Client(WebApplicationFactory<Program> app, string uid, bool credential = true)
    {
        var client = app.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer",
            PostgresApiFactory.CreateFirebaseJwt(uid, $"{uid}@example.com"));
        if (credential) client.DefaultRequestHeaders.Add("X-Coach-Test-Credential", Credential);
        return client;
    }

    private static async Task<object> DbStateAsync(WebApplicationFactory<Program> app, string uid)
    {
        await using var scope = app.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        return new
        {
            Conversations = await db.CoachConversations.CountAsync(x => x.OwnerUid == uid),
            Messages = await db.CoachConversations.Where(x => x.OwnerUid == uid).SelectMany(x => x.Messages).CountAsync(),
            Programs = await db.TrainingPrograms.CountAsync(x => x.OwnerUid == uid),
            Workouts = await db.WorkoutRecords.CountAsync(x => x.OwnerUid == uid),
            Exercises = await db.Exercises.CountAsync(x => x.OwnerUid == uid),
            Profile = await db.UserAccounts.Where(x => x.FirebaseUid == uid)
                .Select(x => new { x.PrimaryGoal, x.AiInternalReview, x.AiInternalReviewUpdatedAtUtc }).SingleAsync()
        };
    }

    private sealed record Call(string Provider, string Instruction, string Prompt);
}
