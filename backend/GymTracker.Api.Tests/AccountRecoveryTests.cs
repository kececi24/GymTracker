using System.Diagnostics;
using System.Net;
using System.Net.Http.Headers;
using GymTracker.Api.Data;
using Microsoft.AspNetCore.Hosting;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Npgsql;
using Xunit;

namespace GymTracker.Api.Tests;

public sealed partial class AccountDeletionTests
{
    // Only a disposable PostgreSQL container is eligible for a full database snapshot.
    private sealed class RecoveryFactAttribute : FactAttribute
    {
        public RecoveryFactAttribute()
        {
            if (string.IsNullOrWhiteSpace(Environment.GetEnvironmentVariable("GYM_RECOVERY_CONTAINER")))
                Skip = "PLAN-03 requires a disposable local PostgreSQL container.";
        }
    }

    [RecoveryFact]
    public async Task RestoreThenReapplyDeletionRejectsOldCredentialsAndSharedLink()
    {
        var container = Environment.GetEnvironmentVariable("GYM_RECOVERY_CONTAINER")!;
        var connection = new NpgsqlConnectionStringBuilder(Environment.GetEnvironmentVariable("ConnectionStrings__GymTracker"));
        Assert.Equal("127.0.0.1", connection.Host);
        Assert.StartsWith("gym-spec", container);
        var suffix = Guid.NewGuid().ToString("N")[..10];
        var restored = $"restore_{suffix}";
        var dump = $"/tmp/{restored}.dump";
        var owner = $"a-{suffix}";
        var friend = $"b-{suffix}";
        var now = DateTimeOffset.UtcNow;
        var workout = Guid.NewGuid();
        var connectionId = Guid.NewGuid();
        var share = Guid.NewGuid();
        var token = PostgresApiFactory.CreateFirebaseJwt(owner, $"{owner}@example.com",
            authTimeUtc: now, issuedAtUtc: now.AddSeconds(-5));
        var link = $"/api/shared-workouts/{share}";
        var deletion = $"/api/users/{owner}";
        using var source = CreateConfiguredFactory(new RecordingFirebaseAccountAdminClient(), new RecordingAuthEmailSender());
        using var a = source.CreateClient();
        using var b = source.CreateClient();
        a.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        b.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer",
            PostgresApiFactory.CreateFirebaseJwt(friend, $"{friend}@example.com", authTimeUtc: now, issuedAtUtc: now));
        await using (var scope = source.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            Assert.Equal(connection.Database, db.Database.GetDbConnection().Database);
            foreach (var uid in new[] { owner, friend })
                db.UserAccounts.Add(new UserAccount
                {
                    FirebaseUid = uid,
                    Email = $"{uid}@example.com",
                    AuthProvider = "password",
                    DisplayName = uid,
                    AllowWorkoutSharing = true,
                    CreatedAtUtc = now,
                    UpdatedAtUtc = now
                });
            db.WorkoutRecords.Add(new WorkoutRecord
            {
                Id = workout,
                OwnerUid = owner,
                PerformedAtUtc = now.AddHours(-1),
                CreatedAtUtc = now,
                UpdatedAtUtc = now
            });
            db.FriendConnections.Add(new FriendConnection
            {
                Id = connectionId,
                FirstUid = owner,
                SecondUid = friend,
                RequestedByFirst = true,
                Status = FriendConnectionStatus.Accepted,
                RequestedAtUtc = now
            });
            db.WorkoutShares.Add(new WorkoutShare
            {
                Id = share,
                WorkoutId = workout,
                FriendConnectionId = connectionId,
                RecipientUid = friend,
                SharedAtUtc = now
            });
            await db.SaveChangesAsync();
        }
        Assert.Equal(HttpStatusCode.OK, (await b.GetAsync(link)).StatusCode);
        await Run("pg_dump", "-Fc", "-f", dump, connection.Database!);
        Assert.Equal(HttpStatusCode.OK, (await a.DeleteAsync(deletion)).StatusCode);
        await Run("createdb", restored);
        try
        {
            await Run("pg_restore", "--exit-on-error", "-d", restored, dump);
            connection.Database = restored;
            connection.Pooling = false;
            using var recovery = source.WithWebHostBuilder(host => host.ConfigureAppConfiguration((_, config) =>
                config.AddInMemoryCollection(new Dictionary<string, string?>
                {
                    ["ConnectionStrings:GymTracker"] = connection.ConnectionString
                })));
            await using var scope = recovery.Services.CreateAsyncScope();
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            Assert.Equal(restored, db.Database.GetDbConnection().Database);
            Assert.True(await db.WorkoutShares.AnyAsync(s => s.Id == share));
            using var recoveredOwner = recovery.CreateClient();
            using var recoveredFriend = recovery.CreateClient();
            recoveredOwner.DefaultRequestHeaders.Authorization = a.DefaultRequestHeaders.Authorization;
            recoveredFriend.DefaultRequestHeaders.Authorization = b.DefaultRequestHeaders.Authorization;
            // The isolated test host replays the known deletion before allowing reads.
            Assert.Equal(HttpStatusCode.OK, (await recoveredOwner.DeleteAsync(deletion)).StatusCode);
            Assert.Equal(HttpStatusCode.Unauthorized, (await recoveredOwner.GetAsync($"{deletion}/profile")).StatusCode);
            Assert.Equal(HttpStatusCode.NotFound, (await recoveredFriend.GetAsync(link)).StatusCode);
            Assert.False(await db.WorkoutRecords.AnyAsync(w => w.Id == workout));
            Assert.False(await db.UserAccounts.AnyAsync(u => u.FirebaseUid == owner));
            Assert.Equal(friend, await db.UserAccounts.Where(u => u.FirebaseUid == friend)
                .Select(u => u.DisplayName).SingleAsync());
        }
        finally
        {
            await Run("dropdb", restored);
        }

        async Task Run(string command, params string[] arguments)
        {
            var info = new ProcessStartInfo("docker") { UseShellExecute = false, CreateNoWindow = true };
            foreach (var value in new[] { "exec", container, command, "-U", "postgres" }.Concat(arguments))
                info.ArgumentList.Add(value);
            using var process = Process.Start(info)!;
            await process.WaitForExitAsync().WaitAsync(TimeSpan.FromMinutes(2));
            Assert.Equal(0, process.ExitCode);
        }
    }
}
