using System.Globalization;
using System.Security.Claims;
using System.Text.Json;
using System.Text.RegularExpressions;
using GymTracker.Api.Ai;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace GymTracker.Api.Endpoints;

public static partial class CoachLoggingDraftEndpoints
{
    private const int MaxImportWorkouts = 7;
    private static readonly string[] ImportDateFormats = ["d.M.yyyy", "yyyy-MM-dd"];

    [GeneratedRegex(@"^(\d{1,2}\.\d{1,2}\.\d{4}|\d{4}-\d{2}-\d{2})(?:\s*:\s*|\s+|$)(.*)$")]
    private static partial Regex ImportHeading();

    public static async Task<IResult> GenerateHistoryImportAsync(
        CoachLoggingHistoryImportRequest request,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        IAiProviderAdapter ai,
        IOptions<AiProviderOptions> aiOptions,
        TimeProvider clock,
        CancellationToken token)
    {
        var text = request.Text?.Trim() ?? "";
        var maxLength = aiOptions.Value.MaxInputCharacters;
        if (text.Length > maxLength)
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Split your notes into shorter imports."));
        }

        var latestDate = DateOnly.FromDateTime(clock.GetUtcNow().AddHours(14).UtcDateTime);
        var blocks = new Dictionary<DateOnly, List<string>>();
        List<string>? current = null;
        foreach (var rawLine in text.Split('\n', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries))
        {
            var line = rawLine;
            var match = ImportHeading().Match(line);
            if (match.Success)
            {
                if (!DateOnly.TryParseExact(match.Groups[1].Value, ImportDateFormats,
                        CultureInfo.InvariantCulture, DateTimeStyles.None, out var date) || date > latestDate)
                {
                    return TypedResults.BadRequest(new ApiErrorResponse("Use valid workout dates, up to today."));
                }

                current = [];
                if (!blocks.TryAdd(date, current))
                {
                    return TypedResults.BadRequest(new ApiErrorResponse("Put all exercises for a date under one heading."));
                }

                line = match.Groups[2].Value.Trim();
            }

            if (current is null)
            {
                return TypedResults.BadRequest(new ApiErrorResponse("Start each workout with a date in DD.MM.YYYY or YYYY-MM-DD format."));
            }

            if (line.Length != 0)
            {
                current.Add(line);
            }
        }

        if (blocks.Count is 0 or > MaxImportWorkouts || blocks.Values.Any(lines => lines.Count == 0))
        {
            return TypedResults.BadRequest(new ApiErrorResponse($"Enter up to {MaxImportWorkouts} dates, with workout details under each date."));
        }

        var notes = blocks.ToDictionary(
            block => block.Key.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            block => string.Join('\n', block.Value),
            StringComparer.Ordinal);
        var prompt = JsonSerializer.Serialize(notes.Select(note => new { date = note.Key, note = note.Value }), PromptJson);
        if (prompt.Length > maxLength)
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Split your notes into shorter imports."));
        }

        if (!ai.IsConfigured)
        {
            return TypedResults.Json(new ApiErrorResponse("AI coach is not configured yet."),
                statusCode: StatusCodes.Status503ServiceUnavailable);
        }

        var uid = principal.GetFirebaseUid()!;
        var catalogue = await ReadLoggingCatalogueAsync(db, uid, token);
        var targets = string.Join(", ", ExerciseTargets.All.Select(t => $"{t.Id} ({t.Label})"));
        var exercises = string.Join('\n', catalogue.Select(e => $"{e.Id}|{e.Name}|{e.Category}|{e.PrimaryTargetId}"));
        var instruction = $"""
            {CoachPrompts.LoggingHistoryImport}

            Canonical muscle targets: {targets}
            Accessible catalogue (id|name|category|targetId):
            {exercises}
            """;
        var result = await ai.GenerateStructuredAsync<CoachLoggingHistoryImportModelOutput>(
            new AiStructuredRequest("CoachLoggingHistoryImport", uid, instruction, prompt),
            output => ValidateHistoryImport(output, notes), token);
        if (!result.IsSuccess || result.Proposal is null)
        {
            return TypedResults.Json(new ApiErrorResponse(result.ErrorMessage ?? "Could not prepare workout history for review."),
                statusCode: AiAdapterEndpoints.GetAiFailureStatus(result.FailureReason));
        }

        var byDate = result.Proposal.Workouts.ToDictionary(workout => workout.Date, StringComparer.Ordinal);
        var byId = catalogue.ToDictionary(exercise => exercise.Id, StringComparer.Ordinal);
        var workouts = blocks.Keys.Select(date =>
        {
            var iso = date.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
            var workout = byDate[iso];
            var name = workout.Name.Trim();
            var draft = BuildVerifiedDraftResponse(
                new CoachLoggingDraftModelOutput("ready", name, workout.ClarificationQuestion, null, [], workout.Entries),
                $"{iso}\n{notes[iso]}", date, [], catalogue, byId, result.Provider, result.ModelId, result.LatencyMs);
            return new { name, draft };
        }).ToArray();
        return TypedResults.Ok(new { workouts });
    }

    private static string? ValidateHistoryImport(
        CoachLoggingHistoryImportModelOutput output, IReadOnlyDictionary<string, string> notes)
    {
        if (output.Workouts is null || output.Workouts.Count != notes.Count)
        {
            return "The response must include each supplied workout date.";
        }

        var dates = new HashSet<string>(notes.Keys, StringComparer.Ordinal);
        foreach (var workout in output.Workouts)
        {
            if (workout is null || !dates.Remove(workout.Date) || string.IsNullOrWhiteSpace(workout.Name) ||
                workout.Name.Length > 80 || workout.Entries is null || workout.Entries.Count > 50 ||
                workout.Entries.Any(entry => entry is null))
            {
                return "The response contained an invalid workout draft.";
            }
        }

        return null;
    }

    private static Task<List<Exercise>> ReadLoggingCatalogueAsync(GymTrackerDbContext db, string uid, CancellationToken token) =>
        db.Exercises.AsNoTracking()
            .Where(e => e.IsSelectable && (e.OwnerUid == null || e.OwnerUid == uid))
            .OrderBy(e => e.OwnerUid == null ? 0 : 1)
            .ThenBy(e => e.Name)
            .ThenBy(e => e.Id)
            .ToListAsync(token);
}

public sealed record CoachLoggingHistoryImportRequest(string? Text);

internal sealed record CoachLoggingHistoryImportModelOutput(IReadOnlyList<CoachLoggingHistoryWorkout> Workouts);

internal sealed record CoachLoggingHistoryWorkout(
    string Date, string Name, string? ClarificationQuestion, IReadOnlyList<CoachLoggingDraftModelEntry> Entries);
