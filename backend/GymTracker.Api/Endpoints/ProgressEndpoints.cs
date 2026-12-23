using System.Globalization;
using System.Security.Claims;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Endpoints;

public static class ProgressEndpoints
{
    private static readonly string[] Poses = ["Front", "Back", "Left Side", "Front Flexed"];

    public static IEndpointRouteBuilder MapProgressEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/progress").RequireAuthorization();
        group.MapGet("", GetProgressAsync);
        group.MapGet("/muscles/current-week", GetCurrentWeekMusclesAsync);
        group.MapGet("/body-map/current-week", GetCurrentWeekBodyMapAsync);
        group.MapGet("/home-summary", GetHomeSummaryAsync);
        group.MapGet("/photos", ListPhotosAsync);
        group.MapPut("/photos/{pose}/{slot:int}", PutPhotoAsync);
        group.MapDelete("/photos/{pose}/{slot:int}", DeletePhotoAsync);
        return app;
    }

    public static TimeZoneInfo ResolveTimezone(string? timezoneId)
    {
        if (string.IsNullOrWhiteSpace(timezoneId))
            return TimeZoneInfo.Utc;
        return TimeZoneInfo.TryFindSystemTimeZoneById(timezoneId.Trim(), out var configured)
            ? configured
            : TimeZoneInfo.Utc;
    }

    public static DateTimeOffset ToUtcStart(DateTime localDate, TimeZoneInfo timezone)
    {
        var unspecified = DateTime.SpecifyKind(localDate.Date, DateTimeKind.Unspecified);
        if (timezone.IsInvalidTime(unspecified))
        {
            var candidate = unspecified;
            for (var minute = 0; minute < 24 * 60 && timezone.IsInvalidTime(candidate); minute++)
                candidate = candidate.AddMinutes(1);
            return new DateTimeOffset(TimeZoneInfo.ConvertTimeToUtc(candidate, timezone), TimeSpan.Zero);
        }

        if (timezone.IsAmbiguousTime(unspecified))
        {
            var earliestOffset = timezone.GetAmbiguousTimeOffsets(unspecified).Max();
            return new DateTimeOffset(unspecified, earliestOffset).ToUniversalTime();
        }

        return new DateTimeOffset(TimeZoneInfo.ConvertTimeToUtc(unspecified, timezone), TimeSpan.Zero);
    }

    private static async Task<IResult> GetCurrentWeekMusclesAsync(ClaimsPrincipal principal,
        GymTrackerDbContext db, TimeProvider clock, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var account = await db.UserAccounts.AsNoTracking().Where(x => x.FirebaseUid == uid)
            .Select(x => new { x.DisplayTimezone, x.CreatedAtUtc })
            .SingleOrDefaultAsync(cancellationToken);
        var timezone = ResolveTimezone(account?.DisplayTimezone);
        var nowUtc = clock.GetUtcNow();
        var localNow = TimeZoneInfo.ConvertTime(nowUtc, timezone).Date;
        var monday = localNow.AddDays(-(((int)localNow.DayOfWeek + 6) % 7));
        var start = ToUtcStart(monday, timezone);
        var end = ToUtcStart(monday.AddDays(7), timezone);
        var counts = await (from workout in db.WorkoutRecords.AsNoTracking()
                            where workout.OwnerUid == uid
                                && workout.PerformedAtUtc >= start
                                && workout.PerformedAtUtc < end
                                && workout.PerformedAtUtc <= nowUtc
                            from set in workout.Sets
                            join exercise in db.Exercises on set.ExerciseId equals exercise.Id
                            where exercise.OwnerUid == null || exercise.OwnerUid == uid
                            group set by exercise.PrimaryTargetId into muscle
                            select new { Id = muscle.Key, Sets = muscle.Count() })
            .ToListAsync(cancellationToken);
        return Results.Ok(ExerciseTargets.All.Select(target => new MuscleCount(target.Label,
            counts.FirstOrDefault(x => x.Id == target.Id)?.Sets ?? 0, target.Id)).ToList());
    }

    private static async Task<IResult> GetCurrentWeekBodyMapAsync(ClaimsPrincipal principal,
        GymTrackerDbContext db, TimeProvider clock, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var account = await db.UserAccounts.AsNoTracking().Where(x => x.FirebaseUid == uid)
            .Select(x => new { x.DisplayTimezone, x.CreatedAtUtc })
            .SingleOrDefaultAsync(cancellationToken);
        var timezone = ResolveTimezone(account?.DisplayTimezone);
        var nowUtc = clock.GetUtcNow();
        var localNow = TimeZoneInfo.ConvertTime(nowUtc, timezone).Date;
        var monday = localNow.AddDays(-(((int)localNow.DayOfWeek + 6) % 7));
        var start = ToUtcStart(monday, timezone);
        var end = ToUtcStart(monday.AddDays(7), timezone);
        var hasWorkoutHistory = await db.WorkoutRecords.AsNoTracking()
            .AnyAsync(x => x.OwnerUid == uid && x.PerformedAtUtc <= nowUtc, cancellationToken);
        var counts = await (from workout in db.WorkoutRecords.AsNoTracking()
                            where workout.OwnerUid == uid
                                && workout.PerformedAtUtc >= start
                                && workout.PerformedAtUtc < end
                                && workout.PerformedAtUtc <= nowUtc
                            from set in workout.Sets
                            join exercise in db.Exercises on set.ExerciseId equals exercise.Id
                            where exercise.OwnerUid == null || exercise.OwnerUid == uid
                            group set by exercise.PrimaryTargetId into muscle
                            select new { Id = muscle.Key, Sets = muscle.Count() })
            .ToListAsync(cancellationToken);
        var groups = ExerciseTargets.All.Select(target =>
        {
            var sets = counts.FirstOrDefault(x => x.Id == target.Id)?.Sets ?? 0;
            var status = !hasWorkoutHistory ? "starting" : sets == 0 ? "rest" :
                sets <= 5 ? "low" : sets <= 11 ? "building" : "strong";
            return new BodyMapMuscle(target.Label, sets, status, target.Id);
        }).ToList();
        return Results.Ok(new BodyMapResponse(hasWorkoutHistory, groups));
    }

    private static async Task<IResult> GetHomeSummaryAsync(ClaimsPrincipal principal,
        GymTrackerDbContext db, TimeProvider clock, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var account = await db.UserAccounts.AsNoTracking().Where(x => x.FirebaseUid == uid)
            .Select(x => new { x.DisplayTimezone, x.CreatedAtUtc })
            .SingleOrDefaultAsync(cancellationToken);
        var timezone = ResolveTimezone(account?.DisplayTimezone);

        var nowUtc = clock.GetUtcNow();
        var localNow = TimeZoneInfo.ConvertTime(nowUtc, timezone).Date;
        var todayDate = DateOnly.FromDateTime(localNow);
        var thisMondayDate = todayDate.AddDays(-(((int)todayDate.DayOfWeek + 6) % 7));
        var prevMondayDate = thisMondayDate.AddDays(-7);
        var firstTrendMonday = thisMondayDate.AddDays(-49);

        var workouts = await db.WorkoutRecords.AsNoTracking().Include(x => x.Sets)
            .Where(x => x.OwnerUid == uid && x.PerformedAtUtc <= nowUtc)
            .OrderByDescending(x => x.PerformedAtUtc)
            .ThenBy(x => x.Id)
            .ToListAsync(cancellationToken);
        var exercises = await ReadUsedExercisesAsync(db, uid, workouts, cancellationToken);

        var hasWorkoutHistory = workouts.Count > 0;
        var localWorkouts = workouts.Select(w => (
            Workout: w,
            LocalDay: DateOnly.FromDateTime(TimeZoneInfo.ConvertTime(w.PerformedAtUtc, timezone).Date)
        )).ToList();

        // 1. Body map (current Monday-Sunday week in profile display timezone)
        var currentWeekWorkouts = localWorkouts
            .Where(x => x.LocalDay >= thisMondayDate && x.LocalDay < thisMondayDate.AddDays(7))
            .ToList();
        var previousWeekWorkouts = localWorkouts
            .Where(x => x.LocalDay >= prevMondayDate && x.LocalDay < thisMondayDate)
            .ToList();

        var bodyMapGroups = ExerciseTargets.All.Select(target =>
        {
            var sets = currentWeekWorkouts
                .SelectMany(x => x.Workout.Sets)
                .Count(s => exercises.TryGetValue(s.ExerciseId, out var ex)
                    && ex.PrimaryTargetId == target.Id);
            var status = !hasWorkoutHistory ? "starting" : sets == 0 ? "rest" :
                sets <= 5 ? "low" : sets <= 11 ? "building" : "strong";
            return new BodyMapMuscle(target.Label, sets, status, target.Id);
        }).ToList();
        var previousWeekGroups = ExerciseTargets.All.Select(target =>
        {
            var sets = previousWeekWorkouts
                .SelectMany(x => x.Workout.Sets)
                .Count(s => exercises.TryGetValue(s.ExerciseId, out var ex)
                    && ex.PrimaryTargetId == target.Id);
            var status = !hasWorkoutHistory ? "starting" : sets == 0 ? "rest" :
                sets <= 5 ? "low" : sets <= 11 ? "building" : "strong";
            return new BodyMapMuscle(target.Label, sets, status, target.Id);
        }).ToList();
        var bodyMap = new BodyMapResponse(hasWorkoutHistory, bodyMapGroups, previousWeekGroups);

        // 2. Weekly summary + daily Mon-Sun activity + 8-week volume trend
        decimal VolumeOf(IEnumerable<WorkoutRecord> list) => list
            .SelectMany(w => w.Sets)
            .Where(s => s.LoadKg.HasValue && exercises.TryGetValue(s.ExerciseId, out var ex) && ex.Category == "Resistance")
            .Sum(s => s.Repetitions * s.LoadKg!.Value);

        int BodyweightRepsOf(IEnumerable<WorkoutRecord> list) => list
            .SelectMany(w => w.Sets)
            .Where(s => exercises.TryGetValue(s.ExerciseId, out var ex) && ex.Category == "Bodyweight")
            .Sum(s => s.Repetitions);

        var currentRecords = currentWeekWorkouts.Select(x => x.Workout).ToList();
        var previousRecords = previousWeekWorkouts.Select(x => x.Workout).ToList();

        string[] dayLabels = ["M", "T", "W", "T", "F", "S", "S"];
        var dailyActivity = Enumerable.Range(0, 7).Select(offset =>
        {
            var day = thisMondayDate.AddDays(offset);
            var entries = currentWeekWorkouts.Where(x => x.LocalDay == day).Select(x => x.Workout).ToList();
            var sets = entries.Sum(w => w.Sets.Count);
            var reps = entries.SelectMany(w => w.Sets).Sum(s => s.Repetitions);
            return new HomeDailyActivity(dayLabels[offset], sets, reps, entries.Count, day == todayDate);
        }).ToList();

        var weeklyTrend = Enumerable.Range(0, 8).Select(index =>
        {
            var start = firstTrendMonday.AddDays(index * 7);
            var end = start.AddDays(7);
            var entries = localWorkouts
                .Where(x => x.LocalDay >= start && x.LocalDay < end)
                .Select(x => x.Workout)
                .ToList();
            return new HomeWeeklyTrendPoint(
                StartDate: start.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
                VolumeKg: VolumeOf(entries),
                BodyweightReps: BodyweightRepsOf(entries),
                Sessions: entries.Count,
                Sets: entries.Sum(w => w.Sets.Count));
        }).ToList();

        var weeklyVolumeTrend = weeklyTrend.Select(x => x.VolumeKg).ToList();
        var weeklyBodyweightTrend = weeklyTrend.Select(x => x.BodyweightReps).ToList();

        var weeklySummary = new HomeWeeklySummary(
            Sessions: currentRecords.Count,
            PreviousSessions: previousRecords.Count,
            TotalSets: currentRecords.Sum(w => w.Sets.Count),
            PreviousTotalSets: previousRecords.Sum(w => w.Sets.Count),
            TotalReps: currentRecords.SelectMany(w => w.Sets).Sum(s => s.Repetitions),
            PreviousTotalReps: previousRecords.SelectMany(w => w.Sets).Sum(s => s.Repetitions),
            VolumeKg: VolumeOf(currentRecords),
            PreviousVolumeKg: VolumeOf(previousRecords),
            BodyweightReps: BodyweightRepsOf(currentRecords),
            PreviousBodyweightReps: BodyweightRepsOf(previousRecords),
            DailyActivity: dailyActivity,
            WeeklyVolumeTrend: weeklyVolumeTrend,
            WeeklyBodyweightTrend: weeklyBodyweightTrend,
            WeeklyTrend: weeklyTrend);

        // 3. Real consistency (current streak, best streak, last 30 days)
        var workoutDaySet = localWorkouts.Select(x => x.LocalDay).ToHashSet();
        var orderedDays = workoutDaySet.OrderBy(d => d).ToList();
        var (currentStreak, bestStreak) = ComputeStreaks(orderedDays, todayDate);

        var last30Start = todayDate.AddDays(-29);
        var last30Days = Enumerable.Range(0, 30)
            .Select(offset => workoutDaySet.Contains(last30Start.AddDays(offset)))
            .ToList();
        var sessionsLast30Days = localWorkouts.Count(x => x.LocalDay >= last30Start && x.LocalDay <= todayDate);

        var journeyStartDate = account is not null
            ? DateOnly.FromDateTime(TimeZoneInfo.ConvertTime(account.CreatedAtUtc, timezone).Date)
            : todayDate;
        if (orderedDays.Count > 0 && orderedDays[0] < journeyStartDate)
        {
            journeyStartDate = orderedDays[0];
        }
        if (journeyStartDate > todayDate)
        {
            journeyStartDate = todayDate;
        }
        var daysSinceStart = Math.Max(1, todayDate.DayNumber - journeyStartDate.DayNumber + 1);

        var consistency = new HomeConsistency(
            CurrentStreakDays: currentStreak,
            BestStreakDays: bestStreak,
            SessionsLast30Days: sessionsLast30Days,
            SessionsThisWeek: currentRecords.Count,
            SessionsLastWeek: previousRecords.Count,
            Last30Days: last30Days,
            DaysSinceStart: daysSinceStart);

        // 4. Today's workout or recent active program fallback
        var todayStartUtc = ToUtcStart(localNow, timezone);
        var todayEndUtc = ToUtcStart(localNow.AddDays(1), timezone);
        var todayScheduled = await db.ScheduledSessions.AsNoTracking()
            .Where(s => s.OwnerUid == uid && s.CancelledAtUtc == null
                && s.StartAtUtc >= todayStartUtc && s.StartAtUtc < todayEndUtc)
            .OrderBy(s => s.StartAtUtc)
            .ToListAsync(cancellationToken);

        HomeTodaySession? todaySession = null;
        var chosenSession = todayScheduled.FirstOrDefault(s => s.CompletedWorkoutId is null)
            ?? todayScheduled.LastOrDefault();

        if (chosenSession is not null)
        {
            ProgramVersion? version = chosenSession.ProgramVersionId is Guid versionId
                ? await db.ProgramVersions.AsNoTracking().Include(v => v.Exercises)
                    .SingleOrDefaultAsync(v => v.Id == versionId, cancellationToken)
                : null;
            var sessionExercises = version?.Exercises
                .OrderBy(e => e.DisplayOrder)
                .Select(e => new HomePlannedExercise(
                    e.ExerciseId,
                    exercises.TryGetValue(e.ExerciseId, out var ex) ? ex.Name : e.ExerciseId,
                    e.TargetSets,
                    e.TargetReps,
                    e.TargetLoadKg))
                .ToList() ?? [];

            var completedWorkout = chosenSession.CompletedWorkoutId is Guid workoutId
                ? workouts.FirstOrDefault(w => w.Id == workoutId)
                : null;
            var localStart = TimeZoneInfo.ConvertTime(chosenSession.StartAtUtc, timezone)
                .DateTime.ToString("yyyy-MM-ddTHH:mm:ss");

            todaySession = new HomeTodaySession(
                Source: chosenSession.CompletedWorkoutId is null ? "scheduled" : "completed",
                SessionId: chosenSession.Id,
                ProgramId: version?.ProgramId,
                ProgramVersionId: chosenSession.ProgramVersionId,
                ProgramName: version?.Name ?? "Planned Workout",
                LocalStart: localStart,
                CompletedWorkoutId: chosenSession.CompletedWorkoutId,
                CompletedSets: completedWorkout?.Sets.Count ?? 0,
                CompletedVolumeKg: completedWorkout is null ? 0 : VolumeOf([completedWorkout]),
                Exercises: sessionExercises);
        }
        else
        {
            var latestProgram = await db.TrainingPrograms.AsNoTracking()
                .Where(p => p.OwnerUid == uid && !p.IsArchived)
                .OrderByDescending(p => p.UpdatedAtUtc)
                .FirstOrDefaultAsync(cancellationToken);
            if (latestProgram is not null)
            {
                var version = await db.ProgramVersions.AsNoTracking().Include(v => v.Exercises)
                    .SingleOrDefaultAsync(v => v.Id == latestProgram.CurrentVersionId, cancellationToken);
                var programExercises = version?.Exercises
                    .OrderBy(e => e.DisplayOrder)
                    .Select(e => new HomePlannedExercise(
                        e.ExerciseId,
                        exercises.TryGetValue(e.ExerciseId, out var ex) ? ex.Name : e.ExerciseId,
                        e.TargetSets,
                        e.TargetReps,
                        e.TargetLoadKg))
                    .ToList() ?? [];
                todaySession = new HomeTodaySession(
                    Source: "recent_program",
                    SessionId: null,
                    ProgramId: latestProgram.Id,
                    ProgramVersionId: latestProgram.CurrentVersionId,
                    ProgramName: version?.Name ?? latestProgram.Name,
                    LocalStart: null,
                    CompletedWorkoutId: null,
                    CompletedSets: 0,
                    CompletedVolumeKg: 0,
                    Exercises: programExercises);
            }
        }

        // 5. Pending joint workout invitations addressed to the caller
        var pendingRows = await (
            from invitation in db.JointWorkoutInvitations.AsNoTracking()
            join session in db.ScheduledSessions.AsNoTracking()
                on invitation.ScheduledSessionId equals session.Id
            join ownerAccount in db.UserAccounts.AsNoTracking()
                on session.OwnerUid equals ownerAccount.FirebaseUid into owners
            from ownerAccount in owners.DefaultIfEmpty()
            where invitation.InviteeUid == uid
                && invitation.Status == JointWorkoutInvitationStatus.Pending
                && session.CancelledAtUtc == null
                && session.CompletedWorkoutId == null
                && session.StartAtUtc >= todayStartUtc
            orderby session.StartAtUtc, invitation.CreatedAtUtc
            select new
            {
                InvitationId = invitation.Id,
                SessionId = session.Id,
                session.OwnerUid,
                OwnerDisplayName = ownerAccount != null ? ownerAccount.DisplayName : null,
                session.ProgramVersionId,
                session.StartAtUtc,
                session.DisplayTimezone
            })
            .Take(3)
            .ToListAsync(cancellationToken);

        var inviteVersionIds = pendingRows
            .Where(x => x.ProgramVersionId.HasValue)
            .Select(x => x.ProgramVersionId!.Value)
            .Distinct()
            .ToList();
        var inviteProgramNames = inviteVersionIds.Count == 0
            ? new Dictionary<Guid, string>()
            : await db.ProgramVersions.AsNoTracking()
                .Where(v => inviteVersionIds.Contains(v.Id))
                .ToDictionaryAsync(v => v.Id, v => v.Name, cancellationToken);

        var pendingInvitations = pendingRows.Select(row => new HomePendingInvitation(
            InvitationId: row.InvitationId,
            SessionId: row.SessionId,
            OwnerUid: row.OwnerUid,
            OwnerDisplayName: string.IsNullOrWhiteSpace(row.OwnerDisplayName)
                ? "Training partner"
                : row.OwnerDisplayName.Trim(),
            ProgramName: row.ProgramVersionId.HasValue &&
                inviteProgramNames.TryGetValue(row.ProgramVersionId.Value, out var name)
                ? name
                : null,
            StartAtUtc: row.StartAtUtc,
            DisplayTimezone: row.DisplayTimezone)).ToList();

        var badges = AchievementBadges.Evaluate(workouts, timezone, nowUtc);

        return Results.Ok(new HomeSummaryResponse(
            bodyMap,
            todaySession,
            weeklySummary,
            consistency,
            pendingInvitations,
            DailyMotivationQuotes.ForDay(todayDate,
                account is null ? null : DateOnly.FromDateTime(
                    TimeZoneInfo.ConvertTime(account.CreatedAtUtc, timezone).Date)),
            badges));
    }

    private static async Task<IResult> GetProgressAsync(ClaimsPrincipal principal, int? weeks,
        GymTrackerDbContext db, TimeProvider clock, CancellationToken cancellationToken)
    {
        var periodWeeks = weeks ?? 8;
        if (periodWeeks is not (4 or 8 or 12))
            return Results.BadRequest(new { error = "weeks must be 4, 8, or 12." });

        var uid = principal.GetFirebaseUid()!;
        var account = await db.UserAccounts.AsNoTracking().Where(x => x.FirebaseUid == uid)
            .Select(x => new { x.DisplayTimezone, x.WeightKg }).SingleOrDefaultAsync(cancellationToken);
        var timezone = ResolveTimezone(account?.DisplayTimezone);
        var nowUtc = clock.GetUtcNow();
        var today = DateOnly.FromDateTime(TimeZoneInfo.ConvertTime(nowUtc, timezone).Date);
        var thisWeek = today.AddDays(-((int)today.DayOfWeek + 6) % 7);
        var firstWeek = thisWeek.AddDays(-7 * (periodWeeks - 1));
        var from = ToUtcStart(firstWeek.ToDateTime(TimeOnly.MinValue), timezone);
        var until = ToUtcStart(thisWeek.AddDays(7).ToDateTime(TimeOnly.MinValue), timezone);
        var weightMeasurements = await db.WeightMeasurements.AsNoTracking()
            .Where(x => x.OwnerUid == uid && x.MeasuredAtUtc >= from && x.MeasuredAtUtc < until
                && x.MeasuredAtUtc <= nowUtc)
            .OrderBy(x => x.MeasuredAtUtc).ThenBy(x => x.Id)
            .ToListAsync(cancellationToken);
        var weightPoints = weightMeasurements
            .GroupBy(x => DateOnly.FromDateTime(TimeZoneInfo.ConvertTime(x.MeasuredAtUtc, timezone).Date))
            .Select(group => new WeightPoint(
                group.Key.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
                group.Last().WeightKg))
            .ToList();
        var historyRecords = await db.WorkoutRecords.AsNoTracking().Include(x => x.Sets)
            .Where(x => x.OwnerUid == uid).OrderByDescending(x => x.PerformedAtUtc).ThenBy(x => x.Id)
            .ToListAsync(cancellationToken);
        var workouts = historyRecords.Where(x => x.PerformedAtUtc >= from && x.PerformedAtUtc < until
            && x.PerformedAtUtc <= nowUtc).ToList();
        var exercises = await ReadUsedExercisesAsync(db, uid, historyRecords, cancellationToken);

        // Calculate calendar weeks in the profile timezone; UTC offsets can differ at DST boundaries.
        var entriesByWeek = Enumerable.Range(0, periodWeeks).Select(_ => new List<WorkoutRecord>()).ToArray();
        foreach (var workout in workouts)
        {
            var localDay = DateOnly.FromDateTime(TimeZoneInfo.ConvertTime(workout.PerformedAtUtc, timezone).Date);
            var weekIndex = (localDay.DayNumber - firstWeek.DayNumber) / 7;
            if (localDay >= firstWeek && weekIndex >= 0 && weekIndex < entriesByWeek.Length)
                entriesByWeek[weekIndex].Add(workout);
        }

        var progressWeeks = Enumerable.Range(0, periodWeeks).Select(index =>
        {
            var start = firstWeek.AddDays(index * 7);
            var entries = entriesByWeek[index];
            var sets = entries.SelectMany(x => x.Sets).ToList();
            var loadedSets = sets.Where(x => x.LoadKg.HasValue &&
                exercises.TryGetValue(x.ExerciseId, out var exercise) && exercise.Category == "Resistance").ToList();
            var volume = loadedSets.Sum(x => x.Repetitions * x.LoadKg!.Value);
            var weightedReps = loadedSets.Where(x => x.LoadKg > 0).Sum(x => x.Repetitions);
            var bodyweightReps = sets.Where(x =>
                    exercises.TryGetValue(x.ExerciseId, out var exercise) && exercise.Category == "Bodyweight")
                .Sum(x => x.Repetitions);
            return new ProgressWeek(start.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
                entries.Count, volume, bodyweightReps, weightedReps);
        }).ToList();

        var muscle = ExerciseTargets.All.Select(target => new MuscleCount(target.Label,
            workouts.SelectMany(x => x.Sets).Count(x => exercises.TryGetValue(x.ExerciseId, out var exercise)
                && exercise.PrimaryTargetId == target.Id), target.Id))
            .ToList();

        var previousPeriodFrom = ToUtcStart(firstWeek.AddDays(-7 * periodWeeks).ToDateTime(TimeOnly.MinValue), timezone);
        var previousPeriodWorkouts = historyRecords.Where(x => x.PerformedAtUtc >= previousPeriodFrom
            && x.PerformedAtUtc < from && x.PerformedAtUtc <= nowUtc).ToList();
        var previousMuscles = ExerciseTargets.All.Select(target => new MuscleCount(target.Label,
            previousPeriodWorkouts.SelectMany(x => x.Sets).Count(x => exercises.TryGetValue(x.ExerciseId, out var exercise)
                && exercise.PrimaryTargetId == target.Id), target.Id))
            .ToList();

        var exerciseIds = workouts.SelectMany(x => x.Sets).Select(x => x.ExerciseId)
            .Distinct(StringComparer.Ordinal).Where(exercises.ContainsKey).ToList();
        var exerciseSetsByWeek = entriesByWeek.Select(entries => entries.SelectMany(x => x.Sets)
            .GroupBy(x => x.ExerciseId, StringComparer.Ordinal)
            .ToDictionary(group => group.Key, group => group.ToList(), StringComparer.Ordinal)).ToList();
        var metrics = exerciseIds.Select(exerciseId =>
        {
            var exercise = exercises[exerciseId];
            var points = exerciseSetsByWeek.Select(weekSets => weekSets.TryGetValue(exerciseId, out var sets)
                ? sets : new List<WorkoutSet>()).ToList();
            var weeklyBestKg = points.Select(sets => exercise.Category == "Resistance"
                ? sets.Where(x => x.LoadKg.HasValue).Select(x => x.LoadKg).Max()
                : null).ToList();
            var weeklyBestRepetitions = points.Select(sets => sets.Count == 0
                ? (int?)null : sets.Max(x => x.Repetitions)).ToList();
            var bestLoadKg = weeklyBestKg.Max();
            var bestRepetitions = weeklyBestRepetitions.Max();
            return new ExerciseMetric(exercise.Name, exerciseId, weeklyBestKg, weeklyBestRepetitions,
                bestLoadKg, bestRepetitions);
        }).OrderBy(x => x.Label, StringComparer.OrdinalIgnoreCase)
            .ThenBy(x => x.Label, StringComparer.Ordinal)
            .ThenBy(x => x.ExerciseId, StringComparer.Ordinal)
            .ToList();

        var programVersionIds = historyRecords
            .Where(x => x.ProgramVersionId.HasValue)
            .Select(x => x.ProgramVersionId!.Value)
            .Distinct()
            .ToList();
        var programNamesByVersion = programVersionIds.Count == 0
            ? new Dictionary<Guid, string>()
            : await db.ProgramVersions.AsNoTracking()
                .Where(v => programVersionIds.Contains(v.Id))
                .ToDictionaryAsync(v => v.Id, v => v.Name, cancellationToken);

        var history = historyRecords.Select(x => new WorkoutHistory(x.Id, x.PerformedAtUtc, x.ProgramVersionId,
            x.Sets.OrderBy(s => s.DisplayOrder).Select(s =>
            {
                exercises.TryGetValue(s.ExerciseId, out var exercise);
                return new HistorySet(
                    s.ExerciseId,
                    s.Repetitions,
                    s.LoadKg,
                    exercise?.Name,
                    exercise?.PrimaryMuscleGroup, exercise?.PrimaryTargetId);
            }).ToList(),
            x.ProgramVersionId.HasValue && programNamesByVersion.TryGetValue(x.ProgramVersionId.Value, out var name)
                ? name
                : null)).ToList();
        var badges = AchievementBadges.Evaluate(historyRecords, timezone, nowUtc);
        return Results.Ok(new ProgressResponse(progressWeeks, muscle, metrics, history, account?.WeightKg,
            previousMuscles, weightPoints, badges));
    }

    private static Task<Dictionary<string, ExerciseActivity>> ReadUsedExercisesAsync(
        GymTrackerDbContext db, string ownerUid, IEnumerable<WorkoutRecord> workouts, CancellationToken cancellationToken)
    {
        var ids = workouts.SelectMany(workout => workout.Sets).Select(set => set.ExerciseId).Distinct().ToArray();
        return db.Exercises.AsNoTracking()
            .Where(exercise => ids.Contains(exercise.Id) && (exercise.OwnerUid == null || exercise.OwnerUid == ownerUid))
            .Select(exercise => new ExerciseActivity(exercise.Id, exercise.Name, exercise.PrimaryMuscleGroup, exercise.PrimaryTargetId, exercise.Category))
            .ToDictionaryAsync(exercise => exercise.Id, cancellationToken);
    }

    private sealed record ExerciseActivity(string Id, string Name, string PrimaryMuscleGroup, string PrimaryTargetId, string Category);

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

    /// <summary>
    /// Computes current and best workout streaks in distinct active workout days.
    /// Up to 4 consecutive rest days between workouts (gap of at most 5 calendar days)
    /// keeps the streak alive; 5 or more consecutive rest days (gap of 6+ calendar days)
    /// resets the streak. Only individual days with a logged workout are counted.
    /// </summary>
    internal static (int CurrentStreakDays, int BestStreakDays) ComputeStreaks(
        IEnumerable<DateOnly> workoutDays,
        DateOnly todayDate)
    {
        const int maxStreakDayGap = 5;
        var orderedDays = workoutDays
            .Where(day => day <= todayDate)
            .Distinct()
            .OrderBy(day => day)
            .ToList();

        var bestStreak = 0;
        var runningStreak = 0;
        DateOnly? previousDay = null;
        foreach (var day in orderedDays)
        {
            runningStreak = previousDay.HasValue && (day.DayNumber - previousDay.Value.DayNumber) <= maxStreakDayGap
                ? runningStreak + 1
                : 1;
            if (runningStreak > bestStreak) bestStreak = runningStreak;
            previousDay = day;
        }

        var currentStreak = previousDay.HasValue && (todayDate.DayNumber - previousDay.Value.DayNumber) <= maxStreakDayGap
            ? runningStreak
            : 0;

        return (currentStreak, bestStreak);
    }

    private static PhotoResponse ToPhoto(TransformationPhotoRecord photo) => new(photo.Pose, photo.Slot,
        photo.TakenAtUtc, photo.WeightKg, photo.FatPercent, photo.Score,
        photo.ImageBytes is null ? null : Convert.ToBase64String(photo.ImageBytes));
}

