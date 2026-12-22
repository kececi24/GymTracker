using System.Globalization;
using System.Security.Claims;
using System.Text.Json;
using System.Text.Json.Serialization;
using GymTracker.Api.Ai;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace GymTracker.Api.Endpoints;

public static class CoachLoggingDraftEndpoints
{
    private static readonly JsonSerializerOptions PromptJson = new(JsonSerializerDefaults.Web)
    {
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull
    };

    private static readonly Dictionary<string, string> AllowedCategories = new(StringComparer.OrdinalIgnoreCase)
    {
        ["Resistance"] = "Resistance",
        ["Bodyweight"] = "Bodyweight",
        ["Cardio"] = "Cardio"
    };

    public static async Task<IResult> GenerateLoggingDraftAsync(
        CoachLoggingDraftRequest request,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        IAiProviderAdapter ai,
        IOptions<AiProviderOptions> aiOptions,
        TimeProvider clock,
        CancellationToken token)
    {
        var uid = principal.GetFirebaseUid()!;
        var originalText = request.Text ?? string.Empty;
        var trimmedText = originalText.Trim();
        var image = CoachImage.Parse(request.Interactive ? request.ImageData : null);

        if (image.Error is not null)
        {
            return TypedResults.BadRequest(new CoachLoggingDraftErrorResponse(
                image.Error, "InvalidImage", image.FailureReason.ToString(), originalText, true));
        }

        if (string.IsNullOrEmpty(trimmedText) && image.Bytes is null)
        {
            return TypedResults.BadRequest(new CoachLoggingDraftErrorResponse(
                Error: "Paste or enter workout notes before creating a draft.",
                Reason: "InvalidInput",
                FailureReason: "SchemaValidationFailed",
                OriginalText: originalText,
                ManualFallbackAvailable: true));
        }

        if (originalText.Length > 2000 || request.PendingWorkoutNote?.Length > 4000)
        {
            return TypedResults.BadRequest(new CoachLoggingDraftErrorResponse(
                Error: "Keep each message within 2,000 characters and the combined workout note within 4,000.",
                Reason: AiFailureReason.InputTooLarge.ToString(),
                FailureReason: AiFailureReason.InputTooLarge.ToString(),
                OriginalText: originalText,
                ManualFallbackAvailable: true));
        }

        if (request.Interactive && request.ConversationId is null)
        {
            return TypedResults.BadRequest(new CoachLoggingDraftErrorResponse(
                "Open the Log workouts conversation first.", "InvalidInput", "SchemaValidationFailed", originalText, true));
        }

        DateOnly? selectedDate = null;
        if (!string.IsNullOrWhiteSpace(request.WorkoutDate))
        {
            if (!DateOnly.TryParseExact(request.WorkoutDate.Trim(), "yyyy-MM-dd", CultureInfo.InvariantCulture,
                    DateTimeStyles.None, out var parsedDate))
            {
                return TypedResults.BadRequest(new CoachLoggingDraftErrorResponse(
                    Error: "Workout date must use YYYY-MM-DD format.",
                    Reason: "InvalidDate",
                    FailureReason: "SchemaValidationFailed",
                    OriginalText: originalText,
                    ManualFallbackAvailable: true));
            }
            selectedDate = parsedDate;
        }

        var conversationContext = new List<string>();
        CoachConversation? conversation = null;
        if (request.ConversationId is Guid conversationId)
        {
            conversation = await db.CoachConversations
                .Include(c => c.Messages)
                .SingleOrDefaultAsync(c => c.Id == conversationId && c.OwnerUid == uid, token);
            if (conversation is null)
            {
                return TypedResults.NotFound(new ApiErrorResponse("Coach conversation not found."));
            }

            if (!string.Equals(conversation.Purpose, CoachPurposes.Logging, StringComparison.Ordinal))
            {
                return TypedResults.BadRequest(new CoachLoggingDraftErrorResponse(
                    Error: "Workout draft parsing is only allowed in the Log workouts conversation.",
                    Reason: "PurposeMismatch",
                    FailureReason: "PurposeMismatch",
                    OriginalText: originalText,
                    ManualFallbackAvailable: true));
            }

            conversationContext = conversation.Messages
                .OrderByDescending(m => m.CreatedAtUtc)
                .Take(4)
                .OrderBy(m => m.CreatedAtUtc)
                .Select(m => $"{m.Role}: {m.Text[..Math.Min(m.Text.Length, 160)]}")
                .ToList();
        }

        if (!ai.IsConfigured)
        {
            return TypedResults.Json(new CoachLoggingDraftErrorResponse(
                Error: "AI coach is not configured yet.",
                Reason: "NotConfigured",
                FailureReason: AiFailureReason.ProviderUnavailable.ToString(),
                OriginalText: originalText,
                ManualFallbackAvailable: true), statusCode: StatusCodes.Status503ServiceUnavailable);
        }

        var accessibleExercises = await db.Exercises.AsNoTracking()
            .Where(e => e.IsSelectable && (e.OwnerUid == null || e.OwnerUid == uid))
            .OrderBy(e => e.OwnerUid == null ? 0 : 1)
            .ThenBy(e => e.Name)
            .ThenBy(e => e.Id)
            .ToListAsync(token);

        var exercisesById = accessibleExercises.ToDictionary(e => e.Id, StringComparer.Ordinal);
        var targetsList = string.Join(", ", ExerciseTargets.All.Select(t => $"{t.Id} ({t.Label})"));
        var catalogueLines = string.Join('\n', accessibleExercises.Select(e =>
            $"{e.Id}|{e.Name}|{e.Category}|{e.PrimaryTargetId}"));

        var systemInstruction = $"""
            {CoachPrompts.LoggingDraft}

            Canonical muscle targets: {targetsList}
            Accessible catalogue (id|name|category|targetId):
            {catalogueLines}
            """;

        if (request.Interactive)
        {
            systemInstruction += """

                This message was sent in chat. Decide in this response whether it is a new completed workout, a clarification of the pending workout, or a chat question. A question about training, a future workout, a greeting, or a request for help without an actual workout should receive status "reply", a concise answer in summary, and empty entries and unresolvedFields. Numbers in a question do not make it a workout.
                Use the pending workout note only when the user is supplying details for that workout. Set continuesDraft to true only in that case and use the pending workout date if given. Use the selected workoutDate for a new workout. Ask one focused question in English when essential details are missing. Never infer completed sets from assistant messages or unrelated turns.
                For an attached workout photo, summarize or transcribe only legible details in the chat reply and ask the user to confirm the details in text before preparing a draft from the photo.
                """;
        }

        var canUseGoal = request.Interactive &&
            await CoachEndpoints.ReadPermissionAsync(uid, CoachPurposes.Logging, db, token) == CoachPermissionStatuses.Granted;
        var profile = request.Interactive
            ? await db.UserAccounts.AsNoTracking().Where(x => x.FirebaseUid == uid)
                .Select(x => new { x.DisplayName, PrimaryGoal = canUseGoal ? x.PrimaryGoal : null })
                .SingleOrDefaultAsync(token)
            : null;
        systemInstruction = CoachPrompts.WithFirstName(systemInstruction, profile?.DisplayName);
        var boundedNote = !request.Interactive && trimmedText.Length > 1300 ? trimmedText[..1300] : trimmedText;
        string BuildPrompt(bool includeChatContext) => JsonSerializer.Serialize(new
        {
            workoutDate = selectedDate?.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            note = boundedNote,
            pendingWorkoutNote = request.Interactive ? request.PendingWorkoutNote : null,
            pendingWorkoutDate = request.Interactive ? request.PendingWorkoutDate : null,
            primaryGoal = includeChatContext ? profile?.PrimaryGoal : null,
            recentTurns = includeChatContext && conversationContext.Count > 0 ? conversationContext : null
        }, PromptJson);
        var promptPayload = BuildPrompt(includeChatContext: true);
        if (promptPayload.Length > aiOptions.Value.MaxInputCharacters)
        {
            promptPayload = BuildPrompt(includeChatContext: false);
        }

        var structuredRequest = new AiStructuredRequest(
            OperationName: "CoachLoggingDraft",
            UserUid: uid,
            SystemInstruction: systemInstruction,
            UserPrompt: promptPayload,
            ImageData: image.Bytes is null ? null : Convert.ToBase64String(image.Bytes),
            ImageMimeType: image.MimeType);

        var aiResult = await ai.GenerateStructuredAsync<CoachLoggingDraftModelOutput>(
            structuredRequest,
            proposal => ValidateModelStructure(proposal, request.Interactive),
            token);

        if (!aiResult.IsSuccess || aiResult.Proposal is null)
        {
            var statusCode = AiAdapterEndpoints.GetAiFailureStatus(aiResult.FailureReason);
            var errorBody = new CoachLoggingDraftErrorResponse(
                Error: aiResult.ErrorMessage ?? "Could not parse workout notes right now.",
                Reason: aiResult.FailureReason.ToString(),
                FailureReason: aiResult.FailureReason.ToString(),
                OriginalText: originalText,
                ManualFallbackAvailable: true);
            return TypedResults.Json(errorBody, statusCode: statusCode);
        }

        var model = aiResult.Proposal;
        var continuesDraft = request.Interactive && model.Status != "reply" && model.ContinuesDraft == true &&
            !string.IsNullOrWhiteSpace(request.PendingWorkoutNote);
        var workoutNote = continuesDraft ? $"{request.PendingWorkoutNote}\n{originalText}" : originalText;
        var workoutDate = continuesDraft && DateOnly.TryParseExact(request.PendingWorkoutDate, "yyyy-MM-dd",
            CultureInfo.InvariantCulture, DateTimeStyles.None, out var pendingDate) ? pendingDate : selectedDate;

        var response = model.Status == "reply"
            ? new CoachLoggingDraftResponse("reply", originalText, null, model.Summary.Trim(), null,
                [], [], false, false, aiResult.Provider, aiResult.ModelId, aiResult.LatencyMs)
            : BuildVerifiedDraftResponse(model, workoutNote, workoutDate,
                request.Interactive ? [] : conversationContext, accessibleExercises, exercisesById,
                aiResult.Provider, aiResult.ModelId, aiResult.LatencyMs);

        if (request.Interactive && conversation is not null)
        {
            var now = clock.GetUtcNow();
            var assistantAt = now.AddTicks(TimeSpan.TicksPerMicrosecond);
            var assistantMessageId = Guid.NewGuid();
            db.CoachMessages.AddRange(
                new CoachMessage
                {
                    Id = Guid.NewGuid(),
                    ConversationId = conversation.Id,
                    Role = "user",
                    Text = originalText,
                    ImageBytes = image.Bytes,
                    ImageMimeType = image.MimeType,
                    CreatedAtUtc = now
                },
                new CoachMessage
                {
                    Id = assistantMessageId,
                    ConversationId = conversation.Id,
                    Role = "assistant",
                    Text = response.Status == "ready" ? "Your workout draft is ready to review." : response.ClarificationQuestion ?? response.Summary,
                    CreatedAtUtc = assistantAt
                });
            conversation.UpdatedAtUtc = assistantAt;
            await db.SaveChangesAsync(token);
            response = response with
            {
                CreatedAtUtc = assistantAt,
                ContinuesDraft = continuesDraft,
                AssistantMessageId = assistantMessageId
            };
        }

        return TypedResults.Ok(response);
    }

