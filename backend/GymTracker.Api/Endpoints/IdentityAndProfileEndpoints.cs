using System.Security.Claims;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using GymTracker.Api.Goals;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Endpoints;

public static class IdentityAndProfileEndpoints
{
    private static readonly HashSet<string> AllowedExperienceLevels = new(StringComparer.OrdinalIgnoreCase)
    {
        "Beginner",
        "Intermediate",
        "Advanced"
    };

    private static readonly HashSet<string> AllowedThemePreferences = new(StringComparer.OrdinalIgnoreCase)
    {
        "dark",
        "light",
        "system"
    };

    public static IEndpointRouteBuilder MapIdentityAndProfileEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api")
            .RequireAuthorization();

        group.MapPost("/auth/session", EstablishSessionAsync)
            .WithName("EstablishSession")
            .WithSummary("Verify Firebase identity token and initialize or load the owner's account profile");

        group.MapGet("/users/{uid}/profile", GetProfileAsync)
            .WithName("GetUserProfile")
            .WithSummary("Get the authenticated owner's profile");

        group.MapPut("/users/{uid}/profile", UpdateProfileAsync)
            .WithName("UpdateUserProfile")
            .WithSummary("Update the authenticated owner's profile");

        group.MapPut("/users/{uid}/onboarding", CompleteOnboardingAsync)
            .WithName("CompleteUserOnboarding")
            .WithSummary("Complete onboarding for the authenticated owner");

