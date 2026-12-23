using System.Diagnostics;
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.Extensions.Options;

namespace GymTracker.Api.Ai;

public enum AiFailureReason
{
    None = 0,
    Disabled = 1,
    QuotaExhausted = 2,
    InputTooLarge = 3,
    Cancelled = 4,
    Timeout = 5,
    ProviderUnavailable = 6,
    MalformedOutput = 7,
    SchemaValidationFailed = 8,
    MissingPermission = 9,
    Refused = 10,
    IncompleteOutput = 11
}

public sealed record AiProviderMetadata(
    string Provider,
    string ModelId,
    bool SupportsStructuredOutput,
    int TimeoutSeconds,
    int MaxInputCharacters,
    int MaxOutputTokens,
    int MaxRequestsPerPeriod,
    decimal BudgetCapUsd,
    decimal EstimatedCostPerRequestUsd,
    bool ZeroDataRetention,
    bool Enabled,
    int RequestsUsed,
    decimal EstimatedSpendUsd);

public sealed record AiStructuredRequest(
    string OperationName,
    string UserUid,
    string SystemInstruction,
    string UserPrompt,
    string? ResponseSchemaJson = null,
    string? ImageData = null,
    string? ImageMimeType = null,
    int AdditionalInputCharacters = 0);

public sealed record AiAdapterResult<T>(
    bool IsSuccess,
    T? Proposal,
    bool RequiresUserConfirmation,
    bool ManualFallbackAvailable,
    string Provider,
    string ModelId,
    long LatencyMs,
    AiFailureReason FailureReason,
    string? ErrorMessage)
    where T : class
{
    public static AiAdapterResult<T> Success(
        T proposal,
        string provider,
        string modelId,
        long latencyMs) =>
        new(
            IsSuccess: true,
            Proposal: proposal,
            RequiresUserConfirmation: true,
            ManualFallbackAvailable: true,
            Provider: provider,
            ModelId: modelId,
            LatencyMs: latencyMs,
            FailureReason: AiFailureReason.None,
            ErrorMessage: null);

    public static AiAdapterResult<T> Failure(
        AiFailureReason reason,
        string errorMessage,
        string provider,
        string modelId,
        long latencyMs) =>
        new(
            IsSuccess: false,
            Proposal: null,
            RequiresUserConfirmation: true,
            ManualFallbackAvailable: true,
            Provider: provider,
            ModelId: modelId,
            LatencyMs: latencyMs,
            FailureReason: reason,
            ErrorMessage: errorMessage);
}

public sealed record WorkoutDraftProposal(
    string Summary,
    IReadOnlyList<WorkoutDraftSetProposal> Sets);

public sealed record WorkoutDraftSetProposal(
    string ExerciseId,
    int Sets,
    int Repetitions,
    decimal? LoadKg);

public interface IAiProviderAdapter
{
    bool IsConfigured => true;
    AiProviderMetadata GetMetadata();

    Task<AiAdapterResult<T>> GenerateStructuredAsync<T>(
        AiStructuredRequest request,
        Func<T, string?>? domainValidator = null,
        CancellationToken cancellationToken = default)
        where T : class;
}

public sealed class AiBudgetTracker
{
    private readonly Lock _sync = new();
    private int _requestsUsed;
    private decimal _estimatedSpendUsd;
    private readonly Dictionary<string, (int Requests, decimal Spend)> _providerUsage = new();

    public (int RequestsUsed, decimal EstimatedSpendUsd) GetUsage()
    {
        lock (_sync)
        {
            return (_requestsUsed, _estimatedSpendUsd);
        }
    }