public sealed record ProgressWeek(string StartDate, int Sessions, decimal VolumeKg, int BodyweightRepetitions,
    int WeightedRepetitions);
public sealed record MuscleCount(string Label, int Sets, string TargetId);
public sealed record BodyMapMuscle(string Label, int Sets, string Status, string TargetId);
public sealed record BodyMapResponse(bool HasWorkoutHistory, IReadOnlyList<BodyMapMuscle> Groups,
    IReadOnlyList<BodyMapMuscle>? PreviousWeekGroups = null);
public sealed record HomePlannedExercise(string ExerciseId, string ExerciseName, int TargetSets, int TargetReps, decimal? TargetLoadKg);
public sealed record HomeTodaySession(string Source, Guid? SessionId, Guid? ProgramId, Guid? ProgramVersionId,
    string ProgramName, string? LocalStart, Guid? CompletedWorkoutId, int CompletedSets, decimal CompletedVolumeKg,
    IReadOnlyList<HomePlannedExercise> Exercises);
public sealed record HomeDailyActivity(string Label, int Sets, int Reps, int Sessions, bool IsToday);
public sealed record HomeWeeklyTrendPoint(string StartDate, decimal VolumeKg, int BodyweightReps, int Sessions, int Sets);
public sealed record HomeWeeklySummary(int Sessions, int PreviousSessions, int TotalSets, int PreviousTotalSets,
    int TotalReps, int PreviousTotalReps, decimal VolumeKg, decimal PreviousVolumeKg,
    int BodyweightReps, int PreviousBodyweightReps, IReadOnlyList<HomeDailyActivity> DailyActivity,
    IReadOnlyList<decimal> WeeklyVolumeTrend, IReadOnlyList<int> WeeklyBodyweightTrend,
    IReadOnlyList<HomeWeeklyTrendPoint>? WeeklyTrend = null);
