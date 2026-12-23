using System.Security.Claims;
using GymTracker.Api.Auth;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Data;

internal static class UserAccountPersistence
{
    public static Task EnsureExistsAsync(
        GymTrackerDbContext db,
        ClaimsPrincipal principal,
        DateTimeOffset now,
        CancellationToken cancellationToken) =>
        db.Database.ExecuteSqlInterpolatedAsync($"""
            INSERT INTO user_accounts
                (firebase_uid, email, auth_provider, display_name, display_timezone,
                 theme_preference, workout_reminders_enabled, default_reminder_lead_minutes,
                 allow_friend_requests, allow_workout_sharing,
                 friend_requests_prompt_answered, workout_sharing_prompt_dismissed,
                 gym_story_profile_viewed, onboarding_completed, created_at_utc, updated_at_utc)
            VALUES
                ({principal.GetFirebaseUid()!}, {principal.GetEmail()}, {principal.GetSignInProvider()},
                 '', 'UTC', 'dark', TRUE, 30, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, {now}, {now})
            ON CONFLICT (firebase_uid) DO NOTHING
            """, cancellationToken);
}
