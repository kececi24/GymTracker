using System.Net;
using System.Net.Http.Json;
using GymTracker.Api.Endpoints;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class JointWorkoutEndpointsTests(PostgresApiFactory factory)
{
    private const string InvitationsPath = "/api/joint-workout-invitations";
    private const string JointWorkoutsPath = "/api/joint-workouts";
    private const string SessionsPath = "/api/scheduled-sessions";
    private const string LocalStart = "2028-03-27T18:30:00";

    [Theory]
    [InlineData("POST", SessionsPath + "/00000000-0000-0000-0000-000000000001/invitations")]
    [InlineData("GET", InvitationsPath)]
    [InlineData("GET", InvitationsPath + "/00000000-0000-0000-0000-000000000001")]
    [InlineData("PUT", InvitationsPath + "/00000000-0000-0000-0000-000000000001/response")]
    [InlineData("DELETE", JointWorkoutsPath + "/00000000-0000-0000-0000-000000000001")]
    public async Task JointWorkoutEndpoints_RequireAuthentication(string method, string path)
    {
        using var client = factory.CreateClient();
        using var request = new HttpRequestMessage(new HttpMethod(method), path);
        if (method is "POST" or "PUT")
        {
            request.Content = JsonContent.Create(new { inviteeUid = "someone" });
        }

        using var response = await client.SendAsync(request);

        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task InvitationLifecycle_IsParticipantScoped_AndWorkoutLogsRemainIndependent()
    {
        var (ownerUid, owner) = await NewUserAsync();
        var (inviteeUid, invitee) = await NewUserAsync();
        var (secondInviteeUid, secondInvitee) = await NewUserAsync();
        var (_, stranger) = await NewUserAsync();
        using (owner)
        using (invitee)
        using (secondInvitee)
        using (stranger)
        {
            var session = await CreateSessionAsync(owner);
            var invitation = await InviteAsync(owner, session.Id, inviteeUid, HttpStatusCode.Created);
            var secondInvitation = await InviteAsync(owner, session.Id, secondInviteeUid, HttpStatusCode.Created);
            Assert.Equal("pending", invitation.Status);
            Assert.Equal("owner", invitation.Role);
            Assert.Equal(inviteeUid, invitation.ParticipantUid);

            var location = ResponseLocation(invitation.Id);
            var ownerRead = await ReadInvitationAsync(owner, location, HttpStatusCode.OK);
            var inviteeRead = await ReadInvitationAsync(invitee, location, HttpStatusCode.OK);
            Assert.Equal(invitation, ownerRead);
            Assert.Equal(ownerUid, inviteeRead.ParticipantUid);
            Assert.Equal("invitee", inviteeRead.Role);
            using (var crossInviteeRead = await invitee.GetAsync(ResponseLocation(secondInvitation.Id)))
            {
                Assert.Equal(HttpStatusCode.Forbidden, crossInviteeRead.StatusCode);
            }
            using (var strangerRead = await stranger.GetAsync(location))
            {
                Assert.Equal(HttpStatusCode.Forbidden, strangerRead.StatusCode);
            }

            var ownerList = await owner.GetFromJsonAsync<List<InvitationResponse>>(InvitationsPath);
            var inviteeList = await invitee.GetFromJsonAsync<List<InvitationResponse>>(InvitationsPath);
            var secondInviteeList = await secondInvitee.GetFromJsonAsync<List<InvitationResponse>>(InvitationsPath);
            var strangerList = await stranger.GetFromJsonAsync<List<InvitationResponse>>(InvitationsPath);
            Assert.Equal(2, ownerList!.Count);
            Assert.Contains(ownerList, item => item.Id == invitation.Id);
            Assert.Contains(ownerList, item => item.Id == secondInvitation.Id);
            Assert.Equal(inviteeRead, Assert.Single(inviteeList!));
            Assert.Equal(secondInvitation with { Role = "invitee", ParticipantUid = ownerUid }, Assert.Single(secondInviteeList!));
            Assert.Empty(strangerList!);

            var responsePath = $"{location}/response";
            using var accept = await invitee.PutAsJsonAsync(responsePath, new { decision = "accepted" });
            var accepted = await ReadInvitationAsync(accept, HttpStatusCode.OK);
            Assert.Equal("accepted", accepted.Status);
            Assert.NotNull(accepted.RespondedAtUtc);

            using var acceptRetry = await invitee.PutAsJsonAsync(responsePath, new { decision = "accepted" });
            var repeated = await ReadInvitationAsync(acceptRetry, HttpStatusCode.OK);
            Assert.Equal(accepted, repeated);

            var ownerWorkout = await CreateWorkoutAsync(owner);
            var inviteeWorkout = await CreateWorkoutAsync(invitee);
            Assert.NotEqual(ownerWorkout.Id, inviteeWorkout.Id);
            var ownerHistory = await owner.GetFromJsonAsync<List<WorkoutResponse>>("/api/workouts");
            var inviteeHistory = await invitee.GetFromJsonAsync<List<WorkoutResponse>>("/api/workouts");
            Assert.Equal(ownerWorkout.Id, Assert.Single(ownerHistory!).Id);
            Assert.Equal(inviteeWorkout.Id, Assert.Single(inviteeHistory!).Id);

            using var ownerCannotReadInviteeLog = await owner.GetAsync($"/api/workouts/{inviteeWorkout.Id}");
            using var inviteeCannotReadOwnerLog = await invitee.GetAsync($"/api/workouts/{ownerWorkout.Id}");
            Assert.Equal(HttpStatusCode.Forbidden, ownerCannotReadInviteeLog.StatusCode);
            Assert.Equal(HttpStatusCode.Forbidden, inviteeCannotReadOwnerLog.StatusCode);
        }
    }

    [Fact]
    public async Task DeclineIsIdempotent_TerminalResponseCannotChange_AndRepeatInviteReturnsCurrentState()
    {
        var (inviteeUid, invitee) = await NewUserAsync();
        using (invitee)
        using (var owner = factory.CreateAuthenticatedClient($"owner-{Guid.NewGuid():N}"))
        {
            var session = await CreateSessionAsync(owner);
            var pending = await InviteAsync(owner, session.Id, inviteeUid, HttpStatusCode.Created);
            var path = $"{ResponseLocation(pending.Id)}/response";

            using var decline = await invitee.PutAsJsonAsync(path, new { decision = "declined" });
            var declined = await ReadInvitationAsync(decline, HttpStatusCode.OK);
            using var declineRetry = await invitee.PutAsJsonAsync(path, new { decision = "declined" });
            Assert.Equal(declined, await ReadInvitationAsync(declineRetry, HttpStatusCode.OK));

            using var acceptAfterDecline = await invitee.PutAsJsonAsync(path, new { decision = "accepted" });
            Assert.Equal(HttpStatusCode.Conflict, acceptAfterDecline.StatusCode);

            var repeatedInvite = await InviteAsync(owner, session.Id, inviteeUid, HttpStatusCode.OK);
            Assert.Equal(declined with
            {
                Role = "owner",
                ParticipantUid = inviteeUid,
                ParticipantDisplayName = "Joint workout tester"
            }, repeatedInvite);
        }
    }

    [Fact]
    public async Task OnlyOwnerCanInvite_OnlyInviteeCanRespond_AndOnlyAcceptedParticipantCanCancel()
    {
        var (inviteeUid, invitee) = await NewUserAsync();
        using (invitee)
        using (var owner = factory.CreateAuthenticatedClient($"owner-{Guid.NewGuid():N}"))
        using (var stranger = factory.CreateAuthenticatedClient($"stranger-{Guid.NewGuid():N}"))
        {
            var session = await CreateSessionAsync(owner);
            using var nonOwnerInvite = await stranger.PostAsJsonAsync(
                $"{SessionsPath}/{session.Id}/invitations", new { inviteeUid });
            Assert.Equal(HttpStatusCode.Forbidden, nonOwnerInvite.StatusCode);

            var pending = await InviteAsync(owner, session.Id, inviteeUid, HttpStatusCode.Created);
            var invitationPath = ResponseLocation(pending.Id);
            using var strangerResponse = await stranger.PutAsJsonAsync(
                $"{invitationPath}/response", new { decision = "accepted" });
            Assert.Equal(HttpStatusCode.Forbidden, strangerResponse.StatusCode);

            using var pendingCancel = await invitee.DeleteAsync($"{JointWorkoutsPath}/{session.Id}");
            Assert.Equal(HttpStatusCode.Forbidden, pendingCancel.StatusCode);

            using var accept = await invitee.PutAsJsonAsync(
                $"{invitationPath}/response", new { decision = "accepted" });
            Assert.Equal(HttpStatusCode.OK, accept.StatusCode);

            using var guestCancel = await invitee.DeleteAsync($"{JointWorkoutsPath}/{session.Id}");
            var cancelled = await ReadCancellationAsync(guestCancel, HttpStatusCode.OK);
            Assert.NotNull(cancelled.CancelledAtUtc);

            using var ownerCancelRetry = await owner.DeleteAsync($"{JointWorkoutsPath}/{session.Id}");
            Assert.Equal(cancelled, await ReadCancellationAsync(ownerCancelRetry, HttpStatusCode.OK));

            var cancelledInvitation = await ReadInvitationAsync(owner, invitationPath, HttpStatusCode.OK);
            Assert.Equal(cancelled.CancelledAtUtc, cancelledInvitation.CancelledAtUtc);

            using var strangerCancel = await stranger.DeleteAsync($"{JointWorkoutsPath}/{session.Id}");
            Assert.Equal(HttpStatusCode.Forbidden, strangerCancel.StatusCode);
        }
    }

    [Fact]
    public async Task OwnerCancellationBlocksResponsesAndInvites_AndJointCancelRejectsOrdinarySessions()
    {
        var (inviteeUid, invitee) = await NewUserAsync();
        using (invitee)
        using (var owner = factory.CreateAuthenticatedClient($"owner-{Guid.NewGuid():N}"))
        {
            var session = await CreateSessionAsync(owner);
            var invitation = await InviteAsync(owner, session.Id, inviteeUid, HttpStatusCode.Created);
            using var ownerCancel = await owner.DeleteAsync($"{SessionsPath}/{session.Id}");
            Assert.Equal(HttpStatusCode.OK, ownerCancel.StatusCode);

            using var acceptAfterCancel = await invitee.PutAsJsonAsync(
                $"{ResponseLocation(invitation.Id)}/response", new { decision = "accepted" });
            Assert.Equal(HttpStatusCode.Conflict, acceptAfterCancel.StatusCode);
            using var inviteAfterCancel = await owner.PostAsJsonAsync(
                $"{SessionsPath}/{session.Id}/invitations", new { inviteeUid });
            Assert.Equal(HttpStatusCode.Conflict, inviteAfterCancel.StatusCode);

            var ordinarySession = await CreateSessionAsync(owner);
            using var invalidJointCancel = await owner.DeleteAsync($"{JointWorkoutsPath}/{ordinarySession.Id}");
            Assert.Equal(HttpStatusCode.NotFound, invalidJointCancel.StatusCode);
            using var ordinaryCancel = await owner.DeleteAsync($"{SessionsPath}/{ordinarySession.Id}");
            Assert.Equal(HttpStatusCode.OK, ordinaryCancel.StatusCode);
        }
    }

    [Fact]
    public async Task InviteValidationRejectsSelfUnknownAccountsAndInvalidDecisions()
    {
        var (ownerUid, owner) = await NewUserAsync();
        var (inviteeUid, invitee) = await NewUserAsync();
        using (owner)
        using (invitee)
        {
            var session = await CreateSessionAsync(owner);
            using var inviteSelf = await owner.PostAsJsonAsync(
                $"{SessionsPath}/{session.Id}/invitations", new { inviteeUid = ownerUid });
            Assert.Equal(HttpStatusCode.BadRequest, inviteSelf.StatusCode);

            using var inviteUnknown = await owner.PostAsJsonAsync(
                $"{SessionsPath}/{session.Id}/invitations", new { inviteeUid = $"missing-{Guid.NewGuid():N}" });
            Assert.Equal(HttpStatusCode.NotFound, inviteUnknown.StatusCode);

            var invitation = await InviteAsync(owner, session.Id, inviteeUid, HttpStatusCode.Created);
            using var invalidDecision = await invitee.PutAsJsonAsync(
                $"{ResponseLocation(invitation.Id)}/response", new { decision = "maybe" });
            Assert.Equal(HttpStatusCode.BadRequest, invalidDecision.StatusCode);
        }
    }

    [Fact]
    public async Task CompletedSessionRejectsNewInvitesResponsesAndCancellation()
    {
        var (_, owner) = await NewUserAsync();
        var (acceptedUid, accepted) = await NewUserAsync();
        var (pendingUid, pending) = await NewUserAsync();
        var (lateUid, late) = await NewUserAsync();
        using (owner)
        using (accepted)
        using (pending)
        using (late)
        {
            var session = await CreateSessionAsync(owner);
            var invitation = await InviteAsync(owner, session.Id, acceptedUid, HttpStatusCode.Created);
            var unanswered = await InviteAsync(owner, session.Id, pendingUid, HttpStatusCode.Created);
            var responsePath = $"{ResponseLocation(invitation.Id)}/response";
            using var accept = await accepted.PutAsJsonAsync(responsePath, new { decision = "accepted" });
            Assert.False((await ReadInvitationAsync(accept, HttpStatusCode.OK)).IsCompleted);
            await CreateWorkoutAsync(owner, session.Id);

            using var invite = await owner.PostAsJsonAsync(
                $"{SessionsPath}/{session.Id}/invitations", new { inviteeUid = lateUid });
            using var answer = await pending.PutAsJsonAsync(
                $"{ResponseLocation(unanswered.Id)}/response", new { decision = "accepted" });
            using var inviteeCancel = await accepted.DeleteAsync($"{JointWorkoutsPath}/{session.Id}");
            using var ownerCancel = await owner.DeleteAsync($"{JointWorkoutsPath}/{session.Id}");
            using var acceptRetry = await accepted.PutAsJsonAsync(responsePath, new { decision = "accepted" });

            Assert.Equal(HttpStatusCode.Conflict, invite.StatusCode);
            Assert.Equal(HttpStatusCode.Conflict, answer.StatusCode);
            Assert.Equal(HttpStatusCode.Conflict, inviteeCancel.StatusCode);
            Assert.Equal(HttpStatusCode.Conflict, ownerCancel.StatusCode);
            var final = await ReadInvitationAsync(acceptRetry, HttpStatusCode.OK);
            Assert.True(final.IsCompleted);
            Assert.Null(final.CancelledAtUtc);
        }
    }

    [Fact]
    public async Task InvitationNamesTheOtherParticipantAndTheProgram()
    {
        var (_, owner) = await NewUserAsync("Olivia");
        var (inviteeUid, invitee) = await NewUserAsync("Ivan");
        using (owner)
        using (invitee)
        {
            using var createProgram = await owner.PostAsJsonAsync("/api/programs", new
            {
                name = "Leg Day",
                description = "Private notes",
                exercises = new[] { new { exerciseId = "barbell-back-squat", targetSets = 3, targetReps = 5 } }
            });
            Assert.Equal(HttpStatusCode.Created, createProgram.StatusCode);
            var program = await createProgram.Content.ReadFromJsonAsync<ProgramDetailResponse>();
            using var createSession = await owner.PostAsJsonAsync(SessionsPath,
                new { localStart = LocalStart, programVersionId = program!.CurrentVersionId });
            var session = await createSession.Content.ReadFromJsonAsync<SessionResponse>();

            var ownerView = await InviteAsync(owner, session!.Id, inviteeUid, HttpStatusCode.Created);
            var raw = await invitee.GetStringAsync(ResponseLocation(ownerView.Id));
            var inviteeView = await ReadInvitationAsync(
                invitee, ResponseLocation(ownerView.Id), HttpStatusCode.OK);

            Assert.Equal("Ivan", ownerView.ParticipantDisplayName);
            Assert.Equal("Olivia", inviteeView.ParticipantDisplayName);
            Assert.Equal("Leg Day", ownerView.ProgramName);
            Assert.Equal("Leg Day", inviteeView.ProgramName);
            Assert.DoesNotContain("Private notes", raw);
        }
    }

    [Fact]
    public async Task ConcurrentInviteRetriesCreateOneResource_AndAcceptSerializesWithOwnerCancellation()
    {
        var (inviteeUid, invitee) = await NewUserAsync();
        using (invitee)
        using (var owner = factory.CreateAuthenticatedClient($"owner-{Guid.NewGuid():N}"))
        {
            var session = await CreateSessionAsync(owner);
            var firstInviteTask = owner.PostAsJsonAsync(
                $"{SessionsPath}/{session.Id}/invitations", new { inviteeUid });
            var secondInviteTask = owner.PostAsJsonAsync(
                $"{SessionsPath}/{session.Id}/invitations", new { inviteeUid });
            using var firstInvite = await firstInviteTask;
            using var secondInvite = await secondInviteTask;
            Assert.True(
                firstInvite.StatusCode == HttpStatusCode.Created && secondInvite.StatusCode == HttpStatusCode.OK ||
                firstInvite.StatusCode == HttpStatusCode.OK && secondInvite.StatusCode == HttpStatusCode.Created);
            var first = await firstInvite.Content.ReadFromJsonAsync<InvitationResponse>();
            var second = await secondInvite.Content.ReadFromJsonAsync<InvitationResponse>();
            Assert.NotNull(first);
            Assert.NotNull(second);
            Assert.Equal(first.Id, second.Id);

            var responsePath = $"{ResponseLocation(first.Id)}/response";
            var acceptTask = invitee.PutAsJsonAsync(responsePath, new { decision = "accepted" });
            var cancelTask = owner.DeleteAsync($"{SessionsPath}/{session.Id}");
            using var accept = await acceptTask;
            using var cancel = await cancelTask;
            Assert.Contains(accept.StatusCode, new[] { HttpStatusCode.OK, HttpStatusCode.Conflict });
            Assert.Equal(HttpStatusCode.OK, cancel.StatusCode);

            var finalInvitation = await ReadInvitationAsync(owner, ResponseLocation(first.Id), HttpStatusCode.OK);
            Assert.NotNull(finalInvitation.CancelledAtUtc);
            Assert.Equal(accept.StatusCode == HttpStatusCode.OK ? "accepted" : "pending", finalInvitation.Status);
        }
    }

    [Fact]
    public async Task AcceptanceSerializesWithOwnerMove_AndInvitationReadsTheMovedSchedule()
    {
        var (inviteeUid, invitee) = await NewUserAsync();
        using (invitee)
        using (var owner = factory.CreateAuthenticatedClient($"owner-{Guid.NewGuid():N}"))
        {
            var session = await CreateSessionAsync(owner);
            var invitation = await InviteAsync(owner, session.Id, inviteeUid, HttpStatusCode.Created);
            var move = owner.PutAsJsonAsync($"{SessionsPath}/{session.Id}",
                new { localStart = "2028-03-28T18:30:00" });
            var accept = invitee.PutAsJsonAsync($"{ResponseLocation(invitation.Id)}/response",
                new { decision = "accepted" });
            using var moved = await move;
            using var accepted = await accept;

            Assert.Equal(HttpStatusCode.OK, moved.StatusCode);
            Assert.Equal(HttpStatusCode.OK, accepted.StatusCode);
            var finalInvitation = await ReadInvitationAsync(
                invitee, ResponseLocation(invitation.Id), HttpStatusCode.OK);
            Assert.Equal("accepted", finalInvitation.Status);
            Assert.Equal(new DateTimeOffset(2028, 3, 28, 18, 30, 0, TimeSpan.Zero), finalInvitation.StartAtUtc);
        }
    }

    private async Task<(string Uid, HttpClient Client)> NewUserAsync(
        string displayName = "Joint workout tester")
    {
        var uid = $"joint-{Guid.NewGuid():N}";
        var client = factory.CreateAuthenticatedClient(uid);
        try
        {
            using var response = await client.PutAsJsonAsync($"/api/users/{uid}/profile",
                new UpdateProfileRequest(displayName, null, null, null, null, null, null, "UTC"));
            Assert.Equal(HttpStatusCode.OK, response.StatusCode);
            return (uid, client);
        }
        catch
        {
            client.Dispose();
            throw;
        }
    }

    private static async Task<SessionResponse> CreateSessionAsync(HttpClient owner)
    {
        using var response = await owner.PostAsJsonAsync(SessionsPath, new { localStart = LocalStart });
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var session = await response.Content.ReadFromJsonAsync<SessionResponse>();
        Assert.NotNull(session);
        return session;
    }

    private static async Task<InvitationResponse> InviteAsync(
        HttpClient owner, Guid sessionId, string inviteeUid, HttpStatusCode expected)
    {
        using var response = await owner.PostAsJsonAsync(
            $"{SessionsPath}/{sessionId}/invitations", new { inviteeUid });
        Assert.Equal(expected, response.StatusCode);
        var invitation = await response.Content.ReadFromJsonAsync<InvitationResponse>();
        Assert.NotNull(invitation);
        if (expected == HttpStatusCode.Created)
        {
            Assert.Equal(ResponseLocation(invitation.Id), response.Headers.Location?.OriginalString);
        }
        else
        {
            Assert.Null(response.Headers.Location);
        }
        return invitation;
    }

    private static async Task<InvitationResponse> ReadInvitationAsync(
        HttpClient client, string path, HttpStatusCode expected)
    {
        using var response = await client.GetAsync(path);
        Assert.Equal(expected, response.StatusCode);
        var invitation = await response.Content.ReadFromJsonAsync<InvitationResponse>();
        Assert.NotNull(invitation);
        return invitation;
    }

    private static async Task<InvitationResponse> ReadInvitationAsync(
        HttpResponseMessage response, HttpStatusCode expected)
    {
        Assert.Equal(expected, response.StatusCode);
        var invitation = await response.Content.ReadFromJsonAsync<InvitationResponse>();
        Assert.NotNull(invitation);
        return invitation;
    }

    private static async Task<CancellationResponse> ReadCancellationAsync(
        HttpResponseMessage response, HttpStatusCode expected)
    {
        Assert.Equal(expected, response.StatusCode);
        var cancellation = await response.Content.ReadFromJsonAsync<CancellationResponse>();
        Assert.NotNull(cancellation);
        return cancellation;
    }

    private static async Task<WorkoutResponse> CreateWorkoutAsync(HttpClient client, Guid? scheduledSessionId = null)
    {
        using var response = await client.PostAsJsonAsync("/api/workouts", new
        {
            performedAtUtc = new DateTimeOffset(2028, 3, 27, 18, 30, 0, TimeSpan.Zero),
            programVersionId = (Guid?)null,
            operationId = Guid.NewGuid(),
            scheduledSessionId,
            sets = new[] { new { exerciseId = "barbell-back-squat", repetitions = 10, loadKg = 40m } }
        });
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var workout = await response.Content.ReadFromJsonAsync<WorkoutResponse>();
        Assert.NotNull(workout);
        return workout;
    }

    private static string ResponseLocation(Guid invitationId) => $"{InvitationsPath}/{invitationId}";

    private sealed record SessionResponse(Guid Id, DateTimeOffset StartAtUtc, string DisplayTimezone,
        DateTimeOffset? CancelledAtUtc);
    private sealed record InvitationResponse(Guid Id, Guid SessionId, string ParticipantUid, string Role,
        string Status, DateTimeOffset StartAtUtc, string DisplayTimezone,
        DateTimeOffset? CancelledAtUtc, DateTimeOffset CreatedAtUtc, DateTimeOffset? RespondedAtUtc,
        string ParticipantDisplayName, string? ProgramName, bool IsCompleted);
    private sealed record CancellationResponse(Guid SessionId, DateTimeOffset StartAtUtc,
        string DisplayTimezone, DateTimeOffset? CancelledAtUtc);
    private sealed record WorkoutResponse(Guid Id, DateTimeOffset PerformedAtUtc, Guid? ProgramVersionId,
        IReadOnlyList<WorkoutSetResponse> Sets);
    private sealed record WorkoutSetResponse(string ExerciseId, int Repetitions, decimal? LoadKg);
}
