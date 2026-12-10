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
        await SetPreferencesAsync(bob, recipient, new { allowFriendRequests = false });
        Assert.Equal(HttpStatusCode.NotFound, await SendAsync(alice, recipient));
        await SetPreferencesAsync(bob, recipient, new { allowFriendRequests = true });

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
        var connection = await ConnectAsync(owner, recipient, recipientUid);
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