    public bool TryReserveRequest(AiProviderOptions options, bool hasImage, out string? denialMessage)
    {
        lock (_sync)
        {
            if (!options.Enabled)
            {
                denialMessage = "AI assistance is currently disabled by configuration. Please use manual entry.";
                return false;
            }

            var provider = _providerUsage.GetValueOrDefault(options.Provider);
            if (_requestsUsed >= options.MaxRequestsPerPeriod || provider.Requests >= options.ProviderRequestLimit)
            {
                denialMessage = "AI request quota has been reached for this period. Please continue with manual entry.";
                return false;
            }

            var cost = options.EstimatedCostPerRequestUsd + (hasImage ? options.ImageCostUsd : 0);
            if (_estimatedSpendUsd + cost > options.BudgetCapUsd || provider.Spend + cost > options.ProviderBudgetCapUsd)
            {
                denialMessage = "Approved AI budget cap has been reached. AI features are paused while manual workflows remain available.";
                return false;
            }

            _requestsUsed++;
            _estimatedSpendUsd += cost;
            _providerUsage[options.Provider] = (provider.Requests + 1, provider.Spend + cost);
            denialMessage = null;
            return true;
        }
    }

    public void Reset()
    {
        lock (_sync)
        {
            _requestsUsed = 0;
            _estimatedSpendUsd = 0m;
            _providerUsage.Clear();
        }
    }
}

internal sealed class AiProviderOutputException(AiFailureReason reason, string message) : Exception(message)
{
    internal AiFailureReason Reason { get; } = reason;
}

public static class AiStructuredOutputPipeline
{
    private static readonly JsonSerializerOptions SerializerOptions = new(JsonSerializerDefaults.Web)
    {
        PropertyNameCaseInsensitive = true,
        // Provider output is untrusted: reject unknown members and numeric strings
        // instead of silently coercing them into the proposal schema.
        UnmappedMemberHandling = JsonUnmappedMemberHandling.Disallow,
        NumberHandling = JsonNumberHandling.Strict
    };

    public static AiProviderMetadata BuildMetadata(AiProviderOptions options, AiBudgetTracker tracker)
    {
        var (requestsUsed, spend) = tracker.GetUsage();
        return new AiProviderMetadata(
            Provider: options.Provider,
            ModelId: options.ModelId,
            SupportsStructuredOutput: true,
            TimeoutSeconds: options.TimeoutSeconds,
            MaxInputCharacters: options.MaxInputCharacters,
            MaxOutputTokens: options.MaxOutputTokens,
            MaxRequestsPerPeriod: options.MaxRequestsPerPeriod,
            BudgetCapUsd: options.BudgetCapUsd,
            EstimatedCostPerRequestUsd: options.EstimatedCostPerRequestUsd,
            ZeroDataRetention: options.ZeroDataRetention,
            Enabled: options.Enabled,
            RequestsUsed: requestsUsed,
            EstimatedSpendUsd: spend);
    }

