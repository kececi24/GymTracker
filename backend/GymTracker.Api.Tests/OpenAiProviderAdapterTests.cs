using System.Net;
using System.Text.Json;
using GymTracker.Api.Ai;
using GymTracker.Api.Endpoints;
using Microsoft.Extensions.Options;
using Xunit;

namespace GymTracker.Api.Tests;

public sealed class OpenAiProviderAdapterTests
{
    private static readonly AiStructuredRequest Request = new("CoachReply", "tester", "Server instructions", "Synthetic message");

    [Theory]
    [InlineData(null)]
    [InlineData("image/jpeg")]
    [InlineData("image/png")]
    public async Task SendsResponsesContractAndValidatesStructuredProgram(string? mimeType)
    {
        const string raw = """{"text":"Try push-ups.","program":{"name":"Upper body","description":null,"exercises":[{"exerciseId":"push-up","targetSets":3,"targetReps":8,"targetLoadKg":null,"restSeconds":60}]}}""";
        using var client = new HttpClient(new AiTestHandler(async (message, token) =>
        {
            Assert.Equal(HttpMethod.Post, message.Method);
            Assert.Equal("https://example.test/openai/responses", message.RequestUri!.AbsoluteUri);
            Assert.Equal("Bearer", message.Headers.Authorization?.Scheme);
            Assert.Equal("fixture-openai", message.Headers.Authorization?.Parameter);
            Assert.False(message.Headers.Contains("x-goog-api-key"));
            var payload = await AiTestHandler.ReadRequestAsync(message, token);
            Assert.Equal("integration-test-model", payload.GetProperty("model").GetString());
            Assert.Equal(Request.SystemInstruction, payload.GetProperty("instructions").GetString());
            Assert.False(payload.GetProperty("store").GetBoolean());
            Assert.Equal(1024, payload.GetProperty("max_output_tokens").GetInt32());
            var format = payload.GetProperty("text").GetProperty("format");
            Assert.Equal("json_schema", format.GetProperty("type").GetString());
            Assert.True(format.GetProperty("strict").GetBoolean());
            var schema = format.GetProperty("schema");
            Assert.False(schema.GetProperty("additionalProperties").GetBoolean());
            Assert.Contains(schema.GetProperty("required").EnumerateArray(), item => item.GetString() == "program");
            var input = payload.GetProperty("input")[0].GetProperty("content");
            Assert.Equal(mimeType is null ? 1 : 2, input.GetArrayLength());
            Assert.Equal("input_text", input[0].GetProperty("type").GetString());
            Assert.Equal(Request.UserPrompt, input[0].GetProperty("text").GetString());
            if (mimeType is not null)
            {
                Assert.Equal("input_image", input[1].GetProperty("type").GetString());
                Assert.Equal($"data:{mimeType};base64,dGVzdA==", input[1].GetProperty("image_url").GetString());
            }
            return AiTestHandler.OpenAiReply(raw);
        }));
        var budget = new AiBudgetTracker();
        var adapter = new OpenAiProviderAdapter(client, Options.Create(Settings()), budget);

        var result = await adapter.GenerateStructuredAsync<CoachReply>(
            Request with { ImageData = mimeType is null ? null : "dGVzdA==", ImageMimeType = mimeType },
            reply => reply.Program?.Exercises.Single().ExerciseId == "push-up" ? null : "Unknown exercise.");

        Assert.True(result.IsSuccess, result.ErrorMessage);
        Assert.Equal(60, result.Proposal!.Program!.Exercises.Single().RestSeconds);
        Assert.Equal("OpenAI", result.Provider);
        Assert.False(adapter.GetMetadata().ZeroDataRetention);
        Assert.Equal(mimeType is null ? 0.015m : 0.025m, budget.GetUsage().EstimatedSpendUsd);
    }

