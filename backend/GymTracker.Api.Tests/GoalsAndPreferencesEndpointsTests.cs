using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using GymTracker.Api.Data;
using GymTracker.Api.Endpoints;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class GoalsAndPreferencesEndpointsTests(PostgresApiFactory factory)
{
    private static readonly string SamplePngBase64 =
        Convert.ToBase64String(new byte[] { 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00 });

    private static readonly string SampleWebpBase64 =
        Convert.ToBase64String(new byte[]
        {
            (byte)'R', (byte)'I', (byte)'F', (byte)'F',
            0x1A, 0x00, 0x00, 0x00,
            (byte)'W', (byte)'E', (byte)'B', (byte)'P',
            (byte)'V', (byte)'P', (byte)'8', (byte)' '
        });

    [Theory]
    [InlineData("GET", "/api/users/u1/preferences")]
    [InlineData("PUT", "/api/users/u1/preferences")]
    [InlineData("GET", "/api/users/u1/goals")]
    [InlineData("POST", "/api/users/u1/goals")]
    [InlineData("PUT", "/api/users/u1/goals/00000000-0000-0000-0000-000000000001")]
    [InlineData("DELETE", "/api/users/u1/goals/00000000-0000-0000-0000-000000000001")]
    [InlineData("PUT", "/api/users/u1/avatar")]
    [InlineData("DELETE", "/api/users/u1/avatar")]
    [InlineData("POST", "/api/users/u1/gym-story/acknowledge")]
    [InlineData("POST", "/api/ai/review-gym-story")]
    public async Task Endpoints_RequireAuthentication(string method, string path)
    {
        using var client = factory.CreateClient();
        using var request = new HttpRequestMessage(new HttpMethod(method), path)
        {
            Content = JsonContent.Create(new { })
        };

        using var response = await client.SendAsync(request);
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);

        using var expiredClient = factory.CreateClient();
        var expiredJwt = PostgresApiFactory.CreateFirebaseJwt(
            uid: "u1",
            email: "u1@example.com",
            expiresAtUtc: DateTimeOffset.UtcNow.AddMinutes(-10));
        expiredClient.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", expiredJwt);
        using var expiredRequest = new HttpRequestMessage(new HttpMethod(method), path)
        {
            Content = JsonContent.Create(new { })
        };
        using var expiredResponse = await expiredClient.SendAsync(expiredRequest);
        Assert.Equal(HttpStatusCode.Unauthorized, expiredResponse.StatusCode);
    }

    [Fact]
    public async Task NonOwnerRequests_AreRejectedWith403Forbidden()
    {
        var ownerUid = $"pref-owner-{Guid.NewGuid():N}";
        var intruderUid = $"pref-intruder-{Guid.NewGuid():N}";
        using var owner = factory.CreateAuthenticatedClient(ownerUid);
        using var intruder = factory.CreateAuthenticatedClient(intruderUid);

        using var create = await owner.PostAsJsonAsync(
            $"/api/users/{ownerUid}/goals",
            new UpsertGoalRequest("Strength", "Bench 100 kg", "3x5 @ 100 kg"));
        Assert.Equal(HttpStatusCode.Created, create.StatusCode);
        var goal = await create.Content.ReadFromJsonAsync<UserGoalResponse>();
        Assert.NotNull(goal);

        Assert.Equal(HttpStatusCode.Forbidden, (await intruder.GetAsync($"/api/users/{ownerUid}/preferences")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await intruder.PutAsJsonAsync($"/api/users/{ownerUid}/preferences", new { allowFriendRequests = true })).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await intruder.GetAsync($"/api/users/{ownerUid}/goals")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await intruder.PostAsJsonAsync($"/api/users/{ownerUid}/goals", new UpsertGoalRequest("Endurance", "Hijack"))).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await intruder.PutAsJsonAsync($"/api/users/{ownerUid}/goals/{goal.Id}", new UpsertGoalRequest("Endurance", "Hijack"))).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await intruder.DeleteAsync($"/api/users/{ownerUid}/goals/{goal.Id}")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await intruder.PutAsJsonAsync($"/api/users/{ownerUid}/avatar", new UpdateAvatarRequest(SamplePngBase64))).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await intruder.DeleteAsync($"/api/users/{ownerUid}/avatar")).StatusCode);
    }

    [Fact]
    public async Task StructuredGoalsCrud_EnforcesSinglePrimary_MirrorsPrimaryGoal_AndPersists()
    {
        var uid = $"goals-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);

        // 1. Create first Strength goal -> auto-promoted to primary & mirrored on profile.
        using var firstRes = await client.PostAsJsonAsync(
            $"/api/users/{uid}/goals",
            new UpsertGoalRequest("strength", "Bench 100 kg", "100 kg x 5", new DateOnly(2027, 3, 1)));
        Assert.Equal(HttpStatusCode.Created, firstRes.StatusCode);
        var first = await firstRes.Content.ReadFromJsonAsync<UserGoalResponse>();
        Assert.NotNull(first);
        Assert.Equal("Strength", first.GoalType);
        Assert.True(first.IsPrimary);
        Assert.True(first.IsActive);

        var profile1 = await client.GetFromJsonAsync<UserProfileResponse>($"/api/users/{uid}/profile");
        Assert.Equal("Bench 100 kg", profile1?.PrimaryGoal);

        // 2. Create Hypertrophy goal as new primary -> demotes first goal atomically.
        using var secondRes = await client.PostAsJsonAsync(
            $"/api/users/{uid}/goals",
            new UpsertGoalRequest("Hypertrophy", "Build upper-body mass", "16 weekly chest sets", IsPrimary: true));
        Assert.Equal(HttpStatusCode.Created, secondRes.StatusCode);
        var second = await secondRes.Content.ReadFromJsonAsync<UserGoalResponse>();
        Assert.NotNull(second);
        Assert.True(second.IsPrimary);

        // 3. Create Endurance secondary goal -> stays non-primary.
        using var thirdRes = await client.PostAsJsonAsync(
            $"/api/users/{uid}/goals",
            new UpsertGoalRequest("Endurance", "Train 4 times weekly", "4 sessions/week", IsPrimary: false));
        Assert.Equal(HttpStatusCode.Created, thirdRes.StatusCode);

        var allGoals = await client.GetFromJsonAsync<List<UserGoalResponse>>($"/api/users/{uid}/goals");
        Assert.NotNull(allGoals);
        Assert.Equal(3, allGoals.Count);
        Assert.Single(allGoals, g => g.IsPrimary);
        Assert.Equal(second.Id, allGoals.Single(g => g.IsPrimary).Id);

        var profile2 = await client.GetFromJsonAsync<UserProfileResponse>($"/api/users/{uid}/profile");
        Assert.Equal("Build upper-body mass", profile2?.PrimaryGoal);

        // 4. Edit primary goal title -> mirrored immediately.
        using var editRes = await client.PutAsJsonAsync(
            $"/api/users/{uid}/goals/{second.Id}",
            new UpsertGoalRequest("Hypertrophy", "Lean hypertrophy block", "18 weekly sets", IsPrimary: true, IsActive: true));
        Assert.Equal(HttpStatusCode.OK, editRes.StatusCode);
        var profile3 = await client.GetFromJsonAsync<UserProfileResponse>($"/api/users/{uid}/profile");
        Assert.Equal("Lean hypertrophy block", profile3?.PrimaryGoal);

        // 5. Delete primary goal -> promotes next active goal & updates mirror.
        using var deleteRes = await client.DeleteAsync($"/api/users/{uid}/goals/{second.Id}");
        Assert.Equal(HttpStatusCode.NoContent, deleteRes.StatusCode);

        var remaining = await client.GetFromJsonAsync<List<UserGoalResponse>>($"/api/users/{uid}/goals");
        Assert.NotNull(remaining);
        Assert.Equal(2, remaining.Count);
        var promoted = Assert.Single(remaining, g => g.IsPrimary);
        var profile4 = await client.GetFromJsonAsync<UserProfileResponse>($"/api/users/{uid}/profile");
        Assert.Equal(promoted.Title, profile4?.PrimaryGoal);
    }

    [Fact]
    public async Task Preferences_PartialCategoryUpdatePreservesOtherFields_AndInvalidWriteDoesNotOverwrite()
    {
        var uid = $"prefs-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);

        // Complete onboarding with structured primary goal + avatar; onboarding saves no social consent.
        using var onboard = await client.PutAsJsonAsync(
            $"/api/users/{uid}/onboarding",
            new
            {
                displayName = "Selim Efe",
                age = 23,
                heightCm = 182m,
                weightKg = 81m,
                experienceLevel = "Intermediate",
                primaryGoal = "Get stronger on main lifts",
                availableEquipment = "Full Gym",
                displayTimezone = "Europe/Istanbul",
                preferredTrainingStyles = "Strength training",
                themePreference = "dark",
                workoutRemindersEnabled = true,
                defaultReminderLeadMinutes = 15,
                primaryGoalType = "Strength",
                primaryGoalTargetMetric = "Squat 140 kg",
                avatarData = SamplePngBase64,
                sex = "Female"
            });
        Assert.Equal(HttpStatusCode.OK, onboard.StatusCode);
        var onboardRaw = await onboard.Content.ReadAsStringAsync();
        Assert.DoesNotContain("allowTracking", onboardRaw, StringComparison.OrdinalIgnoreCase);
        using (var onboardJson = JsonDocument.Parse(onboardRaw))
        {
            Assert.False(onboardJson.RootElement.GetProperty("allowFriendRequests").GetBoolean());
            Assert.False(onboardJson.RootElement.GetProperty("allowWorkoutSharing").GetBoolean());
            Assert.False(onboardJson.RootElement.GetProperty("friendRequestsPromptAnswered").GetBoolean());
            Assert.False(onboardJson.RootElement.GetProperty("workoutSharingPromptDismissed").GetBoolean());
        }
        var onboardedProfile = JsonSerializer.Deserialize<UserProfileResponse>(onboardRaw, JsonSerializerOptions.Web);
        Assert.Equal("female", onboardedProfile?.Sex);

        var goalsAfterOnboarding = await client.GetFromJsonAsync<List<UserGoalResponse>>($"/api/users/{uid}/goals");
        Assert.NotNull(goalsAfterOnboarding);
        var primaryGoal = Assert.Single(goalsAfterOnboarding);
        Assert.Equal("Strength", primaryGoal.GoalType);
        Assert.Equal("Get stronger on main lifts", primaryGoal.Title);
        Assert.Equal("Squat 140 kg", primaryGoal.TargetMetric);

        // New canonical goal types (FatLoss & OverallFitness) persist through manual goals CRUD.
        using var fatLossResp = await client.PostAsJsonAsync(
            $"/api/users/{uid}/goals",
            new UpsertGoalRequest("FatLoss", "Lose body fat", "Lose 5 kg", null, false, true));
        Assert.Equal(HttpStatusCode.Created, fatLossResp.StatusCode);
        var fatLossGoal = await fatLossResp.Content.ReadFromJsonAsync<UserGoalResponse>();
        Assert.Equal("FatLoss", fatLossGoal?.GoalType);

        using var overallResp = await client.PostAsJsonAsync(
            $"/api/users/{uid}/goals",
            new UpsertGoalRequest("overallfitness", "Improve overall fitness", null, null, false, true));
        Assert.Equal(HttpStatusCode.Created, overallResp.StatusCode);
        var overallGoal = await overallResp.Content.ReadFromJsonAsync<UserGoalResponse>();
        Assert.Equal("OverallFitness", overallGoal?.GoalType);

        // Prompt flags persist independently of friend-request and workout-sharing gates.
        using var promptOnlyUpdate = await client.PutAsJsonAsync(
            $"/api/users/{uid}/preferences",
            new
            {
                friendRequestsPromptAnswered = true,
                workoutSharingPromptDismissed = true
            });
        Assert.Equal(HttpStatusCode.OK, promptOnlyUpdate.StatusCode);
        var promptOnlyRaw = await promptOnlyUpdate.Content.ReadAsStringAsync();
        Assert.DoesNotContain("allowTracking", promptOnlyRaw, StringComparison.OrdinalIgnoreCase);
        using (var promptJson = JsonDocument.Parse(promptOnlyRaw))
        {
            Assert.False(promptJson.RootElement.GetProperty("allowFriendRequests").GetBoolean());
            Assert.False(promptJson.RootElement.GetProperty("allowWorkoutSharing").GetBoolean());
            Assert.True(promptJson.RootElement.GetProperty("friendRequestsPromptAnswered").GetBoolean());
            Assert.True(promptJson.RootElement.GetProperty("workoutSharingPromptDismissed").GetBoolean());
        }

        // UC-02 A2: Update ONLY privacy preferences -> demographics, equipment, reminders, and prompt flags stay intact.
        using var privacyUpdate = await client.PutAsJsonAsync(
            $"/api/users/{uid}/preferences",
            new
            {
                allowFriendRequests = false,
                allowWorkoutSharing = true
            });
        Assert.Equal(HttpStatusCode.OK, privacyUpdate.StatusCode);
        var privacyRaw = await privacyUpdate.Content.ReadAsStringAsync();
        Assert.DoesNotContain("allowTracking", privacyRaw, StringComparison.OrdinalIgnoreCase);
        using (var privacyJson = JsonDocument.Parse(privacyRaw))
        {
            Assert.False(privacyJson.RootElement.GetProperty("allowFriendRequests").GetBoolean());
            Assert.True(privacyJson.RootElement.GetProperty("allowWorkoutSharing").GetBoolean());
            Assert.True(privacyJson.RootElement.GetProperty("friendRequestsPromptAnswered").GetBoolean());
            Assert.True(privacyJson.RootElement.GetProperty("workoutSharingPromptDismissed").GetBoolean());
        }
        var prefs = JsonSerializer.Deserialize<UserPreferencesResponse>(privacyRaw, JsonSerializerOptions.Web);
        Assert.NotNull(prefs);
        Assert.False(prefs.AllowFriendRequests);
        Assert.True(prefs.AllowWorkoutSharing);
        Assert.Equal("Intermediate", prefs.ExperienceLevel);
        Assert.Equal("Full Gym", prefs.AvailableEquipment);
        Assert.Equal(15, prefs.DefaultReminderLeadMinutes);
        Assert.Equal("Europe/Istanbul", prefs.DisplayTimezone);
        Assert.Equal("female", prefs.Sex);

        // Update sex via preferences -> persisted without touching other fields.
        using var sexUpdate = await client.PutAsJsonAsync(
            $"/api/users/{uid}/preferences",
            new UpdatePreferencesRequest(Sex: "Male"));
        Assert.Equal(HttpStatusCode.OK, sexUpdate.StatusCode);
        var sexUpdatedPrefs = await sexUpdate.Content.ReadFromJsonAsync<UserPreferencesResponse>();
        Assert.Equal("male", sexUpdatedPrefs?.Sex);

        // Invalid sex returns 400 and preserves previous value.
        using var invalidSex = await client.PutAsJsonAsync(
            $"/api/users/{uid}/preferences",
            new UpdatePreferencesRequest(Sex: "other"));
        Assert.Equal(HttpStatusCode.BadRequest, invalidSex.StatusCode);

        // UC-02 E1: Invalid preference payload returns 400 and leaves saved values untouched.
        using var invalidPrefs = await client.PutAsJsonAsync(
            $"/api/users/{uid}/preferences",
            new UpdatePreferencesRequest(
                DisplayTimezone: "Mars/Phobos",
                DefaultReminderLeadMinutes: 5000));
        Assert.Equal(HttpStatusCode.BadRequest, invalidPrefs.StatusCode);

        var profileAfterInvalid = await client.GetFromJsonAsync<UserProfileResponse>($"/api/users/{uid}/profile");
        Assert.NotNull(profileAfterInvalid);
        Assert.Equal("Selim Efe", profileAfterInvalid.DisplayName);
        Assert.Equal(23, profileAfterInvalid.Age);
        Assert.Equal("Europe/Istanbul", profileAfterInvalid.DisplayTimezone);
        Assert.Equal(15, profileAfterInvalid.DefaultReminderLeadMinutes);
        Assert.False(profileAfterInvalid.AllowFriendRequests);
        Assert.True(profileAfterInvalid.AllowWorkoutSharing);
        Assert.Equal(SamplePngBase64, profileAfterInvalid.AvatarData);
        Assert.Equal("male", profileAfterInvalid.Sex);

        // Replace avatar with WebP -> accepted and stored cleanly.
        using var webpAvatar = await client.PutAsJsonAsync(
            $"/api/users/{uid}/avatar",
            new UpdateAvatarRequest(SampleWebpBase64));
        Assert.Equal(HttpStatusCode.OK, webpAvatar.StatusCode);
        var profileWithWebp = await client.GetFromJsonAsync<UserProfileResponse>($"/api/users/{uid}/profile");
        Assert.Equal(SampleWebpBase64, profileWithWebp?.AvatarData);

        // Delete avatar -> cleared cleanly.
        using var deleteAvatar = await client.DeleteAsync($"/api/users/{uid}/avatar");
        Assert.Equal(HttpStatusCode.NoContent, deleteAvatar.StatusCode);
        var profileAfterAvatarDelete = await client.GetFromJsonAsync<UserProfileResponse>($"/api/users/{uid}/profile");
        Assert.Null(profileAfterAvatarDelete?.AvatarData);
    }

    [Fact]
    public async Task ScheduledSessions_UseUserSavedReminderPreferenceInsteadOfHardcoded30()
    {
        var uid = $"sched-pref-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);

        // Set user default lead time to 15 min.
        using var set15 = await client.PutAsJsonAsync(
            $"/api/users/{uid}/preferences",
            new UpdatePreferencesRequest(
                DisplayTimezone: "UTC",
                WorkoutRemindersEnabled: true,
                DefaultReminderLeadMinutes: 15));
        Assert.Equal(HttpStatusCode.OK, set15.StatusCode);

        // Create session without specifying reminderLeadMinutes -> inherits 15, NOT hardcoded 30.
        using var create15 = await client.PostAsJsonAsync(
            "/api/scheduled-sessions",
            new ScheduleSessionRequest("2028-04-10T18:00:00"));
        Assert.Equal(HttpStatusCode.Created, create15.StatusCode);
        var session15 = await create15.Content.ReadFromJsonAsync<ScheduledSessionResponse>();
        Assert.NotNull(session15);
        Assert.Equal(15, session15.ReminderLeadMinutes);

        // Disable reminders -> new session without explicit lead time defaults to 0.
        using var disable = await client.PutAsJsonAsync(
            $"/api/users/{uid}/preferences",
            new UpdatePreferencesRequest(WorkoutRemindersEnabled: false));
        Assert.Equal(HttpStatusCode.OK, disable.StatusCode);

        using var createOff = await client.PostAsJsonAsync(
            "/api/scheduled-sessions",
            new ScheduleSessionRequest("2028-04-11T18:00:00"));
        Assert.Equal(HttpStatusCode.Created, createOff.StatusCode);
        var sessionOff = await createOff.Content.ReadFromJsonAsync<ScheduledSessionResponse>();
        Assert.NotNull(sessionOff);
        Assert.Equal(0, sessionOff.ReminderLeadMinutes);
    }

    [Fact]
    public async Task ProfileValidation_RejectsOversizedGoalEquipmentAndInvalidTimezoneWith400()
    {
        var uid = $"val-bounds-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);

        using var longGoal = await client.PutAsJsonAsync(
            $"/api/users/{uid}/profile",
            new UpdateProfileRequest("Selim", 23, 180m, 80m, "Intermediate", new string('g', 65), "Barbell", "UTC"));
        Assert.Equal(HttpStatusCode.BadRequest, longGoal.StatusCode);

        using var longEquipment = await client.PutAsJsonAsync(
            $"/api/users/{uid}/profile",
            new UpdateProfileRequest("Selim", 23, 180m, 80m, "Intermediate", "Strength", new string('e', 513), "UTC"));
        Assert.Equal(HttpStatusCode.BadRequest, longEquipment.StatusCode);

        using var badTimezone = await client.PutAsJsonAsync(
            $"/api/users/{uid}/profile",
            new UpdateProfileRequest("Selim", 23, 180m, 80m, "Intermediate", "Strength", "Barbell", "Mars/Phobos"));
        Assert.Equal(HttpStatusCode.BadRequest, badTimezone.StatusCode);
    }

    [Fact]
    public async Task AiPlanningEndpoints_WorkWithMirroredStructuredGoalAndEquipment()
    {
        var uid = $"ai-goal-sync-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);

        using var pref = await client.PutAsJsonAsync(
            $"/api/users/{uid}/preferences",
            new UpdatePreferencesRequest(
                ExperienceLevel: "Intermediate",
                AvailableEquipment: "Barbell, Dumbbells"));
        Assert.Equal(HttpStatusCode.OK, pref.StatusCode);

        using var goal = await client.PostAsJsonAsync(
            $"/api/users/{uid}/goals",
            new UpsertGoalRequest("Strength", "Increase squat and bench"));
        Assert.Equal(HttpStatusCode.Created, goal.StatusCode);

        using var suggestion = await client.PostAsync("/api/ai/goal-suggestion", null);
        Assert.Equal(HttpStatusCode.OK, suggestion.StatusCode);

        using var proposal = await client.PostAsync("/api/ai/program-proposal", null);
        Assert.Equal(HttpStatusCode.OK, proposal.StatusCode);
    }

    [Fact]
    public async Task OnboardingWithoutExperienceLevel_AndGymStoryAiReview_StoresHiddenNoteAndOneTimeProfileFlag()
    {
        var uid = $"story-user-{Guid.NewGuid():N}";
        var intruderUid = $"story-intruder-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);
        using var intruder = factory.CreateAuthenticatedClient(intruderUid);

        // Complete onboarding WITHOUT experienceLevel (removed from onboarding UI) and WITH gymStory.
        const string story = "Trained 3 days a week last year, recovering from minor left shoulder tightness.";
        using var onboardingResponse = await client.PutAsJsonAsync(
            $"/api/users/{uid}/onboarding",
            new CompleteOnboardingRequest(
                DisplayName: "Selim Efe",
                Age: 23,
                HeightCm: 180m,
                WeightKg: 80m,
                ExperienceLevel: null,
                PrimaryGoal: "Build lean muscle safely",
                AvailableEquipment: "Full Gym",
                DisplayTimezone: "Europe/Istanbul",
                PrimaryGoalType: "Hypertrophy",
                GymStory: story));
        Assert.Equal(HttpStatusCode.OK, onboardingResponse.StatusCode);

        var onboarded = await onboardingResponse.Content.ReadFromJsonAsync<UserProfileResponse>();
        Assert.NotNull(onboarded);
        Assert.Equal("Beginner", onboarded.ExperienceLevel);
        Assert.Equal(story, onboarded.GymStory);
        Assert.False(onboarded.GymStoryProfileViewed);

        // Invoke AI gateway to read story and write private server-side review in PostgreSQL.
        using var reviewResponse = await client.PostAsJsonAsync(
            "/api/ai/review-gym-story",
            new ReviewGymStoryRequest());
        Assert.Equal(HttpStatusCode.OK, reviewResponse.StatusCode);

        var reviewJson = await reviewResponse.Content.ReadAsStringAsync();
        Assert.DoesNotContain("internalReview", reviewJson, StringComparison.OrdinalIgnoreCase);
        Assert.DoesNotContain("aiInternalReview", reviewJson, StringComparison.OrdinalIgnoreCase);

        var reviewPayload = JsonSerializer.Deserialize<GymStoryReviewResponse>(
            reviewJson,
            new JsonSerializerOptions(JsonSerializerDefaults.Web));
        Assert.NotNull(reviewPayload);
        Assert.True(reviewPayload.Reviewed);

        // Verify the private AI review was persisted in PostgreSQL directly.
        using (var scope = factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            var savedAccount = await db.UserAccounts.AsNoTracking()
                .SingleAsync(x => x.FirebaseUid == uid);
            Assert.False(string.IsNullOrWhiteSpace(savedAccount.AiInternalReview));
            Assert.NotNull(savedAccount.AiInternalReviewUpdatedAtUtc);
        }

        // Verify profile and preferences HTTP responses NEVER leak aiInternalReview.
        var profileRaw = await client.GetStringAsync($"/api/users/{uid}/profile");
        Assert.DoesNotContain("aiInternalReview", profileRaw, StringComparison.OrdinalIgnoreCase);
        Assert.DoesNotContain("internalReview", profileRaw, StringComparison.OrdinalIgnoreCase);

        var prefsRaw = await client.GetStringAsync($"/api/users/{uid}/preferences");
        Assert.DoesNotContain("aiInternalReview", prefsRaw, StringComparison.OrdinalIgnoreCase);

        // Non-owner cannot acknowledge another user's gym story.
        using var forbiddenAck = await intruder.PostAsync($"/api/users/{uid}/gym-story/acknowledge", null);
        Assert.Equal(HttpStatusCode.Forbidden, forbiddenAck.StatusCode);

        // Owner acknowledges one-time profile display and flag persists across reloads.
        using var ackResponse = await client.PostAsync($"/api/users/{uid}/gym-story/acknowledge", null);
        Assert.Equal(HttpStatusCode.NoContent, ackResponse.StatusCode);

        var reloadedProfile = await client.GetFromJsonAsync<UserProfileResponse>($"/api/users/{uid}/profile");
        Assert.NotNull(reloadedProfile);
        Assert.True(reloadedProfile.GymStoryProfileViewed);
    }

    [Fact]
    public async Task ProfileUpdate_PreservesExistingGoalsAndPreferencesWhenOmitted()
    {
        var uid = $"profile-preserve-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);

        using var onboardingRes = await client.PutAsJsonAsync(
            $"/api/users/{uid}/onboarding",
            new CompleteOnboardingRequest(
                DisplayName: "Efe",
                Age: 24,
                HeightCm: 180m,
                WeightKg: 78m,
                ExperienceLevel: "Intermediate",
                PrimaryGoal: "Bench 120 kg",
                AvailableEquipment: "Full Gym",
                DisplayTimezone: "Europe/Istanbul",
                PreferredTrainingStyles: "Strength training",
                PrimaryGoalType: "Strength"));
        Assert.Equal(HttpStatusCode.OK, onboardingRes.StatusCode);

        using var updateRes = await client.PutAsJsonAsync(
            $"/api/users/{uid}/profile",
            new UpdateProfileRequest(
                DisplayName: "Efe Updated",
                Age: 25,
                HeightCm: 181m,
                WeightKg: 79m,
                ExperienceLevel: null,
                PrimaryGoal: null,
                AvailableEquipment: null,
                DisplayTimezone: null));
        Assert.Equal(HttpStatusCode.OK, updateRes.StatusCode);

        var profile = await client.GetFromJsonAsync<UserProfileResponse>($"/api/users/{uid}/profile");
        Assert.NotNull(profile);
        Assert.Equal("Efe Updated", profile.DisplayName);
        Assert.Equal(25, profile.Age);
        Assert.Equal(181m, profile.HeightCm);
        Assert.Equal(79m, profile.WeightKg);
        Assert.Equal("Intermediate", profile.ExperienceLevel);
        Assert.Equal("Bench 120 kg", profile.PrimaryGoal);
        Assert.Equal("Full Gym", profile.AvailableEquipment);
        Assert.Equal("Strength training", profile.PreferredTrainingStyles);
        Assert.Equal("Europe/Istanbul", profile.DisplayTimezone);

        var goals = await client.GetFromJsonAsync<List<UserGoalResponse>>($"/api/users/{uid}/goals");
        Assert.NotNull(goals);
        var primaryGoal = Assert.Single(goals);
        Assert.Equal("Bench 120 kg", primaryGoal.Title);
        Assert.True(primaryGoal.IsPrimary);
    }
}