    public static async Task<AiAdapterResult<T>> ExecuteAsync<T>(
        AiStructuredRequest request,
        AiProviderOptions options,
        AiBudgetTracker budgetTracker,
        Func<CancellationToken, Task<string>> rawJsonGenerator,
        Func<T, string?>? domainValidator,
        CancellationToken cancellationToken,
        bool configured = true)
        where T : class
    {
        var stopwatch = Stopwatch.StartNew();

        if (string.IsNullOrWhiteSpace(request.UserUid))
        {
            return AiAdapterResult<T>.Failure(
                AiFailureReason.SchemaValidationFailed,
                "AI requests must be scoped to an authenticated user account.",
                options.Provider,
                options.ModelId,
                stopwatch.ElapsedMilliseconds);
        }

        if (string.IsNullOrWhiteSpace(request.UserPrompt))
        {
            return AiAdapterResult<T>.Failure(
                AiFailureReason.SchemaValidationFailed,
                "Prompt text cannot be empty. Please provide input or use manual entry.",
                options.Provider,
                options.ModelId,
                stopwatch.ElapsedMilliseconds);
        }

        if ((long)request.UserPrompt.Length + request.AdditionalInputCharacters > options.MaxInputCharacters)
        {
            return AiAdapterResult<T>.Failure(
                AiFailureReason.InputTooLarge,
                $"Input exceeds the maximum allowed length of {options.MaxInputCharacters} characters.",
                options.Provider,
                options.ModelId,
                stopwatch.ElapsedMilliseconds);
        }

        if (cancellationToken.IsCancellationRequested)
        {
            return AiAdapterResult<T>.Failure(AiFailureReason.Cancelled, "The AI request was cancelled.",
                options.Provider, options.ModelId, stopwatch.ElapsedMilliseconds);
        }

        if (options.Enabled && !configured)
        {
            return AiAdapterResult<T>.Failure(AiFailureReason.ProviderUnavailable,
                "The selected AI provider is not configured. Manual entry remains available.",
                options.Provider, options.ModelId, stopwatch.ElapsedMilliseconds);
        }

        if (!budgetTracker.TryReserveRequest(options, request.ImageData is not null, out var denialMessage))
        {
            var reason = options.Enabled ? AiFailureReason.QuotaExhausted : AiFailureReason.Disabled;
            return AiAdapterResult<T>.Failure(
                reason,
                denialMessage!,
                options.Provider,
                options.ModelId,
                stopwatch.ElapsedMilliseconds);
        }

        var timeoutSeconds = options.TimeoutSeconds > 0 ? options.TimeoutSeconds : 30;
        using var timeoutCts = new CancellationTokenSource(TimeSpan.FromSeconds(timeoutSeconds));
        using var linkedCts = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken, timeoutCts.Token);

        string rawJson;
        try
        {
            rawJson = await rawJsonGenerator(linkedCts.Token);
        }
        catch (AiProviderOutputException ex)
        {
            return AiAdapterResult<T>.Failure(ex.Reason, ex.Message,
                options.Provider, options.ModelId, stopwatch.ElapsedMilliseconds);
        }
        catch (JsonException)
        {
            return AiAdapterResult<T>.Failure(AiFailureReason.MalformedOutput,
                "The AI provider returned malformed output. Manual entry remains available.",
                options.Provider, options.ModelId, stopwatch.ElapsedMilliseconds);
        }
        catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested)
        {
            return AiAdapterResult<T>.Failure(
                AiFailureReason.Cancelled,
                "The AI request was cancelled. Your original draft text is preserved for manual entry.",
                options.Provider,
                options.ModelId,
                stopwatch.ElapsedMilliseconds);
        }
        catch (OperationCanceledException) when (timeoutCts.IsCancellationRequested)
        {
            return AiAdapterResult<T>.Failure(
                AiFailureReason.Timeout,
                $"The AI provider did not respond within {timeoutSeconds} seconds. Your draft is preserved and manual entry is available.",
                options.Provider,
                options.ModelId,
                stopwatch.ElapsedMilliseconds);
        }
        catch (HttpRequestException ex) when (ex.StatusCode == HttpStatusCode.TooManyRequests)
        {
            return AiAdapterResult<T>.Failure(
                AiFailureReason.QuotaExhausted,
                "The AI provider's request limit was reached. Manual entry remains available.",
                options.Provider,
                options.ModelId,
                stopwatch.ElapsedMilliseconds);
        }
        catch (Exception)
        {
            return AiAdapterResult<T>.Failure(
                AiFailureReason.ProviderUnavailable,
                "The AI provider is temporarily unavailable. Your draft is preserved and manual entry is available.",
                options.Provider,
                options.ModelId,
                stopwatch.ElapsedMilliseconds);
        }

        if (string.IsNullOrWhiteSpace(rawJson) || rawJson.Length > 65_536)
        {
            return AiAdapterResult<T>.Failure(
                AiFailureReason.MalformedOutput,
                "The AI provider returned an empty or oversized response. Manual entry remains available.",
                options.Provider,
                options.ModelId,
                stopwatch.ElapsedMilliseconds);
        }

        T? parsed;
        try
        {
            parsed = JsonSerializer.Deserialize<T>(rawJson, SerializerOptions);
        }
        catch (JsonException)
        {
            return AiAdapterResult<T>.Failure(
                AiFailureReason.MalformedOutput,
                "The AI provider returned malformed structured output that failed schema parsing. Manual entry remains available.",
                options.Provider,
                options.ModelId,
                stopwatch.ElapsedMilliseconds);
        }

        if (parsed is null)
        {
            return AiAdapterResult<T>.Failure(
                AiFailureReason.MalformedOutput,
                "The AI provider returned a null proposal. Manual entry remains available.",
                options.Provider,
                options.ModelId,
                stopwatch.ElapsedMilliseconds);
        }

        if (domainValidator is not null)
        {
            var validationError = domainValidator(parsed);
            if (!string.IsNullOrWhiteSpace(validationError))
            {
                return AiAdapterResult<T>.Failure(
                    AiFailureReason.SchemaValidationFailed,
                    validationError,
                    options.Provider,
                    options.ModelId,
                    stopwatch.ElapsedMilliseconds);
            }
        }

        return AiAdapterResult<T>.Success(
            parsed,
            options.Provider,
            options.ModelId,
            stopwatch.ElapsedMilliseconds);
    }
}