public sealed record HomeConsistency(int CurrentStreakDays, int BestStreakDays, int SessionsLast30Days,
    int SessionsThisWeek, int SessionsLastWeek, IReadOnlyList<bool> Last30Days, int DaysSinceStart = 30);
public sealed record HomePendingInvitation(Guid InvitationId, Guid SessionId, string OwnerUid,
    string OwnerDisplayName, string? ProgramName, DateTimeOffset StartAtUtc, string DisplayTimezone);
public sealed record HomeSummaryResponse(BodyMapResponse BodyMap, HomeTodaySession? TodaySession,
    HomeWeeklySummary WeeklySummary, HomeConsistency Consistency,
    IReadOnlyList<HomePendingInvitation> PendingInvitations, string DailyMotivation,
    IReadOnlyList<AchievementBadge>? Badges = null);
public sealed record ExerciseMetric(string Label, string ExerciseId, IReadOnlyList<decimal?> WeeklyBestKg,
    IReadOnlyList<int?> WeeklyBestRepetitions, decimal? BestLoadKg, int? BestRepetitions);
public sealed record HistorySet(string ExerciseId, int Repetitions, decimal? LoadKg,
    string? ExerciseName = null, string? PrimaryMuscleGroup = null, string? PrimaryTargetId = null);
public sealed record WorkoutHistory(Guid Id, DateTimeOffset PerformedAtUtc, Guid? ProgramVersionId,
    IReadOnlyList<HistorySet> Sets, string? ProgramName = null);
public sealed record ProgressResponse(IReadOnlyList<ProgressWeek> Weeks, IReadOnlyList<MuscleCount> Muscles,
    IReadOnlyList<ExerciseMetric> Metrics, IReadOnlyList<WorkoutHistory> History, decimal? CurrentWeightKg,
    IReadOnlyList<MuscleCount>? PreviousMuscles = null, IReadOnlyList<WeightPoint>? WeightPoints = null,
    IReadOnlyList<AchievementBadge>? Badges = null);
public sealed record WeightPoint(string Date, decimal WeightKg);
public sealed record PhotoInput(DateTimeOffset TakenAtUtc, decimal? WeightKg, decimal? FatPercent,
    int? Score, string? ImageData);
public sealed record PhotoResponse(string Pose, int Slot, DateTimeOffset TakenAtUtc, decimal? WeightKg,
    decimal? FatPercent, int? Score, string? ImageData);
