using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using GymTracker.Api.Endpoints;
using Microsoft.Extensions.Options;

namespace GymTracker.Api.Ai;

public sealed class OpenAiProviderAdapter(
    HttpClient httpClient, IOptions<AiProviderOptions> optionsAccessor, AiBudgetTracker budgetTracker)
    : IAiProviderAdapter
{
    private readonly AiProviderOptions _options = optionsAccessor.Value.For(AiBackend.OpenAI);

    public bool IsConfigured => !string.IsNullOrWhiteSpace(_options.ApiKey);

    public AiProviderMetadata GetMetadata() => AiStructuredOutputPipeline.BuildMetadata(_options, budgetTracker);

    public Task<AiAdapterResult<T>> GenerateStructuredAsync<T>(
        AiStructuredRequest request, Func<T, string?>? domainValidator = null,
        CancellationToken cancellationToken = default) where T : class =>
        AiStructuredOutputPipeline.ExecuteAsync(request, _options, budgetTracker,
            token => SendAsync<T>(request, token), domainValidator, cancellationToken, IsConfigured);

    private async Task<string> SendAsync<T>(AiStructuredRequest request, CancellationToken token)
    {
        var content = new List<object> { new { type = "input_text", text = request.UserPrompt } };
        if (request.ImageData is not null)
        {
            content.Add(new
            {
                type = "input_image",
                image_url = $"data:{request.ImageMimeType};base64,{request.ImageData}",
                detail = "low"
            });
        }

        using var message = new HttpRequestMessage(HttpMethod.Post, _options.Endpoint);
        message.Headers.Authorization = new AuthenticationHeaderValue("Bearer", _options.ApiKey);
        message.Content = JsonContent.Create(new
        {
            model = _options.ModelId,
            instructions = request.SystemInstruction,
            input = new[] { new { role = "user", content } },
            store = false,
            max_output_tokens = _options.MaxOutputTokens,
            text = new
            {
                format = new
                {
                    type = "json_schema",
                    name = typeof(T).Name,
                    strict = true,
                    schema = OpenAiSchemas.For<T>()
                }
            }
        });

        using var response = await httpClient.SendAsync(message, token);
        response.EnsureSuccessStatusCode();
        using var document = await JsonDocument.ParseAsync(
            await response.Content.ReadAsStreamAsync(token), cancellationToken: token);
        return ReadOutput(document.RootElement);
    }

    private static string ReadOutput(JsonElement root)
    {
        switch (GetString(root, "status"))
        {
            case "incomplete":
                throw new AiProviderOutputException(AiFailureReason.IncompleteOutput,
                    "The AI provider did not finish its response. Manual entry remains available.");
            case "failed":
            case "cancelled":
                throw new AiProviderOutputException(AiFailureReason.ProviderUnavailable,
                    "The AI provider could not complete the request. Manual entry remains available.");
            case "completed":
                break;
            default:
                throw new JsonException("Missing or invalid Responses API status.");
        }

        if (!root.TryGetProperty("output", out var output) || output.ValueKind != JsonValueKind.Array)
            throw new JsonException("Missing Responses API output array.");

        var text = new StringBuilder();
        foreach (var item in output.EnumerateArray())
        {
            if (GetString(item, "type") != "message" || GetString(item, "role") != "assistant")
                continue;
            if (GetString(item, "status") is "incomplete" or "in_progress")
                throw new AiProviderOutputException(AiFailureReason.IncompleteOutput,
                    "The AI provider did not finish its response. Manual entry remains available.");
            if (!item.TryGetProperty("content", out var parts) || parts.ValueKind != JsonValueKind.Array)
                throw new JsonException("Missing Responses API message content.");
            foreach (var part in parts.EnumerateArray())
            {
                switch (GetString(part, "type"))
                {
                    case "refusal":
                        throw new AiProviderOutputException(AiFailureReason.Refused,
                            "The AI provider declined this request. Manual entry remains available.");
                    case "output_text":
                        text.Append(GetString(part, "text") ?? throw new JsonException("Invalid output text."));
                        break;
                }
            }
        }
        return text.ToString();
    }

    private static string? GetString(JsonElement item, string key) =>
        item.ValueKind == JsonValueKind.Object && item.TryGetProperty(key, out var property) &&
        property.ValueKind == JsonValueKind.String ? property.GetString() : null;
}

internal static class OpenAiSchemas
{
    private static readonly object Program = Object(
        ("name", Type("string")), ("description", Nullable("string")),
        ("exercises", Array(Object(("exerciseId", Type("string")), ("targetSets", Type("integer")),
            ("targetReps", Type("integer")), ("targetLoadKg", Nullable("number")), ("restSeconds", Nullable("integer"))))));

    private static readonly object LoggingEntries = Array(Object(
        ("exerciseId", Nullable("string")), ("rawExerciseName", Nullable("string")),
        ("proposedExerciseName", Nullable("string")), ("proposedCategory", Nullable("string")),
        ("proposedPrimaryTargetId", Nullable("string")), ("sets", Nullable("integer")),
        ("repetitions", Nullable("integer")), ("loadKg", Nullable("number")), ("missingFields", Array(Type("string")))));

    private static readonly IReadOnlyDictionary<Type, object> Schemas = new Dictionary<Type, object>
    {
        [typeof(CoachReply)] = Object(("text", Type("string")),
            ("program", new { anyOf = new[] { Program, Type("null") } })),
        [typeof(ProgramProposal)] = Program,
        [typeof(CoachProgramDraftReply)] = Object(("status", Type("string")), ("text", Type("string")), ("programs", Array(Program))),
        [typeof(CoachInsightsReply)] = Object(("text", Type("string"))),
        [typeof(GoalSuggestion)] = Object(("primaryGoal", Type("string"))),
        [typeof(ProgressInsight)] = Object(("explanation", Type("string"))),
        [typeof(GymStoryReviewProposal)] = Object(("internalReview", Type("string"))),
        [typeof(WorkoutDraftProposal)] = Object(("summary", Type("string")),
            ("sets", Array(Object(("exerciseId", Type("string")), ("sets", Type("integer")),
                ("repetitions", Type("integer")), ("loadKg", Nullable("number")))))),
        [typeof(CoachLoggingDraftModelOutput)] = Object(("status", Type("string")), ("summary", Type("string")),
            ("clarificationQuestion", Nullable("string")), ("proposedWorkoutDate", Nullable("string")),
            ("continuesDraft", Nullable("boolean")),
            ("unresolvedFields", Array(Type("string"))), ("entries", LoggingEntries)),
        [typeof(CoachLoggingHistoryImportModelOutput)] = Object(("workouts", Array(Object(
            ("date", Type("string")), ("name", Type("string")), ("clarificationQuestion", Nullable("string")),
            ("entries", LoggingEntries)))))
    };

    internal static object For<T>() => Schemas[typeof(T)];

    private static object Type(string name) => new { type = name };
    private static object Nullable(string name) => new { type = new[] { name, "null" } };
    private static object Array(object items) => new { type = "array", items };
    private static object Object(params (string Name, object Schema)[] properties) => new
    {
        type = "object",
        properties = properties.ToDictionary(property => property.Name, property => property.Schema),
        required = properties.Select(property => property.Name).ToArray(),
        additionalProperties = false
    };
}
