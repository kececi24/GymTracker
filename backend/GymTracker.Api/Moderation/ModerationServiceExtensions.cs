using System.Security.Claims;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace GymTracker.Api.Moderation;

internal sealed class ModerationOptions
{
    public const string SectionName = "Moderation";
    public bool Enabled { get; set; }
    public string[] ReaderUids { get; set; } = [];
    public string[] ModeratorUids { get; set; } = [];
    public int ReportRetentionDays { get; set; } = 90;
    public int AuditRetentionDays { get; set; } = 365;

    public bool CanModerate(string uid) => ModeratorUids.Contains(uid, StringComparer.Ordinal);
    public bool CanRead(string uid) => CanModerate(uid) || ReaderUids.Contains(uid, StringComparer.Ordinal);

    public bool IsValid() =>
        ReportRetentionDays is >= 1 and <= 180 &&
        AuditRetentionDays >= ReportRetentionDays && AuditRetentionDays <= 730 &&
        ReaderUids.Length <= 100 && ModeratorUids.Length <= 100 &&
        ReaderUids.Concat(ModeratorUids).All(ModerationServiceExtensions.IsValidUid);
}

internal static class ModerationServiceExtensions
{
    internal const string SubmitPolicy = "Moderation:Submit";
    internal const string ReadPolicy = "Moderation:Read";
    internal const string ModeratePolicy = "Moderation:Act";

    public static IServiceCollection AddGymTrackerModeration(this IServiceCollection services, IConfiguration configuration)
    {
        services.AddOptions<ModerationOptions>().Bind(configuration.GetSection(ModerationOptions.SectionName))
            .Validate(x => x.IsValid(), "Invalid moderation staff or retention configuration.")
            .ValidateOnStart();
        services.AddHostedService<ModerationRetentionService>();
        services.AddAuthorization(auth =>
        {
            foreach (var policyName in new[] { SubmitPolicy, ReadPolicy, ModeratePolicy })
            {
                auth.AddPolicy(policyName, policy =>
                {
                    policy.AddAuthenticationSchemes(FirebaseAuthConstants.SchemeName);
                    policy.RequireAuthenticatedUser();
                    policy.RequireAssertion(context =>
                    {
                        if (context.Resource is not HttpContext http || ReadUid(context.User) is not { } uid)
                            return false;
                        var firebase = http.RequestServices.GetRequiredService<IOptions<FirebaseAuthOptions>>().Value;
                        var options = http.RequestServices.GetRequiredService<IOptions<ModerationOptions>>().Value;
                        return options.Enabled && !firebase.AllowDevelopmentTokens && firebase.VerifySignatureAndRevocation &&
                            (policyName == SubmitPolicy ||
                             (policyName == ReadPolicy ? options.CanRead(uid) : options.CanModerate(uid)));
                    });
                });
            }
        });
        return services;
    }

    private static string? ReadUid(ClaimsPrincipal principal) => principal.Identities
        .FirstOrDefault(x => x.IsAuthenticated && x.AuthenticationType == FirebaseAuthConstants.SchemeName)
        ?.FindFirst(FirebaseAuthConstants.UidClaimType)?.Value is { } uid && IsValidUid(uid) ? uid : null;

    internal static string Uid(ClaimsPrincipal principal) => ReadUid(principal)!;

    internal static bool IsValidUid(string? uid) =>
        uid is { Length: > 0 and <= 128 } && !uid.Any(x => char.IsWhiteSpace(x) || char.IsControl(x));
}

internal sealed class ModerationRetentionService(
    IServiceScopeFactory scopes,
    TimeProvider clock,
    IOptions<ModerationOptions> options,
    ILogger<ModerationRetentionService> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        // Purge existing records on schedule even if report intake is temporarily disabled.
        using var timer = new PeriodicTimer(TimeSpan.FromHours(1), clock);
        while (await timer.WaitForNextTickAsync(stoppingToken))
        {
            try
            {
                await using var scope = scopes.CreateAsyncScope();
                var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
                await PurgeAsync(db, clock.GetUtcNow(), options.Value, stoppingToken);
            }
            catch (Exception) when (!stoppingToken.IsCancellationRequested)
            {
                // A DB/provider exception can include sensitive command data. Do not print it.
                logger.LogError("Moderation retention cleanup failed; retrying on the next sweep.");
            }
        }
    }

    internal static async Task PurgeAsync(
        GymTrackerDbContext db, DateTimeOffset utcNow, ModerationOptions options, CancellationToken ct)
    {
        var reportCutoff = utcNow.AddDays(-options.ReportRetentionDays);
        var auditCutoff = utcNow.AddDays(-options.AuditRetentionDays);
        await db.Set<ModerationReport>().Where(r => r.CreatedAtUtc <= reportCutoff).ExecuteDeleteAsync(ct);
        await db.Set<ModerationAudit>().Where(a => a.OccurredAtUtc <= auditCutoff).ExecuteDeleteAsync(ct);
    }
}
