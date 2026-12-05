using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Notifications;

public sealed class FcmReminderService(IServiceScopeFactory scopes, IHttpClientFactory clients,
    IConfiguration configuration, ILogger<FcmReminderService> logger, TimeProvider clock) : BackgroundService
{
    private string? _accessToken;
    private DateTimeOffset _tokenExpires;

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromSeconds(30));
        while (!stoppingToken.IsCancellationRequested)
        {
            try { await DispatchAsync(stoppingToken); }
            catch (Exception error) when (!stoppingToken.IsCancellationRequested)
            { logger.LogWarning(error, "Reminder dispatch failed; it will retry."); }
            await timer.WaitForNextTickAsync(stoppingToken);
        }
    }

    private async Task DispatchAsync(CancellationToken token)
    {
        if (string.IsNullOrWhiteSpace(configuration["Fcm:ServiceAccountJson"])) return;
        await using var scope = scopes.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        var now = clock.GetUtcNow();
        var candidates = await db.ScheduledSessions.AsNoTracking()
            .Where(x => x.CancelledAtUtc == null && x.CompletedWorkoutId == null && x.ReminderSentAtUtc == null
                && x.ReminderLeadMinutes > 0 && x.StartAtUtc >= now && x.StartAtUtc <= now.AddDays(1))
            .ToListAsync(token);
        foreach (var candidate in candidates.Where(x => x.StartAtUtc.AddMinutes(-x.ReminderLeadMinutes) <= now))
        {
            // Reload immediately before dispatch so a cancellation or completion suppresses the send.
            var session = await db.ScheduledSessions.AsNoTracking().SingleOrDefaultAsync(x => x.Id == candidate.Id, token);
            if (session is null || session.CancelledAtUtc is not null || session.CompletedWorkoutId is not null || session.ReminderSentAtUtc is not null) continue;
            var deviceTokens = await db.DeviceTokens.AsNoTracking().Where(x => x.OwnerUid == session.OwnerUid)
                .Select(x => x.Token).ToListAsync(token);
            var sent = false;
            foreach (var deviceToken in deviceTokens)
            {
                if (!await db.ScheduledSessions.AsNoTracking().AnyAsync(x => x.Id == session.Id &&
                    x.CancelledAtUtc == null && x.CompletedWorkoutId == null && x.ReminderSentAtUtc == null, token)) break;
                sent |= await SendAsync(deviceToken, session, token);
            }
            if (sent)
                await db.ScheduledSessions.Where(x => x.Id == session.Id && x.CancelledAtUtc == null && x.CompletedWorkoutId == null && x.ReminderSentAtUtc == null)
                    .ExecuteUpdateAsync(x => x.SetProperty(s => s.ReminderSentAtUtc, clock.GetUtcNow()), token);
        }
    }

    private async Task<bool> SendAsync(string deviceToken, ScheduledSession session, CancellationToken token)
    {
        using var credential = JsonDocument.Parse(configuration["Fcm:ServiceAccountJson"]!);
        var projectId = credential.RootElement.GetProperty("project_id").GetString();
        var accessToken = await GetAccessTokenAsync(credential.RootElement, token);
        var client = clients.CreateClient();
        using var request = new HttpRequestMessage(HttpMethod.Post,
            $"https://fcm.googleapis.com/v1/projects/{Uri.EscapeDataString(projectId!)}/messages:send");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);
        request.Content = JsonContent.Create(new { message = new {
            token = deviceToken,
            notification = new { title = "Workout reminder", body = "Your planned workout starts soon." },
            data = new { scheduledSessionId = session.Id.ToString() }
        }});
        using var response = await client.SendAsync(request, token);
        if (response.IsSuccessStatusCode) return true;
        logger.LogWarning("FCM rejected reminder for session {SessionId}: {Status}", session.Id, response.StatusCode);
        return false;
    }

    private async Task<string> GetAccessTokenAsync(JsonElement credential, CancellationToken token)
    {
        if (_accessToken is not null && _tokenExpires > clock.GetUtcNow().AddMinutes(2)) return _accessToken;
        var now = clock.GetUtcNow().ToUnixTimeSeconds();
        static string Encode(byte[] bytes) => Convert.ToBase64String(bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_');
        var header = Encode(Encoding.UTF8.GetBytes("{\"alg\":\"RS256\",\"typ\":\"JWT\"}"));
        var claims = Encode(JsonSerializer.SerializeToUtf8Bytes(new {
            iss = credential.GetProperty("client_email").GetString(),
            scope = "https://www.googleapis.com/auth/firebase.messaging",
            aud = credential.GetProperty("token_uri").GetString(), iat = now, exp = now + 3600
        }));
        using var rsa = RSA.Create();
        rsa.ImportFromPem(credential.GetProperty("private_key").GetString()!);
        var unsigned = $"{header}.{claims}";
        var signature = Encode(rsa.SignData(Encoding.ASCII.GetBytes(unsigned), HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1));
        using var response = await clients.CreateClient().PostAsync(credential.GetProperty("token_uri").GetString(),
            new FormUrlEncodedContent(new Dictionary<string, string> {
                ["grant_type"] = "urn:ietf:params:oauth:grant-type:jwt-bearer", ["assertion"] = $"{unsigned}.{signature}"
            }), token);
        response.EnsureSuccessStatusCode();
        using var body = JsonDocument.Parse(await response.Content.ReadAsStringAsync(token));
        _accessToken = body.RootElement.GetProperty("access_token").GetString()!;
        _tokenExpires = clock.GetUtcNow().AddSeconds(body.RootElement.GetProperty("expires_in").GetInt32());
        return _accessToken;
    }
}