public sealed class StubAiProviderAdapter(
    IOptions<AiProviderOptions> optionsAccessor,
    AiBudgetTracker budgetTracker) : IAiProviderAdapter
{
    public Func<AiStructuredRequest, CancellationToken, Task<string>>? CustomHandler { get; set; }

    public AiProviderMetadata GetMetadata() =>
        AiStructuredOutputPipeline.BuildMetadata(optionsAccessor.Value.For(AiBackend.Stub), budgetTracker);

    public Task<AiAdapterResult<T>> GenerateStructuredAsync<T>(
        AiStructuredRequest request,
        Func<T, string?>? domainValidator = null,
        CancellationToken cancellationToken = default)
        where T : class
    {
        var options = optionsAccessor.Value.For(AiBackend.Stub);
        return AiStructuredOutputPipeline.ExecuteAsync(
            request,
            options,
            budgetTracker,
            async token =>
            {
                token.ThrowIfCancellationRequested();
                if (CustomHandler is not null)
                {
                    return await CustomHandler(request, token);
                }

                if (typeof(T) == typeof(WorkoutDraftProposal))
                {
                    var sample = new WorkoutDraftProposal(
                        Summary: "Parsed resistance session from natural-language description.",
                        Sets:
                        [
                            new WorkoutDraftSetProposal(
                                ExerciseId: "barbell-back-squat",
                                Sets: 3,
                                Repetitions: 10,
                                LoadKg: 40m)
                        ]);
                    return JsonSerializer.Serialize(sample);
                }

                return request.OperationName switch
                {
                    "GoalSuggestion" => """{"primaryGoal":"Complete 15 consecutive push-ups"}""",
                    "ProgramProposal" => """{"name":"Push-up practice","exercises":[{"exerciseId":"push-up","targetSets":3,"targetReps":8,"targetLoadKg":null}]}""",
                    "ProgressInsight" => """{"explanation":"Compare session counts and training volume across the two periods to assess consistency."}""",
                    "CoachReply" => """{"text":"Review your recent training and choose a manageable next session. I can help you adjust a program after you review it."}""",
                    "CoachInsights" => """{"text":"Compare your logged sessions with your current goal and look for changes across comparable workouts."}""",
                    "CoachProgramDraft" when request.SystemInstruction.Contains("Apply these rules to each workout:", StringComparison.Ordinal) =>
                        """{"status":"draft","text":"Here is a workout to review.","programs":[{"name":"Push-up practice","description":"Bodyweight training","exercises":[{"exerciseId":"push-up","targetSets":3,"targetReps":8,"targetLoadKg":null,"restSeconds":60}]}]}""",
                    "CoachProgramDraft" => """{"status":"reply","text":"Tell me what you want to train. Allow data access to receive a workout draft.","programs":[]}""",
                    "CoachLoggingDraft" => """{"status":"ready","summary":"Parsed workout draft ready for review.","clarificationQuestion":null,"proposedWorkoutDate":null,"unresolvedFields":[],"entries":[{"exerciseId":"barbell-back-squat","rawExerciseName":"Barbell Back Squat","proposedExerciseName":null,"proposedCategory":"Resistance","proposedPrimaryTargetId":"leg","sets":3,"repetitions":8,"loadKg":60,"missingFields":[]}]}""",
                    "CoachLoggingHistoryImport" => throw new AiProviderOutputException(
                        AiFailureReason.ProviderUnavailable, "Workout history import requires a configured AI provider."),
                    "GymStoryReview" => """{"internalReview":"User shared personal training history. Tailor upcoming workouts with sustainable progressive overload, joint-friendly volume, and clear weekly recovery pacing."}""",
                    _ => throw new InvalidOperationException($"No default stub response registered for type {typeof(T).Name}.")
                };
            },
            domainValidator,
            cancellationToken);
    }
}

