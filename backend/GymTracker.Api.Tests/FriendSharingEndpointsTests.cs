using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymTracker.Api.Endpoints;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class FriendSharingEndpointsTests(PostgresApiFactory factory)
{
    private const string SampleId = "00000000-0000-0000-0000-000000000001";

    [Theory]
    [InlineData("GET", "/api/community/terms")]
    [InlineData("PUT", "/api/community/terms")]
    [InlineData("GET", "/api/community/blocks")]
    [InlineData("POST", "/api/community/blocks")]
    [InlineData("DELETE", "/api/community/blocks/someone")]
    [InlineData("GET", "/api/friends")]
    [InlineData("POST", "/api/friend-requests")]
    [InlineData("PUT", $"/api/friend-requests/{SampleId}/response")]
    [InlineData("DELETE", $"/api/friends/{SampleId}")]
    [InlineData("GET", $"/api/workouts/{SampleId}/shares")]
    [InlineData("POST", $"/api/workouts/{SampleId}/shares")]
    [InlineData("DELETE", $"/api/workouts/{SampleId}/shares/{SampleId}")]
    [InlineData("GET", "/api/shared-workouts")]
    [InlineData("GET", $"/api/shared-workouts/{SampleId}")]
    public async Task RoutesRequireAuthentication(string method, string path)
    {
        using var client = factory.CreateClient();
        using var request = new HttpRequestMessage(new HttpMethod(method), path);
        using var response = await client.SendAsync(request);
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task FriendRequestsSupportRejectRetryAcceptAndRemovalByEitherFriend()
    {
        var sender = NewUid();
        var recipient = NewUid();
        using var alice = await AccountAsync(sender, "Alice");
        using var bob = await AccountAsync(recipient, "Bob");
        using var outsider = await AccountAsync(NewUid(), "Outsider");

        Assert.Equal(HttpStatusCode.BadRequest, await SendAsync(alice, sender));
        Assert.Equal(HttpStatusCode.NotFound, await SendAsync(alice, NewUid()));
        // New accounts start with incoming friend requests off by default.
        Assert.Equal(HttpStatusCode.NotFound, await SendAsync(alice, recipient));
        Assert.Equal(HttpStatusCode.NotFound, await SendAsync(bob, sender));

        await SetPreferencesAsync(alice, sender, new { allowFriendRequests = true, friendRequestsPromptAnswered = true });
        await SetPreferencesAsync(bob, recipient, new { allowFriendRequests = true, friendRequestsPromptAnswered = true });

        var raced = await Task.WhenAll(SendAsync(alice, recipient), SendAsync(bob, sender));
        Assert.Contains(HttpStatusCode.OK, raced);
        Assert.Contains(HttpStatusCode.Conflict, raced);
        var aliceSent = raced[0] == HttpStatusCode.OK;
        var requester = aliceSent ? alice : bob;
        var addressee = aliceSent ? bob : alice;
        var addresseeUid = aliceSent ? recipient : sender;
        Assert.Equal(HttpStatusCode.OK, await SendAsync(requester, addresseeUid));
        var request = Assert.Single(await FriendsAsync(addressee));
        Assert.Equal("incoming", request.Status);
        Assert.Equal("outgoing", Assert.Single(await FriendsAsync(requester)).Status);
        Assert.Empty(await FriendsAsync(outsider));
        Assert.Equal(HttpStatusCode.NotFound, await RespondAsync(requester, request.Id, true));
        Assert.Equal(HttpStatusCode.NotFound, await RespondAsync(outsider, request.Id, true));
        await DeleteAsync(outsider, $"/api/friends/{request.Id}");
        Assert.Equal(request.Id, Assert.Single(await FriendsAsync(addressee)).Id);

        Assert.Equal(HttpStatusCode.NoContent, await RespondAsync(addressee, request.Id, false));
        Assert.Equal(HttpStatusCode.NoContent, await RespondAsync(addressee, request.Id, false));
        Assert.Empty(await FriendsAsync(addressee));
        Assert.Empty(await FriendsAsync(requester));
        Assert.Equal(HttpStatusCode.OK, await SendAsync(requester, addresseeUid));
        var replacement = Assert.Single(await FriendsAsync(addressee));
        Assert.NotEqual(request.Id, replacement.Id);
        Assert.Equal(HttpStatusCode.Conflict, await RespondAsync(addressee, request.Id, true));
        Assert.Equal(HttpStatusCode.NoContent, await RespondAsync(addressee, replacement.Id, true));
        Assert.Equal("friend", Assert.Single(await FriendsAsync(addressee)).Status);
        Assert.Equal("friend", Assert.Single(await FriendsAsync(requester)).Status);
        await DeleteAsync(addressee, $"/api/friends/{replacement.Id}");
        Assert.Empty(await FriendsAsync(addressee));
        Assert.Empty(await FriendsAsync(requester));

        Assert.Equal(HttpStatusCode.OK, await SendAsync(requester, addresseeUid));
        var pending = Assert.Single(await FriendsAsync(requester));
        await DeleteAsync(requester, $"/api/friends/{pending.Id}");
        Assert.Empty(await FriendsAsync(addressee));
    }

    [Fact]
    public async Task TurningOffFriendRequestsBlocksNewRequestsButPreservesExistingConnectionsPendingRequestsAndShares()
    {
        var aliceUid = NewUid();
        var bobUid = NewUid();
        var carolUid = NewUid();
        var daveUid = NewUid();
        var erinUid = NewUid();
        using var alice = await AccountAsync(aliceUid, "Alice");
        using var bob = await AccountAsync(bobUid, "Bob");
        using var carol = await AccountAsync(carolUid, "Carol");
        using var dave = await AccountAsync(daveUid, "Dave");
        using var erin = await AccountAsync(erinUid, "Erin");

        // Bob enables requests temporarily to accept Alice and receive Carol's pending request.
        await SetPreferencesAsync(bob, bobUid, new { allowFriendRequests = true });
        await SetPreferencesAsync(erin, erinUid, new { allowFriendRequests = true });
        await ConnectAsync(alice, bob, bobUid);
        Assert.Equal(HttpStatusCode.OK, await SendAsync(carol, bobUid));

        // Alice explicitly shares a completed workout with Bob.
        var workout = await WorkoutAsync(alice, DateTimeOffset.UtcNow.AddHours(-2));
        await SetPreferencesAsync(alice, aliceUid, new { allowWorkoutSharing = true });
        var share = await ReadShareAsync(await ShareAsync(alice, $"/api/workouts/{workout.Id}/shares", bobUid));

        // Bob turns incoming friend requests off.
        await SetPreferencesAsync(bob, bobUid, new { allowFriendRequests = false });

        // New incoming requests to Bob are blocked.
        Assert.Equal(HttpStatusCode.NotFound, await SendAsync(dave, bobUid));

        // Existing friend (Alice) and pending incoming request (Carol) remain accessible to Bob.
        var bobsConnections = await FriendsAsync(bob);
        Assert.Contains(bobsConnections, c => c.UserUid == aliceUid && c.Status == "friend");
        var pendingFromCarol = Assert.Single(bobsConnections, c => c.UserUid == carolUid && c.Status == "incoming");

        // Bob can still accept Carol's existing pending request and send an outgoing request to Erin.
        Assert.Equal(HttpStatusCode.NoContent, await RespondAsync(bob, pendingFromCarol.Id, true));
        Assert.Equal(HttpStatusCode.OK, await SendAsync(bob, erinUid));
        Assert.Contains(await FriendsAsync(bob), c => c.UserUid == carolUid && c.Status == "friend");
        Assert.Contains(await FriendsAsync(bob), c => c.UserUid == erinUid && c.Status == "outgoing");

        // Bob can still read the workout summary Alice shared with him.
        await ExpectStatusAsync(await bob.GetAsync($"/api/shared-workouts/{share.Id}"), HttpStatusCode.OK);
    }

    [Fact]
    public async Task WorkoutSummaryRequiresExplicitActiveGrantAndCurrentFriendship()
    {
        var ownerUid = NewUid();
        var recipientUid = NewUid();
        var thirdUid = NewUid();
        using var owner = await AccountAsync(ownerUid, "Owner");
        using var recipient = await AccountAsync(recipientUid, "Recipient");
        using var third = await AccountAsync(thirdUid, "Other friend");
        var workout = await WorkoutAsync(owner, DateTimeOffset.UtcNow.AddDays(-1));
        var sharesPath = $"/api/workouts/{workout.Id}/shares";
        await SetPreferencesAsync(recipient, recipientUid, new { allowFriendRequests = true });
        await SetPreferencesAsync(third, thirdUid, new { allowFriendRequests = true });
        var connection = await ConnectAsync(owner, recipient, recipientUid);
        // Friendship alone grants no workout or summary visibility.
        Assert.Empty((await recipient.GetFromJsonAsync<List<ReceivedWorkoutResponse>>("/api/shared-workouts"))!);
        await ExpectStatusAsync(await recipient.GetAsync($"/api/workouts/{workout.Id}"), HttpStatusCode.Forbidden);
        await ExpectStatusAsync(await ShareAsync(owner, sharesPath, recipientUid), HttpStatusCode.Conflict);
        await SetPreferencesAsync(owner, ownerUid, new { allowWorkoutSharing = true });
        await ExpectStatusAsync(await ShareAsync(owner, sharesPath, thirdUid), HttpStatusCode.Conflict);
        await ConnectAsync(owner, third, thirdUid);
        await ExpectStatusAsync(await ShareAsync(third, sharesPath, ownerUid), HttpStatusCode.NotFound);
        await ExpectStatusAsync(await third.GetAsync(sharesPath), HttpStatusCode.NotFound);
        var future = await WorkoutAsync(owner, DateTimeOffset.UtcNow.AddDays(1));
        await ExpectStatusAsync(
            await ShareAsync(owner, $"/api/workouts/{future.Id}/shares", recipientUid), HttpStatusCode.Conflict);

        var duplicate = await Task.WhenAll(
            ShareAsync(owner, sharesPath, recipientUid), ShareAsync(owner, sharesPath, recipientUid));
        var share = await ReadShareAsync(duplicate[0]);
        Assert.Equal(share.Id, (await ReadShareAsync(duplicate[1])).Id);
        var owned = await owner.GetFromJsonAsync<WorkoutSharingResponse>(sharesPath);
        Assert.NotNull(owned);
        Assert.True(owned.SharingEnabled);
        Assert.Equal(share.Id, Assert.Single(owned.Shares).Id);

        var readPath = $"/api/shared-workouts/{share.Id}";
        await ExpectStatusAsync(await third.GetAsync(readPath), HttpStatusCode.NotFound);
        await ExpectStatusAsync(await third.GetAsync($"/api/workouts/{workout.Id}"), HttpStatusCode.Forbidden);
        Assert.Empty((await third.GetFromJsonAsync<List<ReceivedWorkoutResponse>>("/api/shared-workouts"))!);
        await DeleteAsync(third, $"{sharesPath}/{share.Id}");
        using var visible = await recipient.GetAsync(readPath);
        Assert.Equal(HttpStatusCode.OK, visible.StatusCode);
        Assert.True(visible.Headers.CacheControl?.NoStore);
        using var json = await visible.Content.ReadFromJsonAsync<JsonDocument>();
        Assert.NotNull(json);
        var summary = json.RootElement.Deserialize<ReceivedWorkoutResponse>(JsonSerializerOptions.Web);
        Assert.NotNull(summary);
        Assert.Equal(("Owner", 2, 3, 26), (summary.OwnerName, summary.ExerciseCount, summary.SetCount, summary.TotalRepetitions));
        Assert.Equal(
            new[] { "exerciseCount", "id", "ownerName", "performedAtUtc", "setCount", "sharedAtUtc", "totalRepetitions" },
            json.RootElement.EnumerateObject().Select(x => x.Name).Order(StringComparer.Ordinal));

        await SetPreferencesAsync(owner, ownerUid, new { allowWorkoutSharing = false });
        await ExpectStatusAsync(await recipient.GetAsync(readPath), HttpStatusCode.NotFound);
        Assert.Empty((await recipient.GetFromJsonAsync<List<ReceivedWorkoutResponse>>("/api/shared-workouts"))!);
        var pausedOwned = await owner.GetFromJsonAsync<WorkoutSharingResponse>(sharesPath);
        Assert.NotNull(pausedOwned);
        Assert.False(pausedOwned.SharingEnabled);
        Assert.Equal(share.Id, Assert.Single(pausedOwned.Shares).Id);
        await SetPreferencesAsync(owner, ownerUid, new { allowWorkoutSharing = true });
        await ExpectStatusAsync(await recipient.GetAsync(readPath), HttpStatusCode.OK);
        Assert.Equal(share.Id, Assert.Single((await recipient.GetFromJsonAsync<List<ReceivedWorkoutResponse>>(
            "/api/shared-workouts"))!).Id);

        await DeleteAsync(owner, $"{sharesPath}/{share.Id}");
        await DeleteAsync(owner, $"{sharesPath}/{share.Id}");
        await ExpectStatusAsync(await recipient.GetAsync(readPath), HttpStatusCode.NotFound);
        var reShared = await ReadShareAsync(await ShareAsync(owner, sharesPath, recipientUid));
        Assert.NotEqual(share.Id, reShared.Id);
        await DeleteAsync(recipient, $"/api/friends/{connection.Id}");
        await ConnectAsync(owner, recipient, recipientUid);
        await ExpectStatusAsync(await recipient.GetAsync($"/api/shared-workouts/{reShared.Id}"), HttpStatusCode.NotFound);
        var afterReconnect = await ReadShareAsync(await ShareAsync(owner, sharesPath, recipientUid));
        await DeleteAsync(owner, $"/api/workouts/{workout.Id}");
        await ExpectStatusAsync(await recipient.GetAsync($"/api/shared-workouts/{afterReconnect.Id}"), HttpStatusCode.NotFound);
        Assert.Empty((await recipient.GetFromJsonAsync<List<ReceivedWorkoutResponse>>("/api/shared-workouts"))!);
    }

    [Fact]
    public async Task ListOwnedWorkoutSharesReportsAccountWideHasUnrevokedShares()
    {
        var ownerUid = NewUid();
        var friendUid = NewUid();
        using var owner = await AccountAsync(ownerUid, "Owner");
        using var friend = await AccountAsync(friendUid, "Friend");
        await SetPreferencesAsync(friend, friendUid, new { allowFriendRequests = true });
        await SetPreferencesAsync(owner, ownerUid, new { allowWorkoutSharing = true });
        await ConnectAsync(owner, friend, friendUid);

        var workoutA = await WorkoutAsync(owner, DateTimeOffset.UtcNow.AddDays(-2));
        var workoutB = await WorkoutAsync(owner, DateTimeOffset.UtcNow.AddDays(-1));

        var initialA = await owner.GetFromJsonAsync<WorkoutSharingResponse>($"/api/workouts/{workoutA.Id}/shares");
        Assert.NotNull(initialA);
        Assert.Empty(initialA.Shares);
        Assert.False(initialA.HasUnrevokedShares);

        var share = await ReadShareAsync(await ShareAsync(owner, $"/api/workouts/{workoutA.Id}/shares", friendUid));

        var sharedA = await owner.GetFromJsonAsync<WorkoutSharingResponse>($"/api/workouts/{workoutA.Id}/shares");
        Assert.NotNull(sharedA);
        Assert.Single(sharedA.Shares);
        Assert.True(sharedA.HasUnrevokedShares);

        var unsharedB = await owner.GetFromJsonAsync<WorkoutSharingResponse>($"/api/workouts/{workoutB.Id}/shares");
        Assert.NotNull(unsharedB);
        Assert.Empty(unsharedB.Shares);
        Assert.True(unsharedB.HasUnrevokedShares);

        await SetPreferencesAsync(owner, ownerUid, new { allowWorkoutSharing = false });
        var pausedB = await owner.GetFromJsonAsync<WorkoutSharingResponse>($"/api/workouts/{workoutB.Id}/shares");
        Assert.NotNull(pausedB);
        Assert.False(pausedB.SharingEnabled);
        Assert.Empty(pausedB.Shares);
        Assert.True(pausedB.HasUnrevokedShares);

        await DeleteAsync(owner, $"/api/workouts/{workoutA.Id}/shares/{share.Id}");
        var afterRevokeB = await owner.GetFromJsonAsync<WorkoutSharingResponse>($"/api/workouts/{workoutB.Id}/shares");
        Assert.NotNull(afterRevokeB);
        Assert.Empty(afterRevokeB.Shares);
        Assert.False(afterRevokeB.HasUnrevokedShares);
    }

    [Fact]
    public async Task GroupChatEnforcesCurrentMembershipAndPagesMessages()
    {
        const string groups = "/api/friend-groups";
        var bobUid = NewUid();
        using var alice = await AccountAsync(NewUid(), "Alice");
        using var bob = await AccountAsync(bobUid, "Bob");
        using var outsider = await AccountAsync(NewUid(), "Other");
        await AcceptTermsAsync(alice);
        await AcceptTermsAsync(bob);
        using var created = await alice.PostAsJsonAsync(groups, new { name = "Runners" });
        var id = (await created.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();
        var members = $"{groups}/{id}/members";
        var messages = $"{groups}/{id}/messages";
        var invite = new { userUid = bobUid, include = true };
        Assert.Equal(HttpStatusCode.BadRequest, (await alice.PutAsJsonAsync(members, invite)).StatusCode);
        await SetPreferencesAsync(bob, bobUid, new { allowFriendRequests = true, friendRequestsPromptAnswered = true });
        await ConnectAsync(alice, bob, bobUid);
        Assert.Equal(HttpStatusCode.NoContent, (await alice.PutAsJsonAsync(members, invite)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await bob.PutAsJsonAsync(members, invite)).StatusCode);
        Assert.Single((await bob.GetFromJsonAsync<JsonElement[]>(groups))!);
        (await alice.PostAsJsonAsync(messages, new { text = "Ready?" })).EnsureSuccessStatusCode();
        (await bob.PostAsJsonAsync(messages, new { text = "Yes!" })).EnsureSuccessStatusCode();
        var latest = Assert.Single((await alice.GetFromJsonAsync<JsonElement[]>($"{messages}?limit=1"))!);
        Assert.Equal("Yes!", latest.GetProperty("text").GetString());
        var cursor = latest.GetProperty("id").GetInt64();
        var older = Assert.Single((await bob.GetFromJsonAsync<JsonElement[]>($"{messages}?before={cursor}"))!);
        Assert.Equal("Ready?", older.GetProperty("text").GetString());
        var first = older.GetProperty("id").GetInt64();
        Assert.Single((await bob.GetFromJsonAsync<JsonElement[]>($"{messages}?after={first}"))!);
        Assert.Equal(HttpStatusCode.NoContent,
            (await alice.PutAsJsonAsync(members, new { userUid = bobUid, include = false })).StatusCode);
        foreach (var denied in new[] { outsider, bob })
        {
            Assert.Empty((await denied.GetFromJsonAsync<JsonElement[]>(groups))!);
            Assert.Equal(HttpStatusCode.NotFound, (await denied.GetAsync(messages)).StatusCode);
            Assert.Equal(HttpStatusCode.NotFound, (await denied.PostAsJsonAsync(messages, new { text = "Hi" })).StatusCode);
        }
    }

    [Theory]
    [InlineData("password")]
    [InlineData("google.com")]
    public async Task CommunityTermsAreExplicitCurrentAndBoundToTheSignedInAccount(string provider)
    {
        using var client = factory.CreateAuthenticatedClient(NewUid(), signInProvider: provider);
        var terms = await client.GetFromJsonAsync<JsonElement>("/api/community/terms");
        Assert.False(terms.GetProperty("accepted").GetBoolean());
        Assert.Equal((HttpStatusCode)428, (await client.PostAsJsonAsync("/api/friend-groups", new { name = "Training" })).StatusCode);
        Assert.Equal(HttpStatusCode.Conflict, (await client.PutAsJsonAsync("/api/community/terms", new { version = "old" })).StatusCode);
        await AcceptTermsAsync(client);
        await AcceptTermsAsync(client); // repeated acceptance is harmless
        Assert.True((await client.GetFromJsonAsync<JsonElement>("/api/community/terms")).GetProperty("accepted").GetBoolean());
        (await client.PostAsJsonAsync("/api/friend-groups", new { name = "Training" })).EnsureSuccessStatusCode();
        using var other = factory.CreateAuthenticatedClient(NewUid(), signInProvider: provider);
        Assert.False((await other.GetFromJsonAsync<JsonElement>("/api/community/terms")).GetProperty("accepted").GetBoolean());
    }

    [Fact]
    public async Task BlockHidesChatBetweenTwoMembersAndPreventsDirectContactUntilExplicitUnblock()
    {
        const string groups = "/api/friend-groups";
        var aliceUid = NewUid();
        var bobUid = NewUid();
        var hostUid = NewUid();
        using var host = await AccountAsync(hostUid, "Host");
        using var alice = await AccountAsync(aliceUid, "Alice");
        using var bob = await AccountAsync(bobUid, "Bob");
        await SetPreferencesAsync(alice, aliceUid, new { allowFriendRequests = true, allowWorkoutSharing = true });
        await SetPreferencesAsync(bob, bobUid, new { allowFriendRequests = true });
        await ConnectAsync(host, alice, aliceUid);
        await ConnectAsync(host, bob, bobUid);
        await ConnectAsync(alice, bob, bobUid);
        await AcceptTermsAsync(host);
        await AcceptTermsAsync(alice);
        var workout = await WorkoutAsync(alice, DateTimeOffset.UtcNow.AddHours(-2));
        var share = await ReadShareAsync(await ShareAsync(alice, $"/api/workouts/{workout.Id}/shares", bobUid));

        using var group = await host.PostAsJsonAsync(groups, new { name = "Club" });
        var id = (await group.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();
        var members = $"{groups}/{id}/members";
        var messages = $"{groups}/{id}/messages";
        foreach (var uid in new[] { aliceUid, bobUid })
            (await host.PutAsJsonAsync(members, new { userUid = uid, include = true })).EnsureSuccessStatusCode();
        Assert.Equal((HttpStatusCode)428, (await bob.PostAsJsonAsync(messages, new { text = "Hi" })).StatusCode);
        await AcceptTermsAsync(bob);
        (await bob.PostAsJsonAsync(messages, new { text = "Hello" })).EnsureSuccessStatusCode();
        (await host.PostAsJsonAsync(messages, new { text = "Hello from Host" })).EnsureSuccessStatusCode();

        (await alice.PostAsJsonAsync("/api/community/blocks", new { userUid = bobUid })).EnsureSuccessStatusCode();
        (await alice.PostAsJsonAsync("/api/community/blocks", new { userUid = bobUid })).EnsureSuccessStatusCode();
        Assert.Equal(bobUid, Assert.Single((await alice.GetFromJsonAsync<JsonElement[]>("/api/community/blocks"))!).GetProperty("userUid").GetString());
        Assert.Empty((await bob.GetFromJsonAsync<JsonElement[]>("/api/community/blocks"))!);
        Assert.DoesNotContain(await FriendsAsync(alice), x => x.UserUid == bobUid);
        Assert.Equal(HttpStatusCode.NotFound, await SendAsync(bob, aliceUid));
        Assert.Equal(HttpStatusCode.NotFound, await SendAsync(alice, bobUid));
        Assert.Equal(HttpStatusCode.NotFound, (await bob.GetAsync($"/api/shared-workouts/{share.Id}")).StatusCode);
        var visible = (await alice.GetFromJsonAsync<JsonElement[]>(messages))!;
        Assert.Equal("Hello from Host", Assert.Single(visible).GetProperty("text").GetString());
        (await alice.PostAsJsonAsync(messages, new { text = "Another" })).EnsureSuccessStatusCode();
        Assert.DoesNotContain((await bob.GetFromJsonAsync<JsonElement[]>(messages))!, m => m.GetProperty("senderUid").GetString() == aliceUid);
        Assert.Equal(3, (await host.GetFromJsonAsync<JsonElement[]>(messages))!.Length);

        // Blocked users cannot remove someone else's block.
        (await bob.DeleteAsync($"/api/community/blocks/{aliceUid}")).EnsureSuccessStatusCode();
        Assert.Equal(HttpStatusCode.NotFound, await SendAsync(bob, aliceUid));
        (await alice.DeleteAsync($"/api/community/blocks/{bobUid}")).EnsureSuccessStatusCode();
        Assert.Equal(HttpStatusCode.OK, await SendAsync(bob, aliceUid));
        Assert.Equal(HttpStatusCode.NotFound, (await bob.GetAsync($"/api/shared-workouts/{share.Id}")).StatusCode);
    }

    [Fact]
    public async Task ReciprocalBlocksCanBeMaintainedAfterTheFriendshipWasRemoved()
    {
        var firstUid = NewUid();
        var secondUid = NewUid();
        using var first = await AccountAsync(firstUid, "First");
        using var second = await AccountAsync(secondUid, "Second");
        await SetPreferencesAsync(first, firstUid, new { allowFriendRequests = true });
        await SetPreferencesAsync(second, secondUid, new { allowFriendRequests = true });
        await ConnectAsync(first, second, secondUid);
        (await first.PostAsJsonAsync("/api/community/blocks", new { userUid = secondUid })).EnsureSuccessStatusCode();
        (await second.PostAsJsonAsync("/api/community/blocks", new { userUid = firstUid })).EnsureSuccessStatusCode();
        (await first.DeleteAsync($"/api/community/blocks/{secondUid}")).EnsureSuccessStatusCode();
        Assert.Equal(HttpStatusCode.NotFound, await SendAsync(first, secondUid));
        (await second.DeleteAsync($"/api/community/blocks/{firstUid}")).EnsureSuccessStatusCode();
        Assert.Equal(HttpStatusCode.OK, await SendAsync(first, secondUid));
    }

    private static async Task AcceptTermsAsync(HttpClient client)
    {
        var terms = await client.GetFromJsonAsync<JsonElement>("/api/community/terms");
        using var response = await client.PutAsJsonAsync("/api/community/terms", new { version = terms.GetProperty("version").GetString() });
        response.EnsureSuccessStatusCode();
    }

    private static string NewUid() => $"friend-{Guid.NewGuid():N}";

    private async Task<HttpClient> AccountAsync(string uid, string displayName)
    {
        var client = factory.CreateAuthenticatedClient(uid);
        await ExpectStatusAsync(await client.PostAsync("/api/auth/session", null), HttpStatusCode.OK);
        await ExpectStatusAsync(
            await client.PutAsJsonAsync($"/api/users/{uid}/profile", new { displayName }), HttpStatusCode.OK);
        return client;
    }

    private static async Task<FriendConnectionResponse> ConnectAsync(
        HttpClient owner, HttpClient recipient, string recipientUid)
    {
        Assert.Equal(HttpStatusCode.OK, await SendAsync(owner, recipientUid));
        var incoming = Assert.Single(await FriendsAsync(recipient), x => x.Status == "incoming");
        Assert.Equal(HttpStatusCode.NoContent, await RespondAsync(recipient, incoming.Id, true));
        return incoming;
    }

    private static async Task<WorkoutResponse> WorkoutAsync(HttpClient client, DateTimeOffset performedAtUtc)
    {
        using var response = await client.PostAsJsonAsync("/api/workouts", new UpsertWorkoutRequest(
            performedAtUtc, null, [new("push-up", 10, null), new("push-up", 8, null), new("barbell-back-squat", 8, 50)],
            Guid.NewGuid()));
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        return (await response.Content.ReadFromJsonAsync<WorkoutResponse>())!;
    }

    private static async Task<HttpStatusCode> SendAsync(HttpClient client, string friendCode)
    {
        using var response = await client.PostAsJsonAsync("/api/friend-requests", new { friendCode });
        return response.StatusCode;
    }

    private static async Task<HttpStatusCode> RespondAsync(HttpClient client, Guid id, bool accept)
    {
        using var response = await client.PutAsJsonAsync($"/api/friend-requests/{id}/response", new { accept });
        return response.StatusCode;
    }

    private static async Task<List<FriendConnectionResponse>> FriendsAsync(HttpClient client) =>
        (await client.GetFromJsonAsync<List<FriendConnectionResponse>>("/api/friends"))!;

    private static Task<HttpResponseMessage> ShareAsync(HttpClient client, string path, string recipientUid) =>
        client.PostAsJsonAsync(path, new { recipientUid });

    private static async Task<WorkoutShareRecipientResponse> ReadShareAsync(HttpResponseMessage response)
    {
        using (response)
        {
            Assert.Equal(HttpStatusCode.OK, response.StatusCode);
            return (await response.Content.ReadFromJsonAsync<WorkoutShareRecipientResponse>())!;
        }
    }

    private static async Task SetPreferencesAsync(HttpClient client, string uid, object preferences) =>
        await ExpectStatusAsync(await client.PutAsJsonAsync($"/api/users/{uid}/preferences", preferences), HttpStatusCode.OK);

    private static async Task DeleteAsync(HttpClient client, string path) =>
        await ExpectStatusAsync(await client.DeleteAsync(path), HttpStatusCode.NoContent);

    private static async Task ExpectStatusAsync(HttpResponseMessage response, HttpStatusCode status)
    {
        using (response)
        {
            Assert.True(response.StatusCode == status,
                $"Expected {status}, got {response.StatusCode}. {await response.Content.ReadAsStringAsync()}");
        }
    }
}
