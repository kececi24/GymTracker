using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Notifications;

public enum FcmSendOutcome
{
    Sent = 0,
    PermanentTokenFailure = 1,
    TransientFailure = 2,
    SessionNoLongerEligible = 3
}

public sealed class FcmReminderService(
    IServiceScopeFactory scopes,
    IHttpClientFactory clients,
    IConfiguration configuration,
    ILogger<FcmReminderService> logger,
    TimeProvider clock) : BackgroundService
{
    public static readonly TimeSpan StaleTokenTtl = TimeSpan.FromDays(60);
    private static readonly TimeSpan StaleTokenPruneInterval = TimeSpan.FromHours(6);

    /// <summary>Arbitrary database-wide advisory lock key, used only for reminder dispatch.</summary>
    private const long DispatchLockKey = 0x47_56_52_45_4D_49_4E_44;

    private string? _accessToken;
    private DateTimeOffset _tokenExpires;
    private DateTimeOffset? _lastStalePruneAtUtc;

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromSeconds(30));
        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                await PruneStaleTokensIfDueAsync(stoppingToken);
                await DispatchAsync(stoppingToken);
            }
            catch (Exception error) when (!stoppingToken.IsCancellationRequested)
            {
                logger.LogWarning(error, "Reminder dispatch failed; it will retry.");
            }

            await timer.WaitForNextTickAsync(stoppingToken);
        }
    }

    public static async Task<int> PruneStaleTokensAsync(
        GymTrackerDbContext db,
        DateTimeOffset now,
        CancellationToken token)
    {
        var cutoff = now - StaleTokenTtl;
        return await db.DeviceTokens
            .Where(x => x.UpdatedAtUtc < cutoff)
            .ExecuteDeleteAsync(token);
    }

    public static bool IsPermanentTokenFailure(HttpStatusCode statusCode, string? responseBody)
    {
        if (statusCode == HttpStatusCode.NotFound)
        {
            return true;
        }

        if (statusCode != HttpStatusCode.BadRequest || string.IsNullOrWhiteSpace(responseBody))
        {
            return false;
        }

        try
        {
            using var document = JsonDocument.Parse(responseBody);
            if (document.RootElement.TryGetProperty("error", out var errorElement)
                && errorElement.ValueKind == JsonValueKind.Object)
            {
                if (errorElement.TryGetProperty("details", out var detailsElement)
                    && detailsElement.ValueKind == JsonValueKind.Array)
                {
                    foreach (var detail in detailsElement.EnumerateArray())
                    {
                        if (detail.ValueKind == JsonValueKind.Object
                            && detail.TryGetProperty("errorCode", out var codeElement)
                            && codeElement.ValueKind == JsonValueKind.String
                            && codeElement.GetString() is "UNREGISTERED" or "INVALID_ARGUMENT")
                        {
                            return true;
                        }
                    }
                }

                if (errorElement.TryGetProperty("status", out var statusElement)
                    && statusElement.ValueKind == JsonValueKind.String
                    && statusElement.GetString() is "INVALID_ARGUMENT" or "NOT_FOUND")
                {
                    return true;
                }
            }
        }
        catch (JsonException)
        {
            return responseBody.Contains("UNREGISTERED", StringComparison.OrdinalIgnoreCase)
                || responseBody.Contains("INVALID_ARGUMENT", StringComparison.OrdinalIgnoreCase);
        }

        return false;
    }

    private async Task PruneStaleTokensIfDueAsync(CancellationToken token)
    {
        if (string.IsNullOrWhiteSpace(configuration.GetConnectionString("GymTracker")))
        {
            return;
        }

        var now = clock.GetUtcNow();
        if (_lastStalePruneAtUtc is not null && now - _lastStalePruneAtUtc.Value < StaleTokenPruneInterval)
        {
            return;
        }

        await using var scope = scopes.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        var removed = await PruneStaleTokensAsync(db, now, token);
        _lastStalePruneAtUtc = now;
        if (removed > 0)
        {
            logger.LogInformation("Pruned {Count} stale device token(s) older than {Days} days.", removed, StaleTokenTtl.TotalDays);
        }
    }

    public async Task DispatchAsync(CancellationToken token)
    {
        if (string.IsNullOrWhiteSpace(configuration["Fcm:ServiceAccountJson"]))
        {
            return;
        }

        await using var scope = scopes.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();

        // Only one API instance may dispatch at a time; otherwise two can send the same reminder before either
        // records it. The lock belongs to the database connection, so it must stay open and a crash releases it.
        await db.Database.OpenConnectionAsync(token);
        try
        {
            var acquired = await db.Database
                .SqlQuery<bool>($"SELECT pg_try_advisory_lock({DispatchLockKey}) AS \"Value\"")
                .ToListAsync(token);
            if (!acquired[0])
            {
                return;
            }

            try
            {
                await DispatchDueRemindersAsync(db, token);
            }
            finally
            {
                await db.Database.ExecuteSqlAsync(
                    $"SELECT pg_advisory_unlock({DispatchLockKey})", CancellationToken.None);
            }
        }
        finally
        {
            await db.Database.CloseConnectionAsync();
        }
    }

    private async Task DispatchDueRemindersAsync(GymTrackerDbContext db, CancellationToken token)
    {
        var now = clock.GetUtcNow();
        var due = await OwnerReminders(db)
            .Concat(InviteeReminders(db))
            .Where(x => x.StartAtUtc >= now && x.StartAtUtc <= now.AddDays(1))
            .ToListAsync(token);

        foreach (var reminder in due.Where(x => x.StartAtUtc.AddMinutes(-x.LeadMinutes) <= now)
            .OrderBy(x => x.StartAtUtc))
        {
            var devices = await db.DeviceTokens.AsNoTracking()
                .Where(x => x.OwnerUid == reminder.RecipientUid)
                .Select(x => new { x.Id, x.Token })
                .ToListAsync(token);

            var sent = false;
            foreach (var device in devices)
            {
                // Re-check before each device so a cancellation, completion, move, or disabled preference suppresses the send.
                if (!await IsStillDueAsync(db, reminder, token))
                {
                    break;
                }

                var outcome = await SendAsync(device.Token, reminder, db, token);
                if (outcome == FcmSendOutcome.Sent)
                {
                    sent = true;
                }
                else if (outcome == FcmSendOutcome.PermanentTokenFailure)
                {
                    await db.DeviceTokens.Where(x => x.Id == device.Id).ExecuteDeleteAsync(token);
                    logger.LogInformation("Removed dead device token {DeviceId} after permanent FCM rejection.", device.Id);
                }
            }

            if (sent)
            {
                await RecordSentAsync(db, reminder, token);
            }
        }
    }

    private async Task<FcmSendOutcome> SendAsync(
        string deviceToken,
        DueReminder reminder,
        GymTrackerDbContext db,
        CancellationToken token)
    {
        using var credential = JsonDocument.Parse(configuration["Fcm:ServiceAccountJson"]!);
        var projectId = credential.RootElement.GetProperty("project_id").GetString();
        var accessToken = await GetAccessTokenAsync(credential.RootElement, token);

        // Fetching an OAuth token can take time. Re-check after that network call,
        // immediately before sending, so a cancellation or disabled preference during token refresh wins.
        var now = clock.GetUtcNow();
        if (reminder.StartAtUtc < now || !await IsStillDueAsync(db, reminder, token))
        {
            return FcmSendOutcome.SessionNoLongerEligible;
        }

        var client = clients.CreateClient();
        using var request = new HttpRequestMessage(
            HttpMethod.Post,
            $"https://fcm.googleapis.com/v1/projects/{Uri.EscapeDataString(projectId!)}/messages:send");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);
        request.Content = JsonContent.Create(new
        {
            message = new
            {
                token = deviceToken,
                notification = new
                {
                    title = "Workout reminder",
                    body = reminder.InvitationId is null
                        ? "Your planned workout starts soon."
                        : "Your joint workout starts soon."
                },
                data = new
                {
                    scheduledSessionId = reminder.SessionId.ToString()
                }
            }
        });

        using var response = await client.SendAsync(request, token);
        if (response.IsSuccessStatusCode)
        {
            return FcmSendOutcome.Sent;
        }

        var responseBody = await response.Content.ReadAsStringAsync(token);
        if (IsPermanentTokenFailure(response.StatusCode, responseBody))
        {
            logger.LogWarning(
                "FCM permanently rejected device token for session {SessionId} with {Status}.",
                reminder.SessionId,
                response.StatusCode);
            return FcmSendOutcome.PermanentTokenFailure;
        }

        logger.LogWarning(
            "FCM rejected reminder for session {SessionId}: {Status}",
            reminder.SessionId,
            response.StatusCode);
        return FcmSendOutcome.TransientFailure;
    }

    /// <summary>One unsent reminder for one participant of a session.</summary>
    private sealed record DueReminder
    {
        public required Guid SessionId { get; init; }
        public required DateTimeOffset StartAtUtc { get; init; }
        public required string RecipientUid { get; init; }
        public required int LeadMinutes { get; init; }

        /// <summary>Set for an accepted invitee, null for the session owner.</summary>
        public required Guid? InvitationId { get; init; }
    }

    private static IQueryable<ScheduledSession> ActiveSessions(GymTrackerDbContext db) =>
        db.ScheduledSessions.AsNoTracking().Where(x => x.CancelledAtUtc == null && x.CompletedWorkoutId == null);

    private static IQueryable<DueReminder> OwnerReminders(GymTrackerDbContext db) =>
        from session in ActiveSessions(db)
        join owner in db.UserAccounts on session.OwnerUid equals owner.FirebaseUid
        where session.ReminderSentAtUtc == null && session.ReminderLeadMinutes > 0 && owner.WorkoutRemindersEnabled
        select new DueReminder
        {
            SessionId = session.Id,
            StartAtUtc = session.StartAtUtc,
            RecipientUid = session.OwnerUid,
            LeadMinutes = session.ReminderLeadMinutes,
            InvitationId = null
        };

    // The session's lead time is the owner's choice, so an invitee is reminded at their own default lead time.
    private static IQueryable<DueReminder> InviteeReminders(GymTrackerDbContext db) =>
        from invitation in db.JointWorkoutInvitations
        join session in ActiveSessions(db) on invitation.ScheduledSessionId equals session.Id
        join invitee in db.UserAccounts on invitation.InviteeUid equals invitee.FirebaseUid
        where invitation.Status == JointWorkoutInvitationStatus.Accepted
            && (invitation.RemindedForStartAtUtc == null || invitation.RemindedForStartAtUtc != session.StartAtUtc)
            && invitee.WorkoutRemindersEnabled && invitee.DefaultReminderLeadMinutes > 0
        select new DueReminder
        {
            SessionId = session.Id,
            StartAtUtc = session.StartAtUtc,
            RecipientUid = invitation.InviteeUid,
            LeadMinutes = invitee.DefaultReminderLeadMinutes,
            InvitationId = invitation.Id
        };

    private static Task<bool> IsStillDueAsync(GymTrackerDbContext db, DueReminder reminder, CancellationToken token) =>
        (reminder.InvitationId is null ? OwnerReminders(db) : InviteeReminders(db))
            .AnyAsync(x => x.SessionId == reminder.SessionId && x.RecipientUid == reminder.RecipientUid
                && x.StartAtUtc == reminder.StartAtUtc && x.LeadMinutes == reminder.LeadMinutes, token);

    private async Task RecordSentAsync(GymTrackerDbContext db, DueReminder reminder, CancellationToken token)
    {
        if (reminder.InvitationId is { } invitationId)
        {
            await db.JointWorkoutInvitations.Where(x => x.Id == invitationId)
                .ExecuteUpdateAsync(x => x.SetProperty(i => i.RemindedForStartAtUtc, reminder.StartAtUtc), token);
            return;
        }

        // Skip a session that moved while sending; its new time still needs a reminder.
        await ActiveSessions(db)
            .Where(x => x.Id == reminder.SessionId && x.StartAtUtc == reminder.StartAtUtc
                && x.ReminderLeadMinutes == reminder.LeadMinutes && x.ReminderSentAtUtc == null)
            .ExecuteUpdateAsync(x => x.SetProperty(s => s.ReminderSentAtUtc, clock.GetUtcNow()), token);
    }

    private async Task<string> GetAccessTokenAsync(JsonElement credential, CancellationToken token)
    {
        if (_accessToken is not null && _tokenExpires > clock.GetUtcNow().AddMinutes(2))
        {
            return _accessToken;
        }

        var now = clock.GetUtcNow().ToUnixTimeSeconds();
        static string Encode(byte[] bytes) => Convert.ToBase64String(bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_');
        var header = Encode(Encoding.UTF8.GetBytes("{\"alg\":\"RS256\",\"typ\":\"JWT\"}"));
        var claims = Encode(JsonSerializer.SerializeToUtf8Bytes(new
        {
            iss = credential.GetProperty("client_email").GetString(),
            scope = "https://www.googleapis.com/auth/firebase.messaging",
            aud = credential.GetProperty("token_uri").GetString(),
            iat = now,
            exp = now + 3600
        }));

        using var rsa = RSA.Create();
        rsa.ImportFromPem(credential.GetProperty("private_key").GetString()!);
        var unsigned = $"{header}.{claims}";
        var signature = Encode(rsa.SignData(Encoding.ASCII.GetBytes(unsigned), HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1));
        using var response = await clients.CreateClient().PostAsync(
            credential.GetProperty("token_uri").GetString(),
            new FormUrlEncodedContent(new Dictionary<string, string>
            {
                ["grant_type"] = "urn:ietf:params:oauth:grant-type:jwt-bearer",
                ["assertion"] = $"{unsigned}.{signature}"
            }),
            token);
        response.EnsureSuccessStatusCode();
        using var body = JsonDocument.Parse(await response.Content.ReadAsStringAsync(token));
        _accessToken = body.RootElement.GetProperty("access_token").GetString()!;
        _tokenExpires = clock.GetUtcNow().AddSeconds(body.RootElement.GetProperty("expires_in").GetInt32());
        return _accessToken;
    }
}
