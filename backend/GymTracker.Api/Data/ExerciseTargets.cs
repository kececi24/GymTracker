namespace GymTracker.Api.Data;

public sealed record ExerciseTarget(string Id, string Label);

public static class ExerciseTargets
{
    public static IReadOnlyList<ExerciseTarget> All { get; } =
    [
        new("neck", "Neck"),
        new("trapezius", "Trapezius"),
        new("shoulder", "Shoulder"),
        new("chest", "Chest"),
        new("back-wing", "Back / Wing"),
        new("erector-spinae", "Erector Spinae"),
        new("biceps", "Biceps"),
        new("triceps", "Triceps"),
        new("forearm", "Forearm"),
        new("abs-core", "Abs / Core"),
        new("leg", "Leg"),
        new("calf", "Calf"),
        new("hips", "Hips"),
        new("cardio", "Cardio"),
        new("full-body", "Full Body")
    ];

    private static readonly IReadOnlyDictionary<string, ExerciseTarget> ById = All.ToDictionary(target => target.Id);

    public static ExerciseTarget? Find(string? id) =>
        id is null ? null : ById.GetValueOrDefault(id);
}
