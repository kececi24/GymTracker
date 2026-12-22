using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using GymTracker.Api.Moderation;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class ModerationEndpointsTests(PostgresApiFactory baseFactory)
{
    private const string Staff = "moderation-test-staff";
    private const string Reader = "moderation-test-reader";
    private const string Reports = "/api/admin/moderation/reports";
    private const string Submit = "/api/moderation/reports";

    [Fact]
    public async Task IntakeQueuesBothSourcesAndStaffCanAssignAndResolveWithoutCopyingPrivateContent()
    {
        var suffix = Guid.NewGuid().ToString("N");
        var reporter = "moderation-reporter-" + suffix;
        var sender = "moderation-sender-" + suffix;
        var stranger = "moderation-stranger-" + suffix;
        const string syntheticEmail = "fixture@example.test";
        const string unrelatedMessage = "Unrelated fixture message";
        const string coachPrompt = "Sensitive coach prompt fixture";
        const string coachReply = "Sensitive coach reply fixture";
        var now = DateTimeOffset.UtcNow;
        var group = new FriendGroup { Id = Guid.NewGuid(), Name = "Synthetic test group", CreatorUid = sender };
        group.Members.Add(new GroupMember { UserUid = sender });
        group.Members.Add(new GroupMember { UserUid = reporter });
        var message = new GroupMessage
        {
            GroupId = group.Id,
            SenderUid = sender,
            Text = "Targeted excerpt: " + syntheticEmail,
            SentAtUtc = now
        };
        var conversation = new CoachConversation { Id = Guid.NewGuid(), OwnerUid = reporter, Purpose = CoachPurposes.Nutrition };
        var input = new CoachMessage
        {
            Id = Guid.NewGuid(),
            ConversationId = conversation.Id,
            CreatedAtUtc = now,
            Role = "user",
            Text = coachPrompt,
            ImageBytes = [1, 2, 3],
            ImageMimeType = "image/jpeg"
        };
        var output = new CoachMessage
        {
            Id = Guid.NewGuid(),
            ConversationId = conversation.Id,
            CreatedAtUtc = now,
            Role = "assistant",
            Text = coachReply
        };
        await using var factory = CreateFactory(true, reporter, sender, stranger, Staff, Reader);
        using var asReporter = Client(factory, reporter);
        using var asStranger = Client(factory, stranger);
        using var asReader = Client(factory, Reader);
        using var asStaff = Client(factory, Staff);
        using var anonymous = factory.CreateClient();
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        db.AddRange(new[] { reporter, sender, stranger }.Select(uid => new UserAccount
        {
            FirebaseUid = uid,
            DisplayName = "Synthetic account",
            CreatedAtUtc = now,
            UpdatedAtUtc = now
        }));
        db.AddRange(group, conversation, message, input, output, new GroupMessage
        {
            GroupId = group.Id,
            SenderUid = sender,
            Text = unrelatedMessage,
            SentAtUtc = now
        });
        await db.SaveChangesAsync();

        var groupRequest = new
        {
            targetType = "groupMessage",
            targetId = message.Id.ToString(System.Globalization.CultureInfo.InvariantCulture),
            groupId = group.Id,
            reason = "harassment"
        };
        var coachRequest = new { targetType = "coachResponse", targetId = output.Id.ToString("D"), reason = "unsafe" };
        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.PostAsJsonAsync(Submit, groupRequest)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await asStranger.PostAsJsonAsync(Submit, groupRequest)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await asStranger.PostAsJsonAsync(Submit, coachRequest)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await asReporter.PostAsJsonAsync(Submit,
            new { targetType = "coachResponse", targetId = input.Id.ToString("D"), reason = "unsafe" })).StatusCode);

        var groupId = await ReceiptAsync(asReporter, groupRequest, HttpStatusCode.Created);
        Assert.Equal(groupId, await ReceiptAsync(asReporter, groupRequest, HttpStatusCode.OK));
        var coachId = await ReceiptAsync(asReporter, coachRequest, HttpStatusCode.Created);
        var userId = await ReceiptAsync(asReporter,
            new { targetType = "user", targetId = sender, groupId = group.Id, reason = "spam" }, HttpStatusCode.Created);
        Assert.Equal(HttpStatusCode.Forbidden, (await asReporter.GetAsync(Reports)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await asReporter.GetAsync($"{Reports}/{groupId}")).StatusCode);

        var readPermission = await asReader.GetFromJsonAsync<JsonElement>("/api/admin/moderation/permissions");
        Assert.False(readPermission.GetProperty("canModerate").GetBoolean());
        var moderatorPermission = await asStaff.GetFromJsonAsync<JsonElement>("/api/admin/moderation/permissions");
        Assert.True(moderatorPermission.GetProperty("canModerate").GetBoolean());
        var queue = await asReader.GetFromJsonAsync<JsonElement>($"{Reports}?source=coach&status=open");
        Assert.Contains(queue.GetProperty("items").EnumerateArray(), x => x.GetProperty("id").GetGuid() == coachId);
        Assert.DoesNotContain(queue.GetProperty("items").EnumerateArray(), x => x.GetProperty("id").GetGuid() == groupId);
        var detail = await asReader.GetStringAsync($"{Reports}/{coachId}");
        Assert.Contains("nutrition", detail);
        Assert.DoesNotContain(reporter, detail);
        Assert.DoesNotContain(coachPrompt, detail);
        Assert.DoesNotContain(coachReply, detail);
        Assert.DoesNotContain("imageBytes", detail);
        var groupDetail = await asReader.GetStringAsync($"{Reports}/{groupId}");
        Assert.DoesNotContain(syntheticEmail, groupDetail);
        Assert.DoesNotContain(sender, groupDetail);
        Assert.Equal(HttpStatusCode.Forbidden, (await asReader.GetAsync($"{Reports}/{groupId}/preview")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await asStaff.GetAsync($"{Reports}/{coachId}/preview")).StatusCode);
        var preview = await asStaff.GetStringAsync($"{Reports}/{groupId}/preview");
        Assert.Contains("Targeted excerpt: [redacted]", preview);
        Assert.DoesNotContain(syntheticEmail, preview);
        Assert.DoesNotContain(unrelatedMessage, preview);

        foreach (var caseId in new[] { groupId, coachId, userId })
        {
            var assign = new { version = 1, status = "inReview", assignee = Staff, decisionReason = "triage" };
            Assert.Equal(HttpStatusCode.Forbidden, (await asReader.PatchAsJsonAsync($"{Reports}/{caseId}", assign)).StatusCode);
            Assert.Equal(HttpStatusCode.OK, (await asStaff.PatchAsJsonAsync($"{Reports}/{caseId}", assign)).StatusCode);
            Assert.Equal(HttpStatusCode.Conflict, (await asStaff.PatchAsJsonAsync($"{Reports}/{caseId}", assign)).StatusCode);
            var resolution = caseId == coachId
                ? new { version = 2, status = "escalated", disposition = "escalate", decisionReason = "safetyEscalation" }
                : new { version = 2, status = "resolved", disposition = "noAction", decisionReason = "noViolation" };
            Assert.Equal(HttpStatusCode.OK, (await asStaff.PatchAsJsonAsync($"{Reports}/{caseId}", resolution)).StatusCode);
        }

        var assigned = await asStaff.GetFromJsonAsync<JsonElement>($"{Reports}?source=coach&status=escalated&assignee={Staff}");
        Assert.Contains(assigned.GetProperty("items").EnumerateArray(), x => x.GetProperty("id").GetGuid() == coachId);
        var audit = await db.Set<ModerationAudit>().AsNoTracking().Where(x => x.ReportId == groupId).ToListAsync();
        Assert.Contains(audit, x => x.Action == "previewRead" && x.ActorUid == Staff);
        Assert.Contains(audit, x => x.Action == "caseRead" && x.ActorUid == Reader);
        Assert.Contains(audit, x => x.Action == "caseUpdated" && x.PreviousStatus == "open" && x.Assignee == Staff);
        Assert.Contains(audit, x => x.Action == "caseUpdated" && x.Status == "resolved" && x.Reason == "noViolation");
        Assert.DoesNotContain(syntheticEmail, JsonSerializer.Serialize(audit));
        Assert.DoesNotContain(sender, JsonSerializer.Serialize(audit));
    }

    [Fact]
    public async Task NonStrictAuthenticationCannotReadStaffCasesEvenWithConfiguredStaffIdentity()
    {
        await using var factory = CreateFactory(false, Staff);
        using var staff = Client(factory, Staff);
        Assert.Equal(HttpStatusCode.Forbidden, (await staff.GetAsync(Reports)).StatusCode);
    }

    [Fact]
    public async Task CasesAndOperationalAuditExpireSeparatelyAndAccountErasureDropsRelatedEvidence()
    {
        var suffix = Guid.NewGuid().ToString("N");
        var reporter = "moderation-retention-reporter-" + suffix;
        var subject = "moderation-retention-subject-" + suffix;
        var now = DateTimeOffset.UtcNow;
        await using var scope = baseFactory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        db.AddRange(new UserAccount { FirebaseUid = reporter }, new UserAccount { FirebaseUid = subject });
        var expired = StoredCase("123", -91);
        var retained = StoredCase("124", -7);
        var newAudit = new ModerationAudit
        {
            Id = Guid.NewGuid(),
            ReportId = expired.Id,
            ActorUid = Staff,
            Action = "caseRead",
            Reason = "caseReview",
            OccurredAtUtc = now.AddDays(-91)
        };
        var expiredAudit = new ModerationAudit
        {
            Id = Guid.NewGuid(),
            ReportId = expired.Id,
            ActorUid = Staff,
            Action = "caseRead",
            Reason = "caseReview",
            OccurredAtUtc = now.AddDays(-366)
        };
        db.AddRange(expired, retained, newAudit, expiredAudit);
        await db.SaveChangesAsync();

        await ModerationRetentionService.PurgeAsync(db, now, new ModerationOptions(), CancellationToken.None);
        Assert.False(await db.Set<ModerationReport>().AnyAsync(x => x.Id == expired.Id));
        Assert.True(await db.Set<ModerationReport>().AnyAsync(x => x.Id == retained.Id));
        Assert.False(await db.Set<ModerationAudit>().AnyAsync(x => x.Id == expiredAudit.Id));
        Assert.True(await db.Set<ModerationAudit>().AnyAsync(x => x.Id == newAudit.Id));

        await db.UserAccounts.Where(x => x.FirebaseUid == subject).ExecuteDeleteAsync();
        Assert.False(await db.Set<ModerationReport>().AnyAsync(x => x.Id == retained.Id));
        Assert.True(await db.Set<ModerationAudit>().AnyAsync(x => x.Id == newAudit.Id));
        return;

        ModerationReport StoredCase(string target, int days) => new()
        {
            Id = Guid.NewGuid(),
            Source = "ugc",
            TargetType = "groupMessage",
            TargetId = target,
            Reason = "harassment",
            ReporterUid = reporter,
            SubjectUid = subject,
            CreatedAtUtc = now.AddDays(days),
            UpdatedAtUtc = now.AddDays(days)
        };
    }

    private WebApplicationFactory<Program> CreateFactory(bool strict, params string[] identities) =>
        baseFactory.WithWebHostBuilder(builder =>
        {
            builder.UseEnvironment("Development");
            builder.ConfigureAppConfiguration((_, config) => config.AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["FirebaseAuth:AllowDevelopmentTokens"] = strict ? "false" : "true",
                ["FirebaseAuth:VerifySignatureAndRevocation"] = strict ? "true" : "false",
                ["Moderation:Enabled"] = "true",
                ["Moderation:ReaderUids:0"] = Reader,
                ["Moderation:ModeratorUids:0"] = Staff
            }));
            builder.ConfigureServices(services =>
            {
                services.RemoveAll<IFirebaseTokenVerifier>();
                services.AddSingleton<IFirebaseTokenVerifier>(new SyntheticVerifier(identities));
            });
        });

    private static HttpClient Client(WebApplicationFactory<Program> factory, string identity)
    {
        var client = factory.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", "fixture-" + identity);
        return client;
    }

    private static async Task<Guid> ReceiptAsync(HttpClient client, object request, HttpStatusCode expected)
    {
        using var response = await client.PostAsJsonAsync(Submit, request);
        Assert.Equal(expected, response.StatusCode);
        return (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();
    }

    private sealed class SyntheticVerifier(IEnumerable<string> identities) : IFirebaseTokenVerifier
    {
        private readonly Dictionary<string, string> _tokens = identities.ToDictionary(x => "fixture-" + x, x => x, StringComparer.Ordinal);

        public Task<TokenVerificationResult> VerifyIdTokenAsync(string rawToken, CancellationToken ct = default)
        {
            var now = DateTimeOffset.UtcNow;
            return Task.FromResult(_tokens.TryGetValue(rawToken, out var uid)
                ? TokenVerificationResult.Valid(new VerifiedFirebaseToken(uid, null, "password", now.AddHours(1), now, now))
                : TokenVerificationResult.Invalid());
        }
    }
}