    [Theory]
    [InlineData("""{"status":"incomplete"}""", AiFailureReason.IncompleteOutput)]
    [InlineData("""{"status":"completed","output":[]}""", AiFailureReason.MalformedOutput)]
    [InlineData("""{"status":"failed"}""", AiFailureReason.ProviderUnavailable)]
    [InlineData("""{"status":"completed","output":[{"type":"message","role":"assistant","content":[{"type":"refusal","refusal":"private reason"}]}]}""", AiFailureReason.Refused)]
    [InlineData("""{"status":"completed","output":[{"type":"message","role":"assistant","content":[{"type":"output_text","text":"invalid JSON"}]}]}""", AiFailureReason.MalformedOutput)]
    [InlineData("bad envelope", AiFailureReason.MalformedOutput)]
    public async Task MapsResponseFailuresWithoutEchoingProviderContent(string envelope, AiFailureReason expected)
    {
        using var client = new HttpClient(new AiTestHandler((_, _) => Task.FromResult(
            new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent(envelope) })));
        var result = await new OpenAiProviderAdapter(client, Options.Create(Settings()), new AiBudgetTracker())
            .GenerateStructuredAsync<CoachReply>(Request);
        Assert.Equal(expected, result.FailureReason);
        Assert.Null(result.Proposal);
        Assert.True(result.ManualFallbackAvailable);
        Assert.DoesNotContain("private reason", result.ErrorMessage);
    }

    [Theory]
    [InlineData(HttpStatusCode.TooManyRequests, AiFailureReason.QuotaExhausted)]
    [InlineData(HttpStatusCode.BadGateway, AiFailureReason.ProviderUnavailable)]
    public async Task MapsHttpErrors(HttpStatusCode status, AiFailureReason expected)
    {
        using var client = new HttpClient(new AiTestHandler((_, _) => Task.FromResult(new HttpResponseMessage(status))));
        var result = await new OpenAiProviderAdapter(client, Options.Create(Settings()), new AiBudgetTracker())
            .GenerateStructuredAsync<CoachReply>(Request);
        Assert.Equal(expected, result.FailureReason);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task DistinguishesTimeoutFromCallerCancellation(bool callerCancels)
    {
        var started = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        using var client = new HttpClient(new AiTestHandler(async (_, token) =>
        {
            started.TrySetResult();
            await Task.Delay(Timeout.InfiniteTimeSpan, token);
            throw new InvalidOperationException();
        }));
        using var cancellation = new CancellationTokenSource();
        var options = Settings();
        options.TimeoutSeconds = callerCancels ? 10 : 1;
        var call = new OpenAiProviderAdapter(client, Options.Create(options), new AiBudgetTracker())
            .GenerateStructuredAsync<CoachReply>(Request, cancellationToken: cancellation.Token);
        await started.Task.WaitAsync(TimeSpan.FromSeconds(5));
        if (callerCancels) await cancellation.CancelAsync();
        Assert.Equal(callerCancels ? AiFailureReason.Cancelled : AiFailureReason.Timeout, (await call).FailureReason);
    }

    [Fact]
    public async Task MissingKeyAndImageBudgetDoNotSendOrReserveRequests()
    {
        var options = Settings();
        var budget = new AiBudgetTracker();
        var calls = 0;
        using var client = new HttpClient(new AiTestHandler((_, _) =>
        {
            calls++;
            return Task.FromResult(AiTestHandler.OpenAiReply("""{"text":"Ready.","program":null}"""));
        }));
        options.OpenAI.ApiKey = null;
        options.ApiKey = "legacy-gemini-only";
        var missing = new OpenAiProviderAdapter(client, Options.Create(options), budget);
        Assert.False(missing.IsConfigured);
        Assert.Equal(AiFailureReason.ProviderUnavailable, (await missing.GenerateStructuredAsync<CoachReply>(Request)).FailureReason);
        options.OpenAI.ApiKey = "fixture-openai";
        options.OpenAI.BudgetCapUsd = 0.02m;
        var limited = new OpenAiProviderAdapter(client, Options.Create(options), budget);
        Assert.Equal(AiFailureReason.QuotaExhausted, (await limited.GenerateStructuredAsync<CoachReply>(
            Request with { ImageData = "dGVzdA==", ImageMimeType = "image/png" })).FailureReason);
        Assert.Equal(0, calls);
        Assert.Equal((0, 0m), budget.GetUsage());
        Assert.True((await limited.GenerateStructuredAsync<CoachReply>(Request)).IsSuccess);
        Assert.Equal(AiFailureReason.QuotaExhausted, (await limited.GenerateStructuredAsync<CoachReply>(Request)).FailureReason);
        Assert.Equal(1, calls);
    }

    private static AiProviderOptions Settings() => new()
    {
        Provider = "Gemini",
        OpenAI =
        {
            ApiKey = "fixture-openai",
            Endpoint = "https://example.test/openai/responses",
            ModelId = "integration-test-model"
        }
    };
}

internal sealed class AiTestHandler(Func<HttpRequestMessage, CancellationToken, Task<HttpResponseMessage>> respond)
    : HttpMessageHandler
{
    protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken) =>
        respond(request, cancellationToken);

    internal static async Task<JsonElement> ReadRequestAsync(HttpRequestMessage message, CancellationToken token)
    {
        using var payload = JsonDocument.Parse(await message.Content!.ReadAsStringAsync(token));
        return payload.RootElement.Clone();
    }

    internal static HttpResponseMessage OpenAiReply(string raw) => new(HttpStatusCode.OK)
    {
        Content = new StringContent(JsonSerializer.Serialize(new
        {
            status = "completed",
            output = new object[]
            {
                new { type = "reasoning" },
                new { type = "message", role = "assistant", status = "completed",
                    content = new[] { new { type = "output_text", text = raw } } }
            }
        }))
    };

    internal static HttpResponseMessage GeminiReply(string raw) => new(HttpStatusCode.OK)
    {
        Content = new StringContent(JsonSerializer.Serialize(new
        {
            candidates = new[] { new { content = new { parts = new[] { new { text = raw } } } } }
        }))
    };
}