public sealed class GeminiAiProviderAdapter(
    HttpClient httpClient,
    IOptions<AiProviderOptions> optionsAccessor,
    AiBudgetTracker budgetTracker) : IAiProviderAdapter
{
    private readonly AiProviderOptions _options = optionsAccessor.Value.For(AiBackend.Gemini);

    public bool IsConfigured => !string.IsNullOrWhiteSpace(_options.ApiKey);

    public AiProviderMetadata GetMetadata() =>
        AiStructuredOutputPipeline.BuildMetadata(_options, budgetTracker);

    public Task<AiAdapterResult<T>> GenerateStructuredAsync<T>(
        AiStructuredRequest request,
        Func<T, string?>? domainValidator = null,
        CancellationToken cancellationToken = default)
        where T : class
    {
        var options = _options;
        return AiStructuredOutputPipeline.ExecuteAsync(
            request,
            options,
            budgetTracker,
            async token =>
            {
                var endpoint = $"{options.Endpoint.TrimEnd('/')}/models/{Uri.EscapeDataString(options.ModelId)}:generateContent";
                using var httpRequest = new HttpRequestMessage(HttpMethod.Post, endpoint);
                httpRequest.Headers.Add("x-goog-api-key", options.ApiKey);
                httpRequest.Content = JsonContent.Create(new
                {
                    systemInstruction = new
                    {
                        parts = new[] { new { text = request.SystemInstruction } }
                    },
                    contents = new[]
                    {
                        new
                        {
                            role = "user",
                            parts = request.ImageData is null
                                ? new object[] { new { text = request.UserPrompt } }
                                : new object[]
                                {
                                    new { text = request.UserPrompt },
                                    new { inlineData = new { mimeType = request.ImageMimeType, data = request.ImageData } }
                                }
                        }
                    },
                    generationConfig = new
                    {
                        responseMimeType = "application/json",
                        maxOutputTokens = options.MaxOutputTokens,
                        temperature = 0.1
                    }
                });

                using var response = await httpClient.SendAsync(httpRequest, token);
                response.EnsureSuccessStatusCode();

                using var doc = await JsonDocument.ParseAsync(
                    await response.Content.ReadAsStreamAsync(token),
                    cancellationToken: token);

                var candidates = doc.RootElement.GetProperty("candidates");
                if (candidates.GetArrayLength() == 0)
                {
                    return string.Empty;
                }

                var text = candidates[0]
                    .GetProperty("content")
                    .GetProperty("parts")[0]
                    .GetProperty("text")
                    .GetString();

                return text ?? string.Empty;
            },
            domainValidator,
            cancellationToken,
            IsConfigured);
    }
}
