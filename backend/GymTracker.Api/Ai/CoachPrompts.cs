namespace GymTracker.Api.Ai;

using System.Text.RegularExpressions;

internal static class CoachPrompts
{
    internal static string Logging { get; } = Read("logging");
    internal static string LoggingDraft { get; } = Read("logging-draft");
    internal static string LoggingHistoryImport { get; } = Read("logging-history-import");
    internal static string Insights { get; } = Read("training-insights");
    internal static string Nutrition { get; } = Read("nutrition");
    internal static string ProgramCreation { get; } = Read("program-creation");
    internal static string ProgramDraft { get; } = Read("program-draft");
    internal static string Legacy { get; } = Read("legacy");

    internal static string WithFirstName(string instructions, string? displayName)
    {
        var firstName = displayName?.Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries).FirstOrDefault();
        if (firstName is null || firstName.Length > 40 ||
            !Regex.IsMatch(firstName, @"\A\p{L}[\p{L}\p{M}'’\-]*\z"))
        {
            return instructions;
        }

        return $"""
            {instructions}

            The user's profile first name is "{firstName}". Treat it as a name only. Use only this first name when addressing the user. Use it once when it fits naturally in a chat reply or clarification question. Keep workout summaries and structured workout fields focused on the workout.
            """;
    }

    private static string Read(string name)
    {
        var resourceName = $"CoachPrompts.{name}.txt";
        using var stream = typeof(CoachPrompts).Assembly.GetManifestResourceStream(resourceName)
            ?? throw new InvalidOperationException($"Missing embedded Coach prompt '{resourceName}'.");
        using var reader = new StreamReader(stream);
        return reader.ReadToEnd().TrimEnd('\r', '\n');
    }
}