    private static string? ValidateModelStructure(CoachLoggingDraftModelOutput output, bool interactive)
    {
        if (output.Status is not ("ready" or "needs_clarification") && !(interactive && output.Status == "reply"))
        {
            return "The model returned an invalid logging status.";
        }

        if (string.IsNullOrWhiteSpace(output.Summary) || output.Summary.Length > 500)
        {
            return "Logging draft summary must be between 1 and 500 characters.";
        }

        if (output.Entries is null)
        {
            return "Logging draft entries array is required.";
        }

        if (output.Entries.Count > 50)
        {
            return "Logging draft cannot contain more than 50 exercise entries.";
        }

        return null;
    }

    private static CoachLoggingDraftResponse BuildVerifiedDraftResponse(
        CoachLoggingDraftModelOutput model,
        string originalText,
        DateOnly? selectedDate,
        IReadOnlyList<string> conversationContext,
        IReadOnlyList<Exercise> accessibleExercises,
        IReadOnlyDictionary<string, Exercise> exercisesById,
        string provider,
        string modelId,
        long latencyMs)
    {
        var unresolved = new HashSet<string>(
            (model.UnresolvedFields ?? []).Where(f => !string.IsNullOrWhiteSpace(f)).Select(f => f.Trim().ToLowerInvariant()),
            StringComparer.Ordinal);

        string? proposedDate = selectedDate?.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
        if (proposedDate is null && !string.IsNullOrWhiteSpace(model.ProposedWorkoutDate) &&
            DateOnly.TryParseExact(model.ProposedWorkoutDate.Trim(), "yyyy-MM-dd", CultureInfo.InvariantCulture,
                DateTimeStyles.None, out var aiDate))
        {
            proposedDate = aiDate.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
        }

        if (proposedDate is null)
        {
            unresolved.Add("date");
        }

        var combinedSourceText = conversationContext.Count == 0
            ? originalText
            : $"{originalText}\n{string.Join('\n', conversationContext)}";
        var sourceWithUnits = AiAdapterEndpoints.ApplyLoadUnitFollowUps(combinedSourceText);
        var statedLoads = AiAdapterEndpoints.ExtractExplicitLoadsKg(sourceWithUnits);
        var hasUnitlessLoad = sourceWithUnits.Split('\n').Any(AiAdapterEndpoints.ContainsUnitlessLoad);

        var verifiedEntries = new List<CoachLoggingDraftExercise>();
        var totalSets = 0;

        foreach (var raw in model.Entries)
        {
            if (raw is null) continue;

            var entryMissing = new HashSet<string>(
                (raw.MissingFields ?? []).Where(f => !string.IsNullOrWhiteSpace(f)).Select(f => f.Trim().ToLowerInvariant()),
                StringComparer.Ordinal);

            var rawName = (raw.RawExerciseName ?? raw.ProposedExerciseName ?? string.Empty).Trim();
            Exercise? matchedExercise = null;
            if (!string.IsNullOrWhiteSpace(raw.ExerciseId) &&
                exercisesById.TryGetValue(raw.ExerciseId.Trim(), out var byId))
            {
                matchedExercise = byId;
            }
            else if (!string.IsNullOrEmpty(rawName))
            {
                matchedExercise = accessibleExercises.FirstOrDefault(e =>
                    string.Equals(e.Name, rawName, StringComparison.OrdinalIgnoreCase));
            }

            IReadOnlyList<CoachExerciseCandidate> candidates = [];
            string? proposedName = null;
            string? proposedCategory = null;
            string? proposedTargetId = null;
            string? proposedTargetLabel = null;
            var regionKnown = false;

            if (matchedExercise is null)
            {
                proposedName = string.IsNullOrWhiteSpace(raw.ProposedExerciseName) ? rawName : raw.ProposedExerciseName.Trim();
                if (string.IsNullOrWhiteSpace(proposedName))
                {
                    entryMissing.Add("exercise");
                    unresolved.Add("exercise");
                }
                else
                {
                    candidates = FindCandidateMatches(proposedName, accessibleExercises);
                    proposedCategory = !string.IsNullOrWhiteSpace(raw.ProposedCategory) &&
                                       AllowedCategories.TryGetValue(raw.ProposedCategory.Trim(), out var normCat)
                        ? normCat
                        : "Resistance";
                    var target = ExerciseTargets.Find(raw.ProposedPrimaryTargetId?.Trim().ToLowerInvariant());
                    if (target is not null)
                    {
                        proposedTargetId = target.Id;
                        proposedTargetLabel = target.Label;
                        regionKnown = true;
                        entryMissing.Add("unmatched_exercise");
                        unresolved.Add("unmatched_exercise");
                    }
                    else
                    {
                        regionKnown = false;
                        entryMissing.Add("muscle_region");
                        unresolved.Add("muscle_region");
                    }
                }
            }

            int? sets = raw.Sets is >= 1 and <= 50 ? raw.Sets : null;
            if (sets is null)
            {
                entryMissing.Add("sets");
                unresolved.Add("sets");
            }
            else
            {
                totalSets += sets.Value;
                if (totalSets > 1500)
                {
                    entryMissing.Add("sets");
                    unresolved.Add("sets");
                }
            }

            int? reps = raw.Repetitions is >= 1 and <= 500 ? raw.Repetitions : null;
            if (reps is null)
            {
                entryMissing.Add("reps");
                unresolved.Add("reps");
            }

            decimal? loadKg = raw.LoadKg;
            var effectiveCategory = matchedExercise?.Category ?? proposedCategory ?? "Resistance";
            if (loadKg.HasValue)
            {
                var rounded = Math.Round(loadKg.Value, 2, MidpointRounding.AwayFromZero);
                if (rounded is < 0 or > 1000 || !statedLoads.Contains(rounded))
                {
                    loadKg = null;
                    var field = hasUnitlessLoad ? "units" : "load";
                    entryMissing.Add(field);
                    unresolved.Add(field);
                }
                else
                {
                    loadKg = rounded;
                }
            }
            else if (string.Equals(effectiveCategory, "Resistance", StringComparison.OrdinalIgnoreCase) && hasUnitlessLoad)
            {
                entryMissing.Add("units");
                unresolved.Add("units");
            }

            verifiedEntries.Add(new CoachLoggingDraftExercise(
                ExerciseId: matchedExercise?.Id,
                ExerciseName: matchedExercise?.Name ?? proposedName ?? rawName,
                RawExerciseName: rawName,
                Matched: matchedExercise is not null,
                Sets: sets,
                Repetitions: reps,
                LoadKg: loadKg,
                Category: effectiveCategory,
                PrimaryTargetId: matchedExercise?.PrimaryTargetId ?? proposedTargetId,
                PrimaryTargetLabel: matchedExercise is not null
                    ? ExerciseTargets.Find(matchedExercise.PrimaryTargetId)?.Label
                    : proposedTargetLabel,
                RegionKnown: matchedExercise is not null || regionKnown,
                MissingFields: entryMissing.OrderBy(x => x, StringComparer.Ordinal).ToList(),
                CandidateMatches: candidates));
        }

        if (verifiedEntries.Count == 0)
        {
            unresolved.Add("exercise");
        }

        var needsClarification = model.Status == "needs_clarification" || unresolved.Count > 0;
        var finalStatus = needsClarification ? "needs_clarification" : "ready";
        var question = needsClarification
            ? BuildClarificationQuestion(model.ClarificationQuestion, unresolved, verifiedEntries)
            : null;

        return new CoachLoggingDraftResponse(
            Status: finalStatus,
            OriginalText: originalText,
            ProposedWorkoutDate: proposedDate,
            Summary: model.Summary.Trim(),
            ClarificationQuestion: question,
            Exercises: verifiedEntries,
            UnresolvedFields: unresolved.OrderBy(x => x, StringComparer.Ordinal).ToList(),
            RequiresUserConfirmation: true,
            Persisted: false,
            Provider: provider,
            ModelId: modelId,
            LatencyMs: latencyMs);
    }

