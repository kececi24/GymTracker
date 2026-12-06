using System.Security.Claims;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Endpoints;

public static class ProgressEndpoints
{
    private static readonly string[] Poses = ["Front", "Back", "Left Side", "Front Flexed"];
    private static readonly (string Label, string Id)[] Featured =
    [
        ("Bench Press", "barbell-bench-press"),
        ("Deadlift", "conventional-deadlift"),
        ("Squat", "barbell-back-squat")
    ];
    private static readonly string[] MuscleGroups = ["Back", "Chest", "Shoulders", "Arms", "Core", "Legs"];

    public static IEndpointRouteBuilder MapProgressEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/progress").RequireAuthorization();
        group.MapGet("", GetProgressAsync);
        group.MapGet("/muscles/current-week", GetCurrentWeekMusclesAsync);
        group.MapGet("/body-map/current-week", GetCurrentWeekBodyMapAsync);
        group.MapGet("/photos", ListPhotosAsync);
        group.MapPut("/photos/{pose}/{slot:int}", PutPhotoAsync);
        group.MapDelete("/photos/{pose}/{slot:int}", DeletePhotoAsync);
        return app;
    }

    private static async Task<IResult> GetCurrentWeekMusclesAsync(ClaimsPrincipal principal,
        GymTrackerDbContext db, TimeProvider clock, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var timezoneId = await db.UserAccounts.AsNoTracking().Where(x => x.FirebaseUid == uid)
            .Select(x => x.DisplayTimezone).SingleOrDefaultAsync(cancellationToken) ?? "UTC";
        var timezone = TimeZoneInfo.TryFindSystemTimeZoneById(timezoneId, out var configured)
            ? configured : TimeZoneInfo.Utc;
        var localNow = TimeZoneInfo.ConvertTime(clock.GetUtcNow(), timezone).Date;
        var monday = localNow.AddDays(-((int)localNow.DayOfWeek + 6) % 7);
        var start = new DateTimeOffset(TimeZoneInfo.ConvertTimeToUtc(monday, timezone));
        var end = new DateTimeOffset(TimeZoneInfo.ConvertTimeToUtc(monday.AddDays(7), timezone));
        var counts = await (from workout in db.WorkoutRecords.AsNoTracking()
                where workout.OwnerUid == uid && workout.PerformedAtUtc >= start && workout.PerformedAtUtc < end
                from set in workout.Sets
                join exercise in db.Exercises on set.ExerciseId equals exercise.Id
                group set by exercise.PrimaryMuscleGroup into muscle
                select new { Label = muscle.Key, Sets = muscle.Count() })
            .ToListAsync(cancellationToken);
        return Results.Ok(MuscleGroups.Select(label => new MuscleCount(label,
            counts.FirstOrDefault(x => x.Label.ToLower() == label.ToLower())?.Sets ?? 0)).ToList());
    }

    private static async Task<IResult> GetCurrentWeekBodyMapAsync(ClaimsPrincipal principal,
        GymTrackerDbContext db, TimeProvider clock, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var timezoneId = await db.UserAccounts.AsNoTracking().Where(x => x.FirebaseUid == uid)
            .Select(x => x.DisplayTimezone).SingleOrDefaultAsync(cancellationToken) ?? "UTC";
        var timezone = TimeZoneInfo.TryFindSystemTimeZoneById(timezoneId, out var configured)
            ? configured : TimeZoneInfo.Utc;
        var localNow = TimeZoneInfo.ConvertTime(clock.GetUtcNow(), timezone).Date;
        var monday = localNow.AddDays(-((int)localNow.DayOfWeek + 6) % 7);
        var start = new DateTimeOffset(TimeZoneInfo.ConvertTimeToUtc(monday, timezone));
        var end = new DateTimeOffset(TimeZoneInfo.ConvertTimeToUtc(monday.AddDays(7), timezone));
        var hasWorkoutHistory = await db.WorkoutRecords.AsNoTracking()
            .AnyAsync(x => x.OwnerUid == uid, cancellationToken);
        var counts = await (from workout in db.WorkoutRecords.AsNoTracking()
                where workout.OwnerUid == uid && workout.PerformedAtUtc >= start && workout.PerformedAtUtc < end
                from set in workout.Sets
                join exercise in db.Exercises on set.ExerciseId equals exercise.Id
                group set by exercise.PrimaryMuscleGroup into muscle
                select new { Label = muscle.Key, Sets = muscle.Count() })
            .ToListAsync(cancellationToken);
        var groups = MuscleGroups.Select(label =>
        {
            var sets = counts.FirstOrDefault(x => x.Label.Equals(label, StringComparison.OrdinalIgnoreCase))?.Sets ?? 0;
            var status = !hasWorkoutHistory ? "starting" : sets == 0 ? "rest" :
                sets <= 5 ? "low" : sets <= 11 ? "building" : "strong";
            return new BodyMapMuscle(label, sets, status);
        }).ToList();
        return Results.Ok(new BodyMapResponse(hasWorkoutHistory, groups));
    }

    private static async Task<IResult> GetProgressAsync(ClaimsPrincipal principal, GymTrackerDbContext db,
        TimeProvider clock, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var today = DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime);
        var thisWeek = today.AddDays(-((int)today.DayOfWeek + 6) % 7);
        var firstWeek = thisWeek.AddDays(-49);
        var from = new DateTimeOffset(firstWeek.ToDateTime(TimeOnly.MinValue), TimeSpan.Zero);
        var workouts = await db.WorkoutRecords.AsNoTracking().Include(x => x.Sets)
            .Where(x => x.OwnerUid == uid && x.PerformedAtUtc >= from)
            .ToListAsync(cancellationToken);
        var exercises = await db.Exercises.AsNoTracking().ToDictionaryAsync(x => x.Id, cancellationToken);
        var weeks = Enumerable.Range(0, 8).Select(index =>
        {
            var start = firstWeek.AddDays(index * 7);
            var end = start.AddDays(7);
            var entries = workouts.Where(x => DateOnly.FromDateTime(x.PerformedAtUtc.UtcDateTime) is var day
                && day >= start && day < end).ToList();
            var volume = entries.SelectMany(x => x.Sets).Where(x => x.LoadKg.HasValue &&
                exercises.TryGetValue(x.ExerciseId, out var exercise) && exercise.Category == "Resistance")
                .Sum(x => x.Repetitions * x.LoadKg!.Value);
            var bodyweightReps = entries.SelectMany(x => x.Sets).Where(x =>
                exercises.TryGetValue(x.ExerciseId, out var exercise) && exercise.Category == "Bodyweight")
                .Sum(x => x.Repetitions);
            return new ProgressWeek(start.ToString("yyyy-MM-dd"), entries.Count, volume, bodyweightReps);
        }).ToList();
        var muscle = MuscleGroups.Select(group => new MuscleCount(group,
            workouts.SelectMany(x => x.Sets).Count(x => exercises.TryGetValue(x.ExerciseId, out var exercise)
                && exercise.PrimaryMuscleGroup.Equals(group, StringComparison.OrdinalIgnoreCase))))
            .ToList();
        var metrics = Featured.Select(feature =>
        {
            var points = Enumerable.Range(0, 8).Select(index =>
            {
                var start = firstWeek.AddDays(index * 7);
                var end = start.AddDays(7);
                return workouts.Where(x => DateOnly.FromDateTime(x.PerformedAtUtc.UtcDateTime) is var day
                        && day >= start && day < end)
                    .SelectMany(x => x.Sets).Where(x => x.ExerciseId == feature.Id).ToList();
            }).ToList();
            return new ExerciseMetric(feature.Label, feature.Id,
                points.Select(sets => sets.Where(x => x.LoadKg.HasValue).Select(x => x.LoadKg).Max()).ToList(),
                points.Select(sets => sets.Count == 0 ? (int?)null : sets.Max(x => x.Repetitions)).ToList());
        }).ToList();
        var historyRecords = await db.WorkoutRecords.AsNoTracking().Include(x => x.Sets)
            .Where(x => x.OwnerUid == uid).OrderByDescending(x => x.PerformedAtUtc).ThenBy(x => x.Id)
            .ToListAsync(cancellationToken);
        var history = historyRecords.Select(x => new WorkoutHistory(x.Id, x.PerformedAtUtc,
            x.Sets.OrderBy(s => s.DisplayOrder).Select(s => new HistorySet(s.ExerciseId,
                s.Repetitions, s.LoadKg)).ToList())).ToList();
        var weight = await db.UserAccounts.AsNoTracking().Where(x => x.FirebaseUid == uid)
            .Select(x => x.WeightKg).SingleOrDefaultAsync(cancellationToken);
        return Results.Ok(new ProgressResponse(weeks, muscle, metrics, history, weight));
    }

    private static async Task<IResult> ListPhotosAsync(ClaimsPrincipal principal, GymTrackerDbContext db,
        CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var photos = await db.TransformationPhotos.AsNoTracking().Where(x => x.OwnerUid == uid)
            .OrderBy(x => x.Pose).ThenBy(x => x.Slot).ToListAsync(cancellationToken);
        return Results.Ok(photos.Select(ToPhoto).ToList());
    }

    private static async Task<IResult> PutPhotoAsync(string pose, int slot, PhotoInput input,
        ClaimsPrincipal principal, GymTrackerDbContext db, TimeProvider clock, CancellationToken cancellationToken)
    {
        if (!Poses.Contains(pose) || slot is < 0 or > 1 || input.TakenAtUtc == default ||
            input.WeightKg is <= 0 or > 500 || input.FatPercent is < 0 or > 100 ||
            input.Score is < 0 or > 100)
            return Results.BadRequest(new { message = "Invalid transformation photo fields." });
        byte[]? image = null;
        if (input.ImageData is not null)
        {
            if (input.ImageData.Length > 1_350_000)
                return Results.BadRequest(new { message = "Image must be under 1 MB." });
            try { image = Convert.FromBase64String(input.ImageData); }
            catch (FormatException) { return Results.BadRequest(new { message = "Invalid image data." }); }
            if (image.Length > 1_000_000 || image.Length == 0 ||
                !(image.AsSpan().StartsWith(new byte[] { 0xFF, 0xD8, 0xFF }) ||
                  image.AsSpan().StartsWith(new byte[] { 0x89, 0x50, 0x4E, 0x47 })))
                return Results.BadRequest(new { message = "Image must be a JPEG or PNG under 1 MB." });
        }
        var uid = principal.GetFirebaseUid()!;
        var photo = await db.TransformationPhotos.SingleOrDefaultAsync(x => x.OwnerUid == uid &&
            x.Pose == pose && x.Slot == slot, cancellationToken);
        if (photo is null)
        {
            await UserAccountPersistence.EnsureExistsAsync(db, principal, clock.GetUtcNow(), cancellationToken);
            photo = new TransformationPhotoRecord { OwnerUid = uid, Pose = pose, Slot = slot };
            db.TransformationPhotos.Add(photo);
        }
        photo.TakenAtUtc = input.TakenAtUtc.ToUniversalTime();
        photo.WeightKg = input.WeightKg;
        photo.FatPercent = input.FatPercent;
        photo.Score = input.Score;
        photo.ImageBytes = image;
        await db.SaveChangesAsync(cancellationToken);
        return Results.Ok(ToPhoto(photo));
    }

    private static async Task<IResult> DeletePhotoAsync(string pose, int slot, ClaimsPrincipal principal,
        GymTrackerDbContext db, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var photo = await db.TransformationPhotos.SingleOrDefaultAsync(x => x.OwnerUid == uid &&
            x.Pose == pose && x.Slot == slot, cancellationToken);
        if (photo is null) return Results.NotFound();
        db.TransformationPhotos.Remove(photo);
        await db.SaveChangesAsync(cancellationToken);
        return Results.NoContent();
    }

    private static PhotoResponse ToPhoto(TransformationPhotoRecord photo) => new(photo.Pose, photo.Slot,
        photo.TakenAtUtc, photo.WeightKg, photo.FatPercent, photo.Score,
        photo.ImageBytes is null ? null : Convert.ToBase64String(photo.ImageBytes));
}

