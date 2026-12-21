namespace GymTracker.Api.Goals;

public static class GoalsAndPreferencesValidator
{
    public const int MaxGoalTitleLength = 64;
    public const int MaxTargetMetricLength = 120;
    public const int MaxEquipmentLength = 512;
    public const int MaxTrainingStylesLength = 256;
    public const int MaxTimezoneLength = 64;
    public const int MaxGymStoryLength = 1500;
    public const int MaxAiInternalReviewLength = 2000;
    public const int MaxAvatarDecodedBytes = 1_000_000;
    public const int MaxAvatarBase64Length = 1_400_000;
    public const int MaxExerciseRecordSelectionCount = 5;
    public const int MaxExerciseIdLength = 64;

    public static readonly IReadOnlyList<string> CanonicalGoalTypes =
    [
        "Strength",
        "Hypertrophy",
        "Endurance",
        "FatLoss",
        "OverallFitness"
    ];

    public static readonly IReadOnlyList<string> CanonicalExperienceLevels =
    [
        "Beginner",
        "Intermediate",
        "Advanced"
    ];

    public static readonly IReadOnlyList<string> CanonicalThemePreferences =
    [
        "dark",
        "light",
        "system"
    ];

    public static readonly IReadOnlyList<string> CanonicalSexValues =
    [
        "male",
        "female"
    ];

    public static string? NormalizeGoalType(string? value)
    {
        if (string.IsNullOrWhiteSpace(value))
        {
            return null;
        }

        var trimmed = value.Trim();
        return CanonicalGoalTypes.FirstOrDefault(
            type => string.Equals(type, trimmed, StringComparison.OrdinalIgnoreCase));
    }

    public static string? NormalizeExperienceLevel(string? value)
    {
        if (string.IsNullOrWhiteSpace(value))
        {
            return null;
        }

        var trimmed = value.Trim();
        return CanonicalExperienceLevels.FirstOrDefault(
            level => string.Equals(level, trimmed, StringComparison.OrdinalIgnoreCase));
    }

    public static string? NormalizeThemePreference(string? value)
    {
        if (string.IsNullOrWhiteSpace(value))
        {
            return null;
        }

        var trimmed = value.Trim();
        return CanonicalThemePreferences.FirstOrDefault(
            theme => string.Equals(theme, trimmed, StringComparison.OrdinalIgnoreCase));
    }

    public static string? NormalizeSex(string? value)
    {
        if (string.IsNullOrWhiteSpace(value))
        {
            return null;
        }

        var trimmed = value.Trim();
        return CanonicalSexValues.FirstOrDefault(
            sex => string.Equals(sex, trimmed, StringComparison.OrdinalIgnoreCase));
    }

    public static (string? Error, string? GoalType, string? Title, string? TargetMetric) ValidateGoal(
        string? goalType,
        string? title,
        string? targetMetric)
    {
        var normalizedType = NormalizeGoalType(goalType);
        if (normalizedType is null)
        {
            return ("Goal type must be Strength, Hypertrophy, Endurance, FatLoss, or OverallFitness.", null, null, null);
        }

        if (string.IsNullOrWhiteSpace(title))
        {
            return ("Goal title is required.", null, null, null);
        }

        var trimmedTitle = title.Trim();
        if (trimmedTitle.Length > MaxGoalTitleLength)
        {
            return ($"Goal title must not exceed {MaxGoalTitleLength} characters.", null, null, null);
        }

        string? trimmedMetric = null;
        if (!string.IsNullOrWhiteSpace(targetMetric))
        {
            trimmedMetric = targetMetric.Trim();
            if (trimmedMetric.Length > MaxTargetMetricLength)
            {
                return ($"Target metric must not exceed {MaxTargetMetricLength} characters.", null, null, null);
            }
        }

        return (null, normalizedType, trimmedTitle, trimmedMetric);
    }

    public static (string? Error, string Timezone) ValidateDisplayTimezone(string? displayTimezone)
    {
        if (string.IsNullOrWhiteSpace(displayTimezone))
        {
            return (null, "UTC");
        }

        var trimmed = displayTimezone.Trim();
        if (trimmed.Length > MaxTimezoneLength)
        {
            return ($"Display timezone must not exceed {MaxTimezoneLength} characters.", "UTC");
        }

        if (!TimeZoneInfo.TryFindSystemTimeZoneById(trimmed, out _))
        {
            return ("Display timezone is not recognized.", "UTC");
        }

        return (null, trimmed);
    }

    public static string? ValidateProfileTextLimits(
        string? primaryGoal,
        string? availableEquipment,
        string? preferredTrainingStyles)
    {
        if (!string.IsNullOrWhiteSpace(primaryGoal) && primaryGoal.Trim().Length > MaxGoalTitleLength)
        {
            return $"Primary goal must not exceed {MaxGoalTitleLength} characters.";
        }

        if (!string.IsNullOrWhiteSpace(availableEquipment) && availableEquipment.Trim().Length > MaxEquipmentLength)
        {
            return $"Available equipment must not exceed {MaxEquipmentLength} characters.";
        }

        if (!string.IsNullOrWhiteSpace(preferredTrainingStyles) && preferredTrainingStyles.Trim().Length > MaxTrainingStylesLength)
        {
            return $"Preferred training styles must not exceed {MaxTrainingStylesLength} characters.";
        }

        return null;
    }