    private static string BuildClarificationQuestion(
        string? modelQuestion,
        HashSet<string> unresolved,
        IReadOnlyList<CoachLoggingDraftExercise> entries)
    {
        if (unresolved.Contains("muscle_region"))
        {
            var unknownRegion = entries.FirstOrDefault(e => !e.Matched && !e.RegionKnown);
            if (unknownRegion is not null && !string.IsNullOrWhiteSpace(unknownRegion.ExerciseName))
            {
                return $"Which muscle region does '{unknownRegion.ExerciseName}' mainly target (for example Chest, Back / Wing, Shoulder, Leg, or Abs / Core) before I offer to add it to your exercises?";
            }
        }

        if (unresolved.Contains("units"))
        {
            return "Were the weights in kilograms (kg) or pounds (lb)? Please clarify the unit so I don't guess.";
        }

        if (!string.IsNullOrWhiteSpace(modelQuestion))
        {
            return modelQuestion.Trim();
        }

        if (unresolved.Contains("date"))
        {
            return "Which date did you perform this workout?";
        }

        if (unresolved.Contains("unmatched_exercise"))
        {
            var unmatched = entries.FirstOrDefault(e => !e.Matched && e.RegionKnown);
            if (unmatched is not null)
            {
                return $"I didn't find '{unmatched.ExerciseName}' in your catalogue. Confirm adding it as a custom exercise ({unmatched.PrimaryTargetLabel}) or choose an existing match.";
            }
        }

        if (unresolved.Contains("sets") || unresolved.Contains("reps") || unresolved.Contains("load"))
        {
            return "Please clarify the missing sets, reps, or weight (with kg or lb) for your workout.";
        }

        return "Please clarify the exercise names, sets, reps, load units, and date for this workout.";
    }

