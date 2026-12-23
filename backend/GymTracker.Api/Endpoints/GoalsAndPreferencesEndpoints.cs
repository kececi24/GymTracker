using System.Security.Claims;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using GymTracker.Api.Goals;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Endpoints;

public static class GoalsAndPreferencesEndpoints
{
    public static IEndpointRouteBuilder MapGoalsAndPreferencesEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/users/{uid}")
            .RequireAuthorization();

        group.MapGet("/preferences", GetPreferencesAsync)
            .WithName("GetUserPreferences")
            .WithSummary("Get the authenticated owner's training, notification, appearance, and privacy preferences");

        group.MapPut("/preferences", UpdatePreferencesAsync)
            .WithName("UpdateUserPreferences")
            .WithSummary("Update one or more categories of the authenticated owner's preferences without overwriting untouched fields");

        group.MapGet("/goals", ListGoalsAsync)
            .WithName("ListUserGoals")
            .WithSummary("List the authenticated owner's manual fitness goals");

        group.MapPost("/goals", CreateGoalAsync)
            .WithName("CreateUserGoal")
            .WithSummary("Create a structured manual fitness goal (Strength, Hypertrophy, Endurance, FatLoss, or OverallFitness)");

        group.MapPut("/goals/{goalId:guid}", UpdateGoalAsync)
            .WithName("UpdateUserGoal")
            .WithSummary("Update an owned manual fitness goal");

        group.MapDelete("/goals/{goalId:guid}", DeleteGoalAsync)
            .WithName("DeleteUserGoal")
            .WithSummary("Delete an owned manual fitness goal");

        group.MapPut("/avatar", PutAvatarAsync)
            .WithName("UpdateUserAvatar")
            .WithSummary("Upload or replace the authenticated owner's profile photo (WebP, JPEG, or PNG under 1 MB)");

        group.MapDelete("/avatar", DeleteAvatarAsync)
            .WithName("DeleteUserAvatar")
            .WithSummary("Remove the authenticated owner's profile photo");

        group.MapPost("/gym-story/acknowledge", AcknowledgeGymStoryViewedAsync)
            .WithName("AcknowledgeGymStoryViewed")
            .WithSummary("Mark the authenticated owner's gym story as viewed once on the profile screen");

