namespace GymTracker.Api.Ai;

internal static class CoachPrompts
{
    internal static string Logging { get; } = Read("logging");
    internal static string LoggingDraft { get; } = Read("logging-draft");
    internal static string Insights { get; } = Read("training-insights");
    internal static string Nutrition { get; } = Read("nutrition");
    internal static string ProgramCreation { get; } = Read("program-creation");
    internal static string Legacy { get; } = Read("legacy");

    private static string Read(string name)
    {
        var resourceName = $"CoachPrompts.{name}.txt";
        using var stream = typeof(CoachPrompts).Assembly.GetManifestResourceStream(resourceName)
            ?? throw new InvalidOperationException($"Missing embedded Coach prompt '{resourceName}'.");
        using var reader = new StreamReader(stream);
        return reader.ReadToEnd().TrimEnd('\r', '\n');
    }
}