    private static IReadOnlyList<CoachExerciseCandidate> FindCandidateMatches(
        string queryName,
        IReadOnlyList<Exercise> accessibleExercises)
    {
        var normalizedQuery = queryName.Trim().ToLowerInvariant();
        var queryTokens = Tokenize(normalizedQuery);
        if (queryTokens.Count == 0)
        {
            return [];
        }

        return accessibleExercises
            .Select(exercise =>
            {
                var nameLower = exercise.Name.ToLowerInvariant();
                var score = 0.0;
                if (nameLower.Contains(normalizedQuery, StringComparison.Ordinal) ||
                    normalizedQuery.Contains(nameLower, StringComparison.Ordinal))
                {
                    score += 0.65;
                }

                var tokens = Tokenize(nameLower);
                var overlap = queryTokens.Intersect(tokens, StringComparer.Ordinal).Count();
                if (overlap > 0)
                {
                    score += (double)overlap / Math.Max(queryTokens.Count, tokens.Count);
                }

                return (Exercise: exercise, Score: score);
            })
            .Where(item => item.Score >= 0.34)
            .OrderByDescending(item => item.Score)
            .ThenBy(item => item.Exercise.Name, StringComparer.OrdinalIgnoreCase)
            .Take(3)
            .Select(item => new CoachExerciseCandidate(
                Id: item.Exercise.Id,
                Name: item.Exercise.Name,
                Category: item.Exercise.Category,
                PrimaryTargetId: item.Exercise.PrimaryTargetId,
                PrimaryTargetLabel: ExerciseTargets.Find(item.Exercise.PrimaryTargetId)?.Label ?? item.Exercise.PrimaryMuscleGroup,
                IsCustom: item.Exercise.OwnerUid is not null))
            .ToList();
    }