        return app;
    }

    private static async Task<Results<Ok<UserPreferencesResponse>, JsonHttpResult<ApiErrorResponse>>> GetPreferencesAsync(
        string uid,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        if (!principal.IsOwner(uid))
        {
            return ForbiddenResult();
        }

        var account = await GetOrCreateOwnerAccountAsync(uid, principal, db, timeProvider, cancellationToken);
        return TypedResults.Ok(ToPreferencesResponse(account));
    }

    private static async Task<Results<Ok<UserPreferencesResponse>, BadRequest<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> UpdatePreferencesAsync(
        string uid,
        UpdatePreferencesRequest request,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        if (!principal.IsOwner(uid))
        {
            return ForbiddenResult();
        }

        var validationError = GoalsAndPreferencesValidator.ValidatePreferences(
            request.ExperienceLevel,
            request.AvailableEquipment,
            request.PreferredTrainingStyles,
            request.ThemePreference,
            request.DefaultReminderLeadMinutes,
            request.DisplayTimezone,
            request.Sex);

        if (validationError is not null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse(validationError));
        }

        var (progressIdsError, normalizedProgressIds) = GoalsAndPreferencesValidator.ValidateExerciseRecordIds(
            request.ProgressExerciseRecordIds,
            "Progress exercise records");
        if (progressIdsError is not null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse(progressIdsError));
        }

        var (profileIdsError, normalizedProfileIds) = GoalsAndPreferencesValidator.ValidateExerciseRecordIds(
            request.ProfilePersonalRecordIds,
            "Profile personal records");
        if (profileIdsError is not null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse(profileIdsError));
        }

        var requestedExerciseIds = new HashSet<string>(StringComparer.Ordinal);
        if (normalizedProgressIds is not null) requestedExerciseIds.UnionWith(normalizedProgressIds);
        if (normalizedProfileIds is not null) requestedExerciseIds.UnionWith(normalizedProfileIds);
        if (requestedExerciseIds.Count > 0)
        {
            var validCount = await db.Exercises.AsNoTracking()
                .CountAsync(
                    exercise => requestedExerciseIds.Contains(exercise.Id)
                        && exercise.IsSelectable
                        && (exercise.OwnerUid == null || exercise.OwnerUid == uid),
                    cancellationToken);
            if (validCount != requestedExerciseIds.Count)
            {
                return TypedResults.BadRequest(
                    new ApiErrorResponse("One or more selected exercises could not be found."));
            }
        }

        var account = await GetOrCreateOwnerAccountAsync(uid, principal, db, timeProvider, cancellationToken);

        if (request.ExperienceLevel is not null)
        {
            account.ExperienceLevel = GoalsAndPreferencesValidator.NormalizeExperienceLevel(request.ExperienceLevel);
        }

        if (request.AvailableEquipment is not null)
        {
            var trimmed = request.AvailableEquipment.Trim();
            account.AvailableEquipment = trimmed.Length == 0 ? null : trimmed;
        }

        if (request.PreferredTrainingStyles is not null)
        {
            var trimmed = request.PreferredTrainingStyles.Trim();
            account.PreferredTrainingStyles = trimmed.Length == 0 ? null : trimmed;
        }

        if (!string.IsNullOrWhiteSpace(request.ThemePreference))
        {
            account.ThemePreference = GoalsAndPreferencesValidator.NormalizeThemePreference(request.ThemePreference)!;
        }

        if (request.DisplayTimezone is not null)
        {
            var (_, tz) = GoalsAndPreferencesValidator.ValidateDisplayTimezone(request.DisplayTimezone);
            account.DisplayTimezone = tz;
        }

        if (request.WorkoutRemindersEnabled.HasValue)
        {
            account.WorkoutRemindersEnabled = request.WorkoutRemindersEnabled.Value;
        }

        if (request.DefaultReminderLeadMinutes.HasValue)
        {
            account.DefaultReminderLeadMinutes = request.DefaultReminderLeadMinutes.Value;
        }

        if (request.AllowFriendRequests.HasValue)
        {
            account.AllowFriendRequests = request.AllowFriendRequests.Value;
        }

        if (request.AllowWorkoutSharing.HasValue)
        {
            account.AllowWorkoutSharing = request.AllowWorkoutSharing.Value;
        }

        if (request.FriendRequestsPromptAnswered.HasValue)
        {
            account.FriendRequestsPromptAnswered = request.FriendRequestsPromptAnswered.Value;
        }

        if (request.WorkoutSharingPromptDismissed.HasValue)
        {
            account.WorkoutSharingPromptDismissed = request.WorkoutSharingPromptDismissed.Value;
        }

        if (request.Sex is not null)
        {
            account.Sex = GoalsAndPreferencesValidator.NormalizeSex(request.Sex);
        }

        if (normalizedProgressIds is not null)
        {
            account.ProgressExerciseRecordIds = normalizedProgressIds;
        }

        if (normalizedProfileIds is not null)
        {
            account.ProfilePersonalRecordIds = normalizedProfileIds;
        }

        account.UpdatedAtUtc = timeProvider.GetUtcNow();
        await db.SaveChangesAsync(cancellationToken);
        return TypedResults.Ok(ToPreferencesResponse(account));
    }

    private static async Task<Results<Ok<IReadOnlyList<UserGoalResponse>>, JsonHttpResult<ApiErrorResponse>>> ListGoalsAsync(
        string uid,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        CancellationToken cancellationToken)
    {
        if (!principal.IsOwner(uid))
        {
            return ForbiddenResult();
        }

        var goals = await db.UserGoals.AsNoTracking()
            .Where(x => x.OwnerUid == uid)
            .OrderByDescending(x => x.IsPrimary)
            .ThenByDescending(x => x.IsActive)
            .ThenByDescending(x => x.UpdatedAtUtc)
            .Select(x => ToGoalResponse(x))
            .ToListAsync(cancellationToken);

        return TypedResults.Ok<IReadOnlyList<UserGoalResponse>>(goals);
    }

    private static async Task<Results<Created<UserGoalResponse>, BadRequest<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> CreateGoalAsync(
        string uid,
        UpsertGoalRequest request,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        if (!principal.IsOwner(uid))
        {
            return ForbiddenResult();
        }

        var (validationError, goalType, title, targetMetric) = GoalsAndPreferencesValidator.ValidateGoal(
            request.GoalType,
            request.Title,
            request.TargetMetric);

        if (validationError is not null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse(validationError));
        }

        var now = timeProvider.GetUtcNow();
        var isActive = request.IsActive ?? true;

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        var account = await GetOrCreateOwnerAccountAsync(uid, principal, db, timeProvider, cancellationToken);

        var existingPrimary = await db.UserGoals
            .Where(x => x.OwnerUid == uid && x.IsPrimary)
            .ToListAsync(cancellationToken);

        var shouldBePrimary = isActive && (request.IsPrimary ?? existingPrimary.Count == 0);
        if (shouldBePrimary && existingPrimary.Count > 0)
        {
            foreach (var oldPrimary in existingPrimary)
            {
                oldPrimary.IsPrimary = false;
                oldPrimary.UpdatedAtUtc = now;
            }

            await db.SaveChangesAsync(cancellationToken);
        }

        var goal = new UserGoal
        {
            Id = Guid.NewGuid(),
            OwnerUid = uid,
            GoalType = goalType!,
            Title = title!,
            TargetMetric = targetMetric,
            TargetDate = request.TargetDate,
            IsPrimary = shouldBePrimary,
            IsActive = isActive,
            CreatedAtUtc = now,
            UpdatedAtUtc = now
        };

        db.UserGoals.Add(goal);
        if (shouldBePrimary)
        {
            account.PrimaryGoal = goal.Title;
            account.UpdatedAtUtc = now;
        }

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        return TypedResults.Created($"/api/users/{Uri.EscapeDataString(uid)}/goals/{goal.Id}", ToGoalResponse(goal));
    }

    private static async Task<Results<Ok<UserGoalResponse>, BadRequest<ApiErrorResponse>, NotFound<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> UpdateGoalAsync(
        string uid,
        Guid goalId,
        UpsertGoalRequest request,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        if (!principal.IsOwner(uid))
        {
            return ForbiddenResult();
        }

        var (validationError, goalType, title, targetMetric) = GoalsAndPreferencesValidator.ValidateGoal(
            request.GoalType,
            request.Title,
            request.TargetMetric);

        if (validationError is not null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse(validationError));
        }

        var now = timeProvider.GetUtcNow();
        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);

        var goal = await db.UserGoals.SingleOrDefaultAsync(x => x.Id == goalId, cancellationToken);
        if (goal is null)
        {
            return TypedResults.NotFound(new ApiErrorResponse("Goal not found."));
        }

        if (!principal.IsOwner(goal.OwnerUid))
        {
            return ForbiddenResult();
        }

        var account = await db.UserAccounts.SingleAsync(x => x.FirebaseUid == uid, cancellationToken);

        var wasPrimary = goal.IsPrimary;
        var nextActive = request.IsActive ?? goal.IsActive;
        var nextPrimary = nextActive && (request.IsPrimary ?? goal.IsPrimary);

        if (nextPrimary && !wasPrimary)
        {
            var otherPrimaries = await db.UserGoals
                .Where(x => x.OwnerUid == uid && x.IsPrimary && x.Id != goal.Id)
                .ToListAsync(cancellationToken);

            foreach (var other in otherPrimaries)
            {
                other.IsPrimary = false;
                other.UpdatedAtUtc = now;
            }

            await db.SaveChangesAsync(cancellationToken);
        }

        goal.GoalType = goalType!;
        goal.Title = title!;
        goal.TargetMetric = targetMetric;
        goal.TargetDate = request.TargetDate;
        goal.IsActive = nextActive;
        goal.IsPrimary = nextPrimary;
        goal.UpdatedAtUtc = now;

        if (nextPrimary)
        {
            account.PrimaryGoal = goal.Title;
            account.UpdatedAtUtc = now;
        }
        else if (wasPrimary)
        {
            await db.SaveChangesAsync(cancellationToken);
            await PromoteNextPrimaryOrClearAsync(db, account, uid, now, cancellationToken);
        }

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        return TypedResults.Ok(ToGoalResponse(goal));
    }

    private static async Task<Results<NoContent, NotFound<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> DeleteGoalAsync(
        string uid,
        Guid goalId,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        if (!principal.IsOwner(uid))
        {
            return ForbiddenResult();
        }

        var now = timeProvider.GetUtcNow();
        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);

        var goal = await db.UserGoals.SingleOrDefaultAsync(x => x.Id == goalId, cancellationToken);
        if (goal is null)
        {
            return TypedResults.NotFound(new ApiErrorResponse("Goal not found."));
        }

        if (!principal.IsOwner(goal.OwnerUid))
        {
            return ForbiddenResult();
        }

        var wasPrimary = goal.IsPrimary;
        db.UserGoals.Remove(goal);
        await db.SaveChangesAsync(cancellationToken);

        if (wasPrimary)
        {
            var account = await db.UserAccounts.SingleAsync(x => x.FirebaseUid == uid, cancellationToken);
            await PromoteNextPrimaryOrClearAsync(db, account, uid, now, cancellationToken);
            await db.SaveChangesAsync(cancellationToken);
        }

        await transaction.CommitAsync(cancellationToken);
        return TypedResults.NoContent();
    }

    private static async Task<Results<Ok<AvatarResponse>, BadRequest<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> PutAvatarAsync(
        string uid,
        UpdateAvatarRequest request,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        if (!principal.IsOwner(uid))
        {
            return ForbiddenResult();
        }

        var (validationError, bytes) = GoalsAndPreferencesValidator.ValidateAndDecodeAvatar(request.ImageData);
        if (validationError is not null || bytes is null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse(validationError ?? "Invalid avatar image."));
        }

        var account = await GetOrCreateOwnerAccountAsync(uid, principal, db, timeProvider, cancellationToken);
        account.AvatarBytes = bytes;
        account.UpdatedAtUtc = timeProvider.GetUtcNow();
        await db.SaveChangesAsync(cancellationToken);

        return TypedResults.Ok(new AvatarResponse(Convert.ToBase64String(bytes), account.UpdatedAtUtc));
    }

    private static async Task<Results<NoContent, JsonHttpResult<ApiErrorResponse>>> DeleteAvatarAsync(
        string uid,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        if (!principal.IsOwner(uid))
        {
            return ForbiddenResult();
        }

        var account = await GetOrCreateOwnerAccountAsync(uid, principal, db, timeProvider, cancellationToken);
        account.AvatarBytes = null;
        account.UpdatedAtUtc = timeProvider.GetUtcNow();
        await db.SaveChangesAsync(cancellationToken);

        return TypedResults.NoContent();
    }

    private static async Task<Results<NoContent, JsonHttpResult<ApiErrorResponse>>> AcknowledgeGymStoryViewedAsync(
        string uid,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        if (!principal.IsOwner(uid))
        {
            return ForbiddenResult();
        }

        var account = await GetOrCreateOwnerAccountAsync(uid, principal, db, timeProvider, cancellationToken);
        if (!account.GymStoryProfileViewed)
        {
            account.GymStoryProfileViewed = true;
            account.UpdatedAtUtc = timeProvider.GetUtcNow();
            await db.SaveChangesAsync(cancellationToken);
        }

        return TypedResults.NoContent();
    }

    internal static async Task SyncPrimaryGoalFromOnboardingAsync(
        GymTrackerDbContext db,
        string uid,
        string goalType,
        string title,
        string? targetMetric,
        DateTimeOffset now,
        CancellationToken cancellationToken)
    {
        var existingPrimary = await db.UserGoals
            .Where(x => x.OwnerUid == uid && x.IsPrimary)
            .FirstOrDefaultAsync(cancellationToken);

        if (existingPrimary is not null)
        {
            existingPrimary.GoalType = goalType;
            existingPrimary.Title = title;
            existingPrimary.TargetMetric = targetMetric;
            existingPrimary.IsActive = true;
            existingPrimary.UpdatedAtUtc = now;
            return;
        }

        db.UserGoals.Add(new UserGoal
        {
            Id = Guid.NewGuid(),
            OwnerUid = uid,
            GoalType = goalType,
            Title = title,
            TargetMetric = targetMetric,
            IsPrimary = true,
            IsActive = true,
            CreatedAtUtc = now,
            UpdatedAtUtc = now
        });
    }

    private static async Task PromoteNextPrimaryOrClearAsync(
        GymTrackerDbContext db,
        UserAccount account,
        string uid,
        DateTimeOffset now,
        CancellationToken cancellationToken)
    {
        var nextPrimary = await db.UserGoals
            .Where(x => x.OwnerUid == uid && x.IsActive && !x.IsPrimary)
            .OrderByDescending(x => x.UpdatedAtUtc)
            .FirstOrDefaultAsync(cancellationToken);

        if (nextPrimary is not null)
        {
            nextPrimary.IsPrimary = true;
            nextPrimary.UpdatedAtUtc = now;
            account.PrimaryGoal = nextPrimary.Title;
        }
        else
        {
            account.PrimaryGoal = null;
        }

        account.UpdatedAtUtc = now;
    }

    private static async Task<UserAccount> GetOrCreateOwnerAccountAsync(
        string uid,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        var now = timeProvider.GetUtcNow();
        await UserAccountPersistence.EnsureExistsAsync(db, principal, now, cancellationToken);
        return await db.UserAccounts.SingleOrDefaultAsync(u => u.FirebaseUid == uid, cancellationToken)
            ?? throw new InvalidOperationException("The authenticated account could not be initialized.");
    }

    private static JsonHttpResult<ApiErrorResponse> ForbiddenResult() =>
        TypedResults.Json(
            new ApiErrorResponse("You do not have permission to access another user's resource."),
            statusCode: StatusCodes.Status403Forbidden);

    private static UserPreferencesResponse ToPreferencesResponse(UserAccount account) =>
        new(
            account.FirebaseUid,
            account.ExperienceLevel,
            account.AvailableEquipment,
            account.PreferredTrainingStyles,
            account.ThemePreference,
            account.DisplayTimezone,
            account.WorkoutRemindersEnabled,
            account.DefaultReminderLeadMinutes,
            account.AllowFriendRequests,
            account.AllowWorkoutSharing,
            account.UpdatedAtUtc,
            account.Sex,
            account.FriendRequestsPromptAnswered,
            account.WorkoutSharingPromptDismissed,
            account.ProgressExerciseRecordIds,
            account.ProfilePersonalRecordIds);

    private static UserGoalResponse ToGoalResponse(UserGoal goal) =>
        new(
            goal.Id,
            goal.GoalType,
            goal.Title,
            goal.TargetMetric,
            goal.TargetDate,
            goal.IsPrimary,
            goal.IsActive,
            goal.CreatedAtUtc,
            goal.UpdatedAtUtc);
}

