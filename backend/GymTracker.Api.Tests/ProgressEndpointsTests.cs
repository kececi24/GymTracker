using System.Net;
using System.Net.Http.Json;
using GymTracker.Api.Endpoints;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class ProgressEndpointsTests(PostgresApiFactory factory)
{
    [Fact]
    public async Task ProgressTracksOwnedWorkoutsAndRecalculatesAfterDelete()
    {
        using var owner = factory.CreateAuthenticatedClient($"progress-{Guid.NewGuid():N}");
        using var other = factory.CreateAuthenticatedClient($"progress-{Guid.NewGuid():N}");
        using var created = await owner.PostAsJsonAsync("/api/workouts", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = DateTimeOffset.UtcNow,
            sets = new[] { new { exerciseId = "barbell-bench-press", repetitions = 5, loadKg = 80 } }
        });
        Assert.Equal(HttpStatusCode.Created, created.StatusCode);
        var workout = await created.Content.ReadFromJsonAsync<WorkoutHistory>();
        Assert.NotNull(workout);

        var progress = await owner.GetFromJsonAsync<ProgressResponse>("/api/progress");
        Assert.NotNull(progress);
        Assert.Single(progress.History);
        Assert.Equal(1, progress.Muscles.Single(x => x.Label == "Chest").Sets);
        Assert.Contains(progress.Weeks, week => week.VolumeKg == 400);
        Assert.Empty((await other.GetFromJsonAsync<ProgressResponse>("/api/progress"))!.History);

        using var deleted = await owner.DeleteAsync($"/api/workouts/{workout.Id}");
        Assert.Equal(HttpStatusCode.NoContent, deleted.StatusCode);
        Assert.Empty((await owner.GetFromJsonAsync<ProgressResponse>("/api/progress"))!.History);
    }

    [Fact]
    public async Task PhotosArePrivateAndValidateUploads()
    {
        using var owner = factory.CreateAuthenticatedClient($"photo-{Guid.NewGuid():N}");
        using var other = factory.CreateAuthenticatedClient($"photo-{Guid.NewGuid():N}");
        var input = new PhotoInput(DateTimeOffset.UtcNow, 80, 20, 50, null);
        using var saved = await owner.PutAsJsonAsync("/api/progress/photos/Front/0", input);
        Assert.Equal(HttpStatusCode.OK, saved.StatusCode);
        Assert.Single((await owner.GetFromJsonAsync<List<PhotoResponse>>("/api/progress/photos"))!);
        Assert.Empty((await other.GetFromJsonAsync<List<PhotoResponse>>("/api/progress/photos"))!);
        using var invalid = await owner.PutAsJsonAsync("/api/progress/photos/Front/2", input);
        Assert.Equal(HttpStatusCode.BadRequest, invalid.StatusCode);
        using var deleted = await owner.DeleteAsync("/api/progress/photos/Front/0");
        Assert.Equal(HttpStatusCode.NoContent, deleted.StatusCode);
    }
}
