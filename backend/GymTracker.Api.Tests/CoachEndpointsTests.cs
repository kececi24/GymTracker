using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using GymTracker.Api.Ai;
using GymTracker.Api.Endpoints;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class CoachEndpointsTests(PostgresApiFactory factory)
{
    private const string ConversationsPath = "/api/coach/conversations";
    private const string ValidReply = """{"text":"Try a short warm-up."}""";
    private const string PngImage = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jHioAAAAASUVORK5CYII=";

    [Fact]
    public async Task TextMessages_PersistBothTurnsInOrderAcrossSends()
    {
        var clock = new TestClock();
        using var app = WithStub((_, _) => Task.FromResult(ValidReply), clock);
        using var client = NewClient(app);
        var conversation = await CreateConversationAsync(client);

        var first = await SendSuccessfullyAsync(client, conversation, new CoachSendRequest("How should I warm up?"));
        clock.UtcNow = clock.UtcNow.AddSeconds(1);
        var second = await SendSuccessfullyAsync(client, conversation, new CoachSendRequest("What should I train next?"));

        var messages = await ReadMessagesAsync(client, conversation);
        Assert.Equal(new[] { "user", "assistant", "user", "assistant" }, messages.Select(message => message.Role));
        Assert.Equal(new[] { "How should I warm up?", first.Text, "What should I train next?", second.Text },
            messages.Select(message => message.Text));
        Assert.Equal("Try a short warm-up.", first.Text);
        Assert.Null(first.Program);
        Assert.All(messages, message => Assert.Null(message.Program));
        Assert.Equal(4, messages.Select(message => message.Id).Distinct().Count());
        Assert.Equal(first.AssistantMessageId, messages[1].Id);
        Assert.Equal(second.AssistantMessageId, messages[3].Id);
        Assert.Equal(first.CreatedAtUtc, messages[0].CreatedAtUtc);
        Assert.True(messages[0].CreatedAtUtc < messages[1].CreatedAtUtc);
        Assert.Equal(second.CreatedAtUtc, messages[2].CreatedAtUtc);
        Assert.True(messages[2].CreatedAtUtc < messages[3].CreatedAtUtc);
    }

    [Fact]
    public async Task ProposedRoutine_RoundTripsOnAssistantOnly_UntilExplicitProgramSave()
    {
        const string routine = """
            {"text":"Do two sets of eight push-ups.","program":{"name":"Short session","exercises":[
            {"exerciseId":"push-up","targetSets":2,"targetReps":8,"restSeconds":75}]}}
            """;
        using var app = WithStub((_, _) => Task.FromResult(routine));
        using var owner = NewClient(app);
        using var other = NewClient(app);
        var conversation = await CreateConversationAsync(owner);
        await CreateConversationAsync(other);
        var reply = await SendSuccessfullyAsync(owner, conversation, new CoachSendRequest("Plan a short session"));

        var messages = await ReadMessagesAsync(owner, conversation);
        Assert.Null(messages[0].Program);
        Assert.NotNull(reply.Program);
        var stored = messages[1].Program;
        Assert.NotNull(stored);
        Assert.Equal(reply.Program.Name, stored.Name);
        Assert.Equal(Assert.Single(reply.Program.Exercises), Assert.Single(stored.Exercises));
        Assert.Equal(75, stored.Exercises[0].RestSeconds);
        using var stranger = await other.GetAsync(conversation);
        Assert.Equal(HttpStatusCode.NotFound, stranger.StatusCode);
        Assert.Empty((await owner.GetFromJsonAsync<object[]>("/api/programs"))!);

        using var save = await owner.PostAsJsonAsync("/api/programs", stored with { Name = "Edited session" });
        Assert.Equal(HttpStatusCode.Created, save.StatusCode);
        Assert.Single((await owner.GetFromJsonAsync<object[]>("/api/programs"))!);
    }

    [Theory]
    [InlineData("program_creation", true, true)]
    [InlineData("program_creation", false, false)]
    [InlineData("nutrition", true, false)]
    public async Task AttachedRoutine_RequiresProgramPurposeAndGrantedPermission(
        string purpose, bool granted, bool accepted)
    {
        const string routine = """
            {"text":"Try push-ups.","program":{"name":"Short session","exercises":[
            {"exerciseId":"push-up","targetSets":2,"targetReps":8}]}}
            """;
        using var app = WithStub((_, _) => Task.FromResult(routine));
        using var client = NewClient(app);
        using var session = await client.PostAsync("/api/auth/session", null);
        session.EnsureSuccessStatusCode();
        using var chat = await client.PostAsJsonAsync(ConversationsPath, new { purpose });
        chat.EnsureSuccessStatusCode();
        var conversation = chat.Headers.Location!.OriginalString;
        using var permission = await client.PutAsJsonAsync($"/api/coach/permissions/{purpose}", new { granted });
        permission.EnsureSuccessStatusCode();
        using var reply = await client.PostAsJsonAsync($"{conversation}/messages", new CoachSendRequest("Suggest a session"));

        Assert.Equal(accepted ? HttpStatusCode.OK : HttpStatusCode.UnprocessableEntity, reply.StatusCode);
        var messages = await ReadMessagesAsync(client, conversation);
        if (accepted)
            Assert.Equal("Short session", messages.Last().Program?.Name);
        else
            Assert.Empty(messages);
        Assert.Empty((await client.GetFromJsonAsync<object[]>("/api/programs"))!);
    }

    [Fact]
    public async Task ImageOnlyMessage_PersistsAttachmentOnTheUserTurn()
    {
        AiStructuredRequest? providerRequest = null;
        using var app = WithStub((request, _) =>
        {
            providerRequest = request;
            return Task.FromResult(ValidReply);
        });
        using var client = NewClient(app);
        var conversation = await CreateConversationAsync(client);

        var reply = await SendSuccessfullyAsync(client, conversation, new CoachSendRequest(null, PngImage));

        Assert.NotNull(providerRequest);
        Assert.Equal(PngImage, providerRequest.ImageData);
        Assert.Equal("image/png", providerRequest.ImageMimeType);
        Assert.Collection(await ReadMessagesAsync(client, conversation),
            user =>
            {
                Assert.Equal("user", user.Role);
                Assert.Empty(user.Text);
                Assert.Equal(PngImage, user.ImageData);
                Assert.Equal("image/png", user.ImageMimeType);
            },
            assistant =>
            {
                Assert.Equal("assistant", assistant.Role);
                Assert.Equal(reply.Text, assistant.Text);
                Assert.Null(assistant.ImageData);
                Assert.Null(assistant.ImageMimeType);
            });
    }

    [Theory]
    [InlineData("{invalid json}", "MalformedOutput")]
    [InlineData("""{"text":" "}""", "SchemaValidationFailed")]
    [InlineData("""{"text":"Plan","program":{"name":"Bad","exercises":[{"exerciseId":"push-up","targetSets":0,"targetReps":8}]}}""", "SchemaValidationFailed")]
    [InlineData("""{"text":"Plan","program":{"name":"Bad","exercises":[{"exerciseId":"barbell-back-squat","targetSets":3,"targetReps":8}]}}""", "SchemaValidationFailed")]
    public async Task MalformedOrInvalidReply_PreservesConversationHistory(string invalidReply, string reason)
    {
        var providerReply = ValidReply;
        using var app = WithStub((_, _) => Task.FromResult(providerReply));
        using var client = NewClient(app);
        var conversation = await CreateConversationAsync(client);
        await SendSuccessfullyAsync(client, conversation, new CoachSendRequest("First message"));
        var previousMessages = await ReadMessagesAsync(client, conversation);
        providerReply = invalidReply;

        using var response = await client.PostAsJsonAsync($"{conversation}/messages", new CoachSendRequest("Second message"));

        Assert.Equal(HttpStatusCode.UnprocessableEntity, response.StatusCode);
        var error = await response.Content.ReadFromJsonAsync<SendError>();
        Assert.Equal(reason, error?.Reason);
        Assert.Equal(previousMessages, await ReadMessagesAsync(client, conversation));
    }

    [Fact]
    public async Task CancelledGeneration_LeavesBothTurnsUnsaved()
    {
        var started = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        var stopped = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        using var app = WithStub(async (_, token) =>
        {
            started.SetResult();
            try
            {
                await Task.Delay(Timeout.InfiniteTimeSpan, token);
                return ValidReply;
            }
            finally
            {
                stopped.SetResult();
            }
        });
        using var client = NewClient(app);
        var conversation = await CreateConversationAsync(client);
        using var cancellation = new CancellationTokenSource(TimeSpan.FromSeconds(10));
        var send = client.PostAsJsonAsync($"{conversation}/messages", new CoachSendRequest("Cancel this"), cancellation.Token);

        await started.Task.WaitAsync(cancellation.Token);
        await cancellation.CancelAsync();

        await Assert.ThrowsAnyAsync<OperationCanceledException>(async () => { using var response = await send; });
        await stopped.Task.WaitAsync(TimeSpan.FromSeconds(10));
        Assert.Empty(await ReadMessagesAsync(client, conversation));
    }

    [Fact]
    public async Task InvalidAttachmentAndNonOwnerSend_DoNotInvokeTheProviderOrSaveMessages()
    {
        var providerCalls = 0;
        using var app = WithStub((_, _) =>
        {
            Interlocked.Increment(ref providerCalls);
            return Task.FromResult(ValidReply);
        });
        using var owner = NewClient(app);
        using var otherUser = NewClient(app);
        var conversation = await CreateConversationAsync(owner);

        using var invalidImage = await owner.PostAsJsonAsync($"{conversation}/messages", new CoachSendRequest(null, "not-base64"));
        using var strangerWrite = await otherUser.PostAsJsonAsync($"{conversation}/messages", new CoachSendRequest("Another user's chat"));

        Assert.Equal(HttpStatusCode.BadRequest, invalidImage.StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, strangerWrite.StatusCode);
        Assert.Equal(0, providerCalls);
        Assert.Empty(await ReadMessagesAsync(owner, conversation));
    }

    private WebApplicationFactory<Program> WithStub(
        Func<AiStructuredRequest, CancellationToken, Task<string>> handler, TimeProvider? clock = null)
    {
        var adapter = new StubAiProviderAdapter(Options.Create(new AiProviderOptions()), new AiBudgetTracker())
        {
            CustomHandler = handler
        };
        return factory.WithWebHostBuilder(builder => builder.ConfigureServices(services =>
        {
            services.AddSingleton<IAiProviderAdapter>(adapter);
            if (clock is not null)
            {
                services.AddSingleton<TimeProvider>(clock);
            }
        }));
    }

    private static HttpClient NewClient(WebApplicationFactory<Program> app)
    {
        var uid = $"coach-test-{Guid.NewGuid():N}";
        var client = app.CreateClient();
        var jwt = PostgresApiFactory.CreateFirebaseJwt(uid, $"{uid}@example.com");
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", jwt);
        return client;
    }

    private static async Task<string> CreateConversationAsync(HttpClient client)
    {
        using var session = await client.PostAsync("/api/auth/session", content: null);
        session.EnsureSuccessStatusCode();
        using var response = await client.PostAsync(ConversationsPath, content: null);
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        Assert.NotNull(response.Headers.Location);
        return response.Headers.Location.OriginalString;
    }

    private static async Task<SendReply> SendSuccessfullyAsync(HttpClient client, string conversation, CoachSendRequest request)
    {
        using var response = await client.PostAsJsonAsync($"{conversation}/messages", request);
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        var reply = await response.Content.ReadFromJsonAsync<SendReply>();
        Assert.NotNull(reply);
        return reply;
    }

    private static async Task<Message[]> ReadMessagesAsync(HttpClient client, string conversation)
    {
        var result = await client.GetFromJsonAsync<Conversation>(conversation);
        Assert.NotNull(result);
        return result.Messages;
    }

    private sealed class TestClock : TimeProvider
    {
        public DateTimeOffset UtcNow { get; set; } = DateTimeOffset.FromUnixTimeSeconds(DateTimeOffset.UtcNow.ToUnixTimeSeconds());

        public override DateTimeOffset GetUtcNow() => UtcNow;
    }

    private sealed record Conversation(Message[] Messages);
    private sealed record Message(Guid Id, string Role, string Text, DateTimeOffset CreatedAtUtc, string? ImageData, string? ImageMimeType, ProgramProposal? Program);
    private sealed record SendReply(string Text, DateTimeOffset CreatedAtUtc, ProgramProposal? Program, Guid AssistantMessageId);
    private sealed record SendError(string Reason);
}