public sealed record UpdatePreferencesRequest(
    string? ExperienceLevel = null,
    string? AvailableEquipment = null,
    string? PreferredTrainingStyles = null,
    string? ThemePreference = null,
    string? DisplayTimezone = null,
    bool? WorkoutRemindersEnabled = null,
    int? DefaultReminderLeadMinutes = null,
    bool? AllowFriendRequests = null,
    bool? AllowWorkoutSharing = null,
    string? Sex = null,
    bool? FriendRequestsPromptAnswered = null,
    bool? WorkoutSharingPromptDismissed = null,
    string[]? ProgressExerciseRecordIds = null,
    string[]? ProfilePersonalRecordIds = null);

public sealed record UserPreferencesResponse(
    string FirebaseUid,
    string? ExperienceLevel,
    string? AvailableEquipment,
    string? PreferredTrainingStyles,
    string ThemePreference,
    string DisplayTimezone,
    bool WorkoutRemindersEnabled,
    int DefaultReminderLeadMinutes,
    bool AllowFriendRequests,
    bool AllowWorkoutSharing,
    DateTimeOffset UpdatedAtUtc,
    string? Sex = null,
    bool FriendRequestsPromptAnswered = false,
    bool WorkoutSharingPromptDismissed = false,
    IReadOnlyList<string>? ProgressExerciseRecordIds = null,
    IReadOnlyList<string>? ProfilePersonalRecordIds = null);

public sealed record UpsertGoalRequest(
    string GoalType,
    string Title,
    string? TargetMetric = null,
    DateOnly? TargetDate = null,
    bool? IsPrimary = null,
    bool? IsActive = null);

public sealed record UserGoalResponse(
    Guid Id,
    string GoalType,
    string Title,
    string? TargetMetric,
    DateOnly? TargetDate,
    bool IsPrimary,
    bool IsActive,
    DateTimeOffset CreatedAtUtc,
    DateTimeOffset UpdatedAtUtc);

public sealed record UpdateAvatarRequest(string ImageData);

public sealed record AvatarResponse(string ImageData, DateTimeOffset UpdatedAtUtc);