    public static (string? Error, string? Story) ValidateGymStory(string? gymStory)
    {
        if (string.IsNullOrWhiteSpace(gymStory))
        {
            return (null, null);
        }

        var trimmed = gymStory.Trim();
        if (trimmed.Length > MaxGymStoryLength)
        {
            return ($"Gym story must not exceed {MaxGymStoryLength} characters.", null);
        }

        return (null, trimmed);
    }

    public static string? ValidatePreferences(
        string? experienceLevel,
        string? availableEquipment,
        string? preferredTrainingStyles,
        string? themePreference,
        int? defaultReminderLeadMinutes,
        string? displayTimezone,
        string? sex = null)
    {
        if (!string.IsNullOrWhiteSpace(experienceLevel) && NormalizeExperienceLevel(experienceLevel) is null)
        {
            return "Experience level must be Beginner, Intermediate, or Advanced.";
        }

        if (!string.IsNullOrWhiteSpace(sex) && NormalizeSex(sex) is null)
        {
            return "Sex must be male or female.";
        }

        var textError = ValidateProfileTextLimits(null, availableEquipment, preferredTrainingStyles);
        if (textError is not null)
        {
            return textError;
        }

        if (!string.IsNullOrWhiteSpace(themePreference) && NormalizeThemePreference(themePreference) is null)
        {
            return "Theme preference must be dark, light, or system.";
        }

        if (defaultReminderLeadMinutes is < 0 or > 1440)
        {
            return "Default reminder lead minutes must be between 0 and 1440.";
        }

        if (displayTimezone is not null)
        {
            var (tzError, _) = ValidateDisplayTimezone(displayTimezone);
            if (tzError is not null)
            {
                return tzError;
            }
        }

        return null;
    }

    public static (string? Error, string[]? Normalized) ValidateExerciseRecordIds(
        string[]? ids,
        string fieldLabel)
    {
        if (ids is null)
        {
            return (null, null);
        }

        var normalized = new List<string>(ids.Length);
        var seen = new HashSet<string>(StringComparer.Ordinal);
        foreach (var raw in ids)
        {
            if (string.IsNullOrWhiteSpace(raw))
            {
                return ($"{fieldLabel} cannot contain empty exercise IDs.", null);
            }

            var trimmed = raw.Trim();
            if (trimmed.Length > MaxExerciseIdLength)
            {
                return ($"{fieldLabel} contains an exercise ID exceeding {MaxExerciseIdLength} characters.", null);
            }

            if (seen.Add(trimmed))
            {
                normalized.Add(trimmed);
            }
        }

        if (normalized.Count > MaxExerciseRecordSelectionCount)
        {
            return ($"You can select at most {MaxExerciseRecordSelectionCount} exercises.", null);
        }

        return (null, [.. normalized]);
    }

    public static (string? Error, byte[]? Bytes) ValidateAndDecodeAvatar(string? base64Data)
    {
        if (string.IsNullOrWhiteSpace(base64Data))
        {
            return ("Avatar image data is required.", null);
        }

        var trimmed = base64Data.Trim();
        if (trimmed.Length > MaxAvatarBase64Length)
        {
            return ("Avatar image must be under 1 MB.", null);
        }

        byte[] decoded;
        try
        {
            decoded = Convert.FromBase64String(trimmed);
        }
        catch (FormatException)
        {
            return ("Avatar image data must be valid base64.", null);
        }

        if (decoded.Length == 0 || decoded.Length > MaxAvatarDecodedBytes)
        {
            return ("Avatar image must be a WebP, JPEG, or PNG under 1 MB.", null);
        }

        var isJpeg = decoded.AsSpan().StartsWith(new byte[] { 0xFF, 0xD8, 0xFF });
        var isPng = decoded.AsSpan().StartsWith(new byte[] { 0x89, 0x50, 0x4E, 0x47 });
        var isWebp = decoded.Length >= 12
            && decoded.AsSpan(0, 4).SequenceEqual("RIFF"u8)
            && decoded.AsSpan(8, 4).SequenceEqual("WEBP"u8);
        if (!isJpeg && !isPng && !isWebp)
        {
            return ("Avatar image must be a WebP, JPEG, or PNG under 1 MB.", null);
        }

        return (null, decoded);
    }

    public static int ResolveEffectiveReminderLeadMinutes(
        int? requestedLeadMinutes,
        bool workoutRemindersEnabled,
        int defaultReminderLeadMinutes)
    {
        if (requestedLeadMinutes.HasValue)
        {
            return requestedLeadMinutes.Value;
        }

        if (!workoutRemindersEnabled)
        {
            return 0;
        }

        return Math.Clamp(defaultReminderLeadMinutes, 0, 1440);
    }
}