        return app;
    }

    private static async Task<Ok<UserProfileResponse>> EstablishSessionAsync(
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var email = principal.GetEmail();
        var provider = principal.GetSignInProvider();
        var now = timeProvider.GetUtcNow();

        await UserAccountPersistence.EnsureExistsAsync(db, principal, now, cancellationToken);
        var account = await db.UserAccounts.SingleOrDefaultAsync(u => u.FirebaseUid == uid, cancellationToken);
        if (account is null)
        {
            throw new InvalidOperationException("The authenticated account could not be initialized.");
        }
        if (!string.IsNullOrWhiteSpace(email))
        {
            account.Email = email;
        }

        account.AuthProvider = provider;
        account.UpdatedAtUtc = now;

        await db.SaveChangesAsync(cancellationToken);
        return TypedResults.Ok(ToResponse(account));
    }

    private static async Task<Results<Ok<UserProfileResponse>, JsonHttpResult<ApiErrorResponse>>> GetProfileAsync(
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
        return TypedResults.Ok(ToResponse(account));
    }

    private static async Task<Results<Ok<UserProfileResponse>, BadRequest<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> UpdateProfileAsync(
        string uid,
        UpdateProfileRequest request,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        if (!principal.IsOwner(uid))
        {
            return ForbiddenResult();
        }

        var validationError = ValidateProfileFields(
            request.DisplayName,
            request.Age,
            request.HeightCm,
            request.WeightKg,
            request.ExperienceLevel,
            request.DisplayTimezone,
            request.PrimaryGoal,
            request.AvailableEquipment,
            request.PreferredTrainingStyles,
            request.ThemePreference,
            request.DefaultReminderLeadMinutes,
            request.Sex);

        if (validationError is not null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse(validationError));
        }

        var (_, normalizedTimezone) = GoalsAndPreferencesValidator.ValidateDisplayTimezone(request.DisplayTimezone);
        var measurementUnitPreference = request.MeasurementUnitPreference?.Trim().ToLowerInvariant();
        if (measurementUnitPreference is not (null or "auto" or "kg" or "lb"))
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Measurement unit preference must be auto, kg, or lb."));
        }

        var (storyError, normalizedStory) = GoalsAndPreferencesValidator.ValidateGymStory(request.GymStory);
        if (storyError is not null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse(storyError));
        }
        byte[]? decodedAvatar = null;
        if (request.AvatarData is not null && request.AvatarData.Trim().Length > 0)
        {
            var (avatarError, bytes) = GoalsAndPreferencesValidator.ValidateAndDecodeAvatar(request.AvatarData);
            if (avatarError is not null)
            {
                return TypedResults.BadRequest(new ApiErrorResponse(avatarError));
            }
            decodedAvatar = bytes;
        }

        var account = await GetOrCreateOwnerAccountAsync(uid, principal, db, timeProvider, cancellationToken);
        var previousWeightKg = account.WeightKg;
        var now = timeProvider.GetUtcNow();
        account.DisplayName = request.DisplayName.Trim();
        account.Age = request.Age;
        if (request.Sex is not null)
        {
            account.Sex = GoalsAndPreferencesValidator.NormalizeSex(request.Sex);
        }
        account.HeightCm = request.HeightCm;
        account.WeightKg = request.WeightKg;
        if (measurementUnitPreference is not null)
        {
            account.MeasurementUnitPreference = measurementUnitPreference;
        }
        if (request.WeightKg.HasValue && request.WeightKg != previousWeightKg)
        {
            db.WeightMeasurements.Add(new WeightMeasurement
            {
                OwnerUid = uid,
                MeasuredAtUtc = now,
                WeightKg = request.WeightKg.Value
            });
        }
        if (request.ExperienceLevel is not null)
        {
            account.ExperienceLevel = NormalizeExperienceLevel(request.ExperienceLevel);
        }
        if (request.AvailableEquipment is not null)
        {
            account.AvailableEquipment = string.IsNullOrWhiteSpace(request.AvailableEquipment) ? null : request.AvailableEquipment.Trim();
        }
        if (request.PreferredTrainingStyles is not null)
        {
            var trimmedStyles = request.PreferredTrainingStyles.Trim();
            account.PreferredTrainingStyles = trimmedStyles.Length == 0 ? null : trimmedStyles;
        }
        if (!string.IsNullOrWhiteSpace(request.ThemePreference))
        {
            account.ThemePreference = NormalizeThemePreference(request.ThemePreference);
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
        if (request.AvatarData is not null)
        {
            account.AvatarBytes = decodedAvatar;
        }
        if (request.GymStory is not null)
        {
            if (normalizedStory is not null && !string.Equals(account.GymStory, normalizedStory, StringComparison.Ordinal))
            {
                account.GymStoryProfileViewed = false;
            }
            account.GymStory = normalizedStory;
        }
        if (request.DisplayTimezone is not null)
        {
            account.DisplayTimezone = normalizedTimezone;
        }
        account.UpdatedAtUtc = now;

        await db.SaveChangesAsync(cancellationToken);
        return TypedResults.Ok(ToResponse(account));
    }

    private static async Task<Results<Ok<UserProfileResponse>, BadRequest<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> CompleteOnboardingAsync(
        string uid,
        CompleteOnboardingRequest request,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        if (!principal.IsOwner(uid))
        {
            return ForbiddenResult();
        }

        if (string.IsNullOrWhiteSpace(request.PrimaryGoal))
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Primary goal is required to complete onboarding."));
        }

        var validationError = ValidateProfileFields(
            request.DisplayName,
            request.Age,
            request.HeightCm,
            request.WeightKg,
            request.ExperienceLevel,
            request.DisplayTimezone,
            request.PrimaryGoal,
            request.AvailableEquipment,
            request.PreferredTrainingStyles,
            request.ThemePreference,
            request.DefaultReminderLeadMinutes,
            request.Sex);

        if (validationError is not null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse(validationError));
        }

        string? resolvedGoalType = null;
        string? resolvedTargetMetric = null;
        if (!string.IsNullOrWhiteSpace(request.PrimaryGoalType))
        {
            var (goalError, normalizedType, _, normalizedMetric) = GoalsAndPreferencesValidator.ValidateGoal(
                request.PrimaryGoalType,
                request.PrimaryGoal,
                request.PrimaryGoalTargetMetric);
            if (goalError is not null)
            {
                return TypedResults.BadRequest(new ApiErrorResponse(goalError));
            }
            resolvedGoalType = normalizedType;
            resolvedTargetMetric = normalizedMetric;
        }

        byte[]? decodedAvatar = null;
        if (request.AvatarData is not null && request.AvatarData.Trim().Length > 0)
        {
            var (avatarError, bytes) = GoalsAndPreferencesValidator.ValidateAndDecodeAvatar(request.AvatarData);
            if (avatarError is not null)
            {
                return TypedResults.BadRequest(new ApiErrorResponse(avatarError));
            }
            decodedAvatar = bytes;
        }

        var (storyError, normalizedStory) = GoalsAndPreferencesValidator.ValidateGymStory(request.GymStory);
        if (storyError is not null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse(storyError));
        }

        var (_, normalizedTimezone) = GoalsAndPreferencesValidator.ValidateDisplayTimezone(request.DisplayTimezone);
        var now = timeProvider.GetUtcNow();

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        var account = await GetOrCreateOwnerAccountAsync(uid, principal, db, timeProvider, cancellationToken);
        var previousWeightKg = account.WeightKg;
        account.DisplayName = request.DisplayName.Trim();
        account.Age = request.Age;
        if (request.Sex is not null)
        {
            account.Sex = GoalsAndPreferencesValidator.NormalizeSex(request.Sex);
        }
        account.HeightCm = request.HeightCm;
        account.WeightKg = request.WeightKg;
        if (request.WeightKg.HasValue && request.WeightKg != previousWeightKg)
        {
            db.WeightMeasurements.Add(new WeightMeasurement
            {
                OwnerUid = uid,
                MeasuredAtUtc = now,
                WeightKg = request.WeightKg.Value
            });
        }
        account.ExperienceLevel = string.IsNullOrWhiteSpace(request.ExperienceLevel)
            ? (account.ExperienceLevel ?? "Beginner")
            : NormalizeExperienceLevel(request.ExperienceLevel);
        account.PrimaryGoal = request.PrimaryGoal.Trim();
        account.AvailableEquipment = string.IsNullOrWhiteSpace(request.AvailableEquipment) ? null : request.AvailableEquipment.Trim();
        if (request.PreferredTrainingStyles is not null)
        {
            var trimmedStyles = request.PreferredTrainingStyles.Trim();
            account.PreferredTrainingStyles = trimmedStyles.Length == 0 ? null : trimmedStyles;
        }
        if (!string.IsNullOrWhiteSpace(request.ThemePreference))
        {
            account.ThemePreference = NormalizeThemePreference(request.ThemePreference);
        }
        if (request.WorkoutRemindersEnabled.HasValue)
        {
            account.WorkoutRemindersEnabled = request.WorkoutRemindersEnabled.Value;
        }
        if (request.DefaultReminderLeadMinutes.HasValue)
        {
            account.DefaultReminderLeadMinutes = request.DefaultReminderLeadMinutes.Value;
        }
        if (request.AvatarData is not null)
        {
            account.AvatarBytes = decodedAvatar;
        }
        if (request.GymStory is not null)
        {
            account.GymStory = normalizedStory;
            account.GymStoryProfileViewed = normalizedStory is null;
        }
        account.DisplayTimezone = normalizedTimezone;
        account.OnboardingCompleted = true;
        account.UpdatedAtUtc = now;

        if (resolvedGoalType is not null)
        {
            await GoalsAndPreferencesEndpoints.SyncPrimaryGoalFromOnboardingAsync(
                db,
                uid,
                resolvedGoalType,
                account.PrimaryGoal,
                resolvedTargetMetric,
                now,
                cancellationToken);
        }

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return TypedResults.Ok(ToResponse(account));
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
        var account = await db.UserAccounts.SingleOrDefaultAsync(u => u.FirebaseUid == uid, cancellationToken)
            ?? throw new InvalidOperationException("The authenticated account could not be initialized.");
        return account;
    }

    private static string? ValidateProfileFields(
        string? displayName,
        int? age,
        decimal? heightCm,
        decimal? weightKg,
        string? experienceLevel,
        string? displayTimezone,
        string? primaryGoal = null,
        string? availableEquipment = null,
        string? preferredTrainingStyles = null,
        string? themePreference = null,
        int? defaultReminderLeadMinutes = null,
        string? sex = null)
    {
        if (string.IsNullOrWhiteSpace(displayName))
        {
            return "Display name is required.";
        }

        if (displayName.Trim().Length > 120)
        {
            return "Display name must not exceed 120 characters.";
        }

        if (age is < 16 or > 120)
        {
            return "Age must be between 16 and 120.";
        }

        if (heightCm is <= 0 or > 300)
        {
            return "Height in cm must be greater than 0 and at most 300.";
        }

        if (weightKg is <= 0 or > 500)
        {
            return "Weight in kg must be greater than 0 and at most 500.";
        }

        if (!string.IsNullOrWhiteSpace(experienceLevel) && !AllowedExperienceLevels.Contains(experienceLevel.Trim()))
        {
            return "Experience level must be Beginner, Intermediate, or Advanced.";
        }

        var (tzError, _) = GoalsAndPreferencesValidator.ValidateDisplayTimezone(displayTimezone);
        if (tzError is not null)
        {
            return tzError;
        }

        var textError = GoalsAndPreferencesValidator.ValidateProfileTextLimits(
            primaryGoal,
            availableEquipment,
            preferredTrainingStyles);
        if (textError is not null)
        {
            return textError;
        }

        if (!string.IsNullOrWhiteSpace(themePreference) && !AllowedThemePreferences.Contains(themePreference.Trim()))
        {
            return "Theme preference must be dark, light, or system.";
        }

        if (defaultReminderLeadMinutes is < 0 or > 1440)
        {
            return "Default reminder lead minutes must be between 0 and 1440.";
        }

        if (!string.IsNullOrWhiteSpace(sex) && GoalsAndPreferencesValidator.NormalizeSex(sex) is null)
        {
            return "Sex must be male or female.";
        }

        return null;
    }

    private static string NormalizeThemePreference(string themePreference) =>
        themePreference.Trim().ToLowerInvariant();

    private static string? NormalizeExperienceLevel(string? experienceLevel)
    {
        if (string.IsNullOrWhiteSpace(experienceLevel))
        {
            return null;
        }

        var trimmed = experienceLevel.Trim();
        if (string.Equals(trimmed, "beginner", StringComparison.OrdinalIgnoreCase))
        {
            return "Beginner";
        }

        if (string.Equals(trimmed, "intermediate", StringComparison.OrdinalIgnoreCase))
        {
            return "Intermediate";
        }

        if (string.Equals(trimmed, "advanced", StringComparison.OrdinalIgnoreCase))
        {
            return "Advanced";
        }

        return trimmed;
    }

    private static JsonHttpResult<ApiErrorResponse> ForbiddenResult() =>
        TypedResults.Json(
            new ApiErrorResponse("You do not have permission to access another user's resource."),
            statusCode: StatusCodes.Status403Forbidden);

    private static UserProfileResponse ToResponse(UserAccount account) =>
        new(
            account.FirebaseUid,
            account.Email,
            account.AuthProvider,
            account.DisplayName,
            account.Age,
            account.HeightCm,
            account.WeightKg,
            account.ExperienceLevel,
            account.PrimaryGoal,
            account.AvailableEquipment,
            account.DisplayTimezone,
            account.OnboardingCompleted,
            account.CreatedAtUtc,
            account.UpdatedAtUtc,
            account.PreferredTrainingStyles,
            account.ThemePreference,
            account.WorkoutRemindersEnabled,
            account.DefaultReminderLeadMinutes,
            account.AllowFriendRequests,
            account.AllowWorkoutSharing,
            account.AvatarBytes is null ? null : Convert.ToBase64String(account.AvatarBytes),
            account.GymStory,
            account.GymStoryProfileViewed,
            account.Sex,
            account.FriendRequestsPromptAnswered,
            account.WorkoutSharingPromptDismissed,
            account.MeasurementUnitPreference);
}