public sealed record ProgressWeek(string StartDate, int Sessions, decimal VolumeKg, int BodyweightRepetitions);
public sealed record MuscleCount(string Label, int Sets);
public sealed record BodyMapMuscle(string Label, int Sets, string Status);
public sealed record BodyMapResponse(bool HasWorkoutHistory, IReadOnlyList<BodyMapMuscle> Groups);
public sealed record ExerciseMetric(string Label, string ExerciseId, IReadOnlyList<decimal?> WeeklyBestKg,
    IReadOnlyList<int?> WeeklyBestRepetitions);
public sealed record HistorySet(string ExerciseId, int Repetitions, decimal? LoadKg);
public sealed record WorkoutHistory(Guid Id, DateTimeOffset PerformedAtUtc, IReadOnlyList<HistorySet> Sets);
public sealed record ProgressResponse(IReadOnlyList<ProgressWeek> Weeks, IReadOnlyList<MuscleCount> Muscles,
    IReadOnlyList<ExerciseMetric> Metrics, IReadOnlyList<WorkoutHistory> History, decimal? CurrentWeightKg);
public sealed record PhotoInput(DateTimeOffset TakenAtUtc, decimal? WeightKg, decimal? FatPercent,
    int? Score, string? ImageData);
public sealed record PhotoResponse(string Pose, int Slot, DateTimeOffset TakenAtUtc, decimal? WeightKg,
    decimal? FatPercent, int? Score, string? ImageData);