    private static HashSet<string> Tokenize(string value) =>
        value.Split([' ', '-', '_', '/', '(', ')', ',', '.'], StringSplitOptions.RemoveEmptyEntries)
            .Select(token => token.Length > 3 && token.EndsWith('s') ? token[..^1] : token)
            .ToHashSet(StringComparer.Ordinal);
}

public sealed record CoachLoggingDraftRequest(
    string Text,
    string? WorkoutDate = null,
    Guid? ConversationId = null,
    bool Interactive = false,
    string? PendingWorkoutNote = null,
    string? PendingWorkoutDate = null,
    string? ImageData = null);

public sealed record CoachExerciseCandidate(
    string Id,
    string Name,
    string Category,
    string PrimaryTargetId,
    string PrimaryTargetLabel,
    bool IsCustom);

public sealed record CoachLoggingDraftExercise(
    string? ExerciseId,
    string ExerciseName,
    string RawExerciseName,
    bool Matched,
    int? Sets,
    int? Repetitions,
    decimal? LoadKg,
    string Category,
    string? PrimaryTargetId,
    string? PrimaryTargetLabel,
    bool RegionKnown,
    IReadOnlyList<string> MissingFields,
    IReadOnlyList<CoachExerciseCandidate> CandidateMatches);

public sealed record CoachLoggingDraftResponse(
    string Status,
    string OriginalText,
    string? ProposedWorkoutDate,
    string Summary,
    string? ClarificationQuestion,
    IReadOnlyList<CoachLoggingDraftExercise> Exercises,
    IReadOnlyList<string> UnresolvedFields,
    bool RequiresUserConfirmation,
    bool Persisted,
    string Provider,
    string ModelId,
    long LatencyMs,
    DateTimeOffset? CreatedAtUtc = null,
    bool ContinuesDraft = false,
    Guid? AssistantMessageId = null);

public sealed record CoachLoggingDraftErrorResponse(
    string Error,
    string Reason,
    string FailureReason,
    string OriginalText,
    bool ManualFallbackAvailable);

internal sealed record CoachLoggingDraftModelOutput(
    string Status,
    string Summary,
    string? ClarificationQuestion,
    string? ProposedWorkoutDate,
    IReadOnlyList<string>? UnresolvedFields,
    IReadOnlyList<CoachLoggingDraftModelEntry> Entries,
    bool? ContinuesDraft = null);

internal sealed record CoachLoggingDraftModelEntry(
    string? ExerciseId,
    string? RawExerciseName,
    string? ProposedExerciseName,
    string? ProposedCategory,
    string? ProposedPrimaryTargetId,
    int? Sets,
    int? Repetitions,
    decimal? LoadKg,
    IReadOnlyList<string>? MissingFields);