public sealed record UpdateProfileRequest(
    string DisplayName,
    int? Age,
    decimal? HeightCm,
    decimal? WeightKg,
    string? ExperienceLevel,
    string? PrimaryGoal,
    string? AvailableEquipment,
    string? DisplayTimezone,
    string? PreferredTrainingStyles = null,
    string? ThemePreference = null,
    bool? WorkoutRemindersEnabled = null,
    int? DefaultReminderLeadMinutes = null,
    bool? AllowFriendRequests = null,
    bool? AllowWorkoutSharing = null,
    string? AvatarData = null,
    string? GymStory = null,
    string? Sex = null,
    string? MeasurementUnitPreference = null);

public sealed record CompleteOnboardingRequest(
    string DisplayName,
    int? Age,
    decimal? HeightCm,
    decimal? WeightKg,
    string? ExperienceLevel,
    string PrimaryGoal,
    string? AvailableEquipment,
    string? DisplayTimezone,
    string? PreferredTrainingStyles = null,
    string? ThemePreference = null,
    bool? WorkoutRemindersEnabled = null,
    int? DefaultReminderLeadMinutes = null,
    string? PrimaryGoalType = null,
    string? PrimaryGoalTargetMetric = null,
    string? AvatarData = null,
    string? GymStory = null,
    string? Sex = null);

public sealed record UserProfileResponse(
    string FirebaseUid,
    string? Email,
    string AuthProvider,
    string DisplayName,
    int? Age,
    decimal? HeightCm,
    decimal? WeightKg,
    string? ExperienceLevel,
    string? PrimaryGoal,
    string? AvailableEquipment,
    string DisplayTimezone,
    bool OnboardingCompleted,
    DateTimeOffset CreatedAtUtc,
    DateTimeOffset UpdatedAtUtc,
    string? PreferredTrainingStyles = null,
    string ThemePreference = "dark",
    bool WorkoutRemindersEnabled = true,
    int DefaultReminderLeadMinutes = 30,
    bool AllowFriendRequests = false,
    bool AllowWorkoutSharing = false,
    string? AvatarData = null,
    string? GymStory = null,
    bool GymStoryProfileViewed = false,
    string? Sex = null,
    bool FriendRequestsPromptAnswered = false,
    bool WorkoutSharingPromptDismissed = false,
    string MeasurementUnitPreference = "auto");
