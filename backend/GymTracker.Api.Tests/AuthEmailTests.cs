using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using GymTracker.Api.Auth;
using GymTracker.Api.Endpoints;
using Microsoft.AspNetCore.Hosting;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Options;
using Xunit;

namespace GymTracker.Api.Tests;

public sealed class AuthEmailUnitTests
{
    [Fact]
    public void DirectActionUrl_ExtractsCodeAndTargetsGymViaActionPage()
    {
        var generated =
            "https://gymtracker-dd0d6.firebaseapp.com/__/auth/action" +
            "?mode=verifyEmail&oobCode=code%2B123&continueUrl=https%3A%2F%2Fgymvia.app%2Fauth%2Faction.html";

        var direct = AuthEmailTemplates.DirectActionUrl(generated, AuthEmailKind.VerifyEmail);

        Assert.Equal("https://gymvia.app/auth/action.html?mode=verifyEmail&oobCode=code%2B123", direct);
        Assert.Throws<InvalidOperationException>(() =>
            AuthEmailTemplates.DirectActionUrl(generated, AuthEmailKind.ResetPassword));
        Assert.Throws<InvalidOperationException>(() =>
            AuthEmailTemplates.DirectActionUrl("https://example.com/?mode=verifyEmail", AuthEmailKind.VerifyEmail));
    }

    [Fact]
    public void RenderHtml_EscapesActionUrlAndUsesGymViaBranding()
    {
        var html = AuthEmailTemplates.RenderHtml(
            AuthEmailKind.ResetPassword,
            "https://gymvia.app/auth/action.html?mode=resetPassword&oobCode=x&lang=en");

        Assert.Contains("GYMVIA", html);
        Assert.Contains("#080810", html);
        Assert.Contains("#ff3d00", html);
        Assert.Contains("Reset password", html);
        Assert.Contains("oobCode=x&amp;lang=en", html);
        Assert.Contains("GymVia · Track your evolution.", html);

        var verifyHtml = AuthEmailTemplates.RenderHtml(AuthEmailKind.VerifyEmail, "https://gymvia.app/");
        Assert.Contains("Verify email", verifyHtml);
        Assert.Contains("Confirm your email address to finish setting up your GymVia account.", verifyHtml);
    }

    [Fact]
    public void RateLimiter_AppliesCooldownRollingWindowAndExpiry()
    {
        const long now = 2_000_000_000_000;

        var initial = AuthEmailRateLimiter.Evaluate(
            [],
            now,
            AuthEmailRateLimiter.EmailsPerWindow,
            AuthEmailRateLimiter.CooldownMs);
        Assert.True(initial.Allowed);

        var recorded = AuthEmailRateLimiter.Record(
            initial,
            now,
            AuthEmailRateLimiter.EmailsPerWindow,
            AuthEmailRateLimiter.CooldownMs);
        Assert.False(recorded.Allowed);
        Assert.Equal(now + 60_000, recorded.NextAllowedAtMs);

        var afterCooldown = AuthEmailRateLimiter.Evaluate(
            [now - 60_000],
            now,
            AuthEmailRateLimiter.EmailsPerWindow,
            AuthEmailRateLimiter.CooldownMs);
        Assert.True(afterCooldown.Allowed);

        var resetRecorded = AuthEmailRateLimiter.Record(
            initial,
            now,
            AuthEmailRateLimiter.EmailsPerWindow,
            AuthEmailRateLimiter.PasswordResetCooldownMs);
        Assert.False(resetRecorded.Allowed);
        Assert.Equal(now + 120_000, resetRecorded.NextAllowedAtMs);

        var resetMidCooldown = AuthEmailRateLimiter.Evaluate(
            [now - 60_000],
            now,
            AuthEmailRateLimiter.EmailsPerWindow,
            AuthEmailRateLimiter.PasswordResetCooldownMs);
        Assert.False(resetMidCooldown.Allowed);

        var resetAfterCooldown = AuthEmailRateLimiter.Evaluate(
            [now - 120_000],
            now,
            AuthEmailRateLimiter.EmailsPerWindow,
            AuthEmailRateLimiter.PasswordResetCooldownMs);
        Assert.True(resetAfterCooldown.Allowed);

        long[] fiveRequests =
        [
            now - (50 * 60_000),
            now - (40 * 60_000),
            now - (30 * 60_000),
            now - (20 * 60_000),
            now - (10 * 60_000)
        ];
        var windowBlocked = AuthEmailRateLimiter.Evaluate(
            fiveRequests,
            now,
            AuthEmailRateLimiter.EmailsPerWindow,
            AuthEmailRateLimiter.CooldownMs);
        Assert.False(windowBlocked.Allowed);
        Assert.Equal(fiveRequests[0] + (60 * 60_000), windowBlocked.NextAllowedAtMs);

        var expiredWindow = AuthEmailRateLimiter.Evaluate(
            [now - (60 * 60_000) - 1],
            now,
            AuthEmailRateLimiter.EmailsPerWindow,
            AuthEmailRateLimiter.CooldownMs);
        Assert.True(expiredWindow.Allowed);
        Assert.Empty(expiredWindow.RecentRequestMs);
    }

    [Fact]
    public async Task ResendAuthEmailSender_SendsExpectedPayloadAndHandlesErrors()
    {
        string? capturedAuth = null;
        string? capturedBody = null;
        var handler = new StubHttpMessageHandler(async request =>
        {
            capturedAuth = request.Headers.Authorization?.ToString();
            capturedBody = await request.Content!.ReadAsStringAsync();
            return new HttpResponseMessage(HttpStatusCode.OK)
            {
                Content = new StringContent("""{"id":"re_test_123"}""", Encoding.UTF8, "application/json")
            };
        });

        using var httpClient = new HttpClient(handler);
        var options = Options.Create(new AuthEmailOptions
        {
            ResendApiKey = "re_secret_test",
            From = "GymVia <noreply@gymvia.app>"
        });

        var sender = new ResendAuthEmailSender(httpClient, options);
        await sender.SendAsync(
            AuthEmailKind.VerifyEmail,
            "athlete@example.com",
            "https://gymvia.app/auth/action.html?mode=verifyEmail&oobCode=abc");

        Assert.Equal("Bearer re_secret_test", capturedAuth);
        Assert.NotNull(capturedBody);
        Assert.Contains("noreply@gymvia.app", capturedBody);
        Assert.Contains("athlete@example.com", capturedBody);
        Assert.Contains("Verify your GymVia email", capturedBody);

        var failingHandler = new StubHttpMessageHandler(_ => Task.FromResult(new HttpResponseMessage(HttpStatusCode.UnprocessableEntity)
        {
            Content = new StringContent("""{"name":"validation_error","message":"Bad sender"}""", Encoding.UTF8, "application/json")
        }));
        using var failingClient = new HttpClient(failingHandler);
        var failingSender = new ResendAuthEmailSender(failingClient, options);

        var ex = await Assert.ThrowsAsync<AuthEmailDeliveryException>(() =>
            failingSender.SendAsync(AuthEmailKind.ResetPassword, "athlete@example.com", "https://gymvia.app/auth/action.html?mode=resetPassword&oobCode=xyz"));
        Assert.Equal("validation_error", ex.Code);
    }

    [Fact]
    public async Task AppCheckVerifier_EnforcesHeaderWhenEnabled()
    {
        var verifier = new FirebaseAppCheckVerifier(
            Options.Create(new AuthEmailOptions { EnforceAppCheck = true, FirebaseProjectNumber = "671038346556" }),
            Options.Create(new FirebaseAuthOptions { ProjectId = "gymtracker-dd0d6", AllowDevelopmentTokens = true }),
            new StubHttpClientFactory(),
            TimeProvider.System);

        Assert.False((await verifier.VerifyAsync(null)).IsValid);
        Assert.False((await verifier.VerifyAsync("not-a-jwt")).IsValid);
        Assert.True((await verifier.VerifyAsync("dev-appcheck:local")).IsValid);
    }

    private sealed class StubHttpMessageHandler(Func<HttpRequestMessage, Task<HttpResponseMessage>> responder)
        : HttpMessageHandler
    {
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken) =>
            responder(request);
    }

    private sealed class StubHttpClientFactory : IHttpClientFactory
    {
        public HttpClient CreateClient(string name) => new();
    }
}

[Collection(PostgresApiCollection.Name)]
public sealed class AuthEmailEndpointsTests(PostgresApiFactory baseFactory)
{
    [Fact]
    public async Task VerificationEmail_EnforcesAuthVerifiedStateCooldownAndDispatchesRewrittenLink()
    {
        var adminStub = new FakeFirebaseAuthEmailAdminClient();
        var senderStub = new FakeAuthEmailSender();

        var unverifiedUid = $"verify-{Guid.NewGuid():N}";
        var verifiedUid = $"verified-{Guid.NewGuid():N}";
        var disabledUid = $"disabled-{Guid.NewGuid():N}";

        adminStub.UsersByUid[unverifiedUid] = new FirebaseAuthUserInfo(unverifiedUid, $"{unverifiedUid}@example.com", false, false);
        adminStub.UsersByUid[verifiedUid] = new FirebaseAuthUserInfo(verifiedUid, $"{verifiedUid}@example.com", true, false);
        adminStub.UsersByUid[disabledUid] = new FirebaseAuthUserInfo(disabledUid, $"{disabledUid}@example.com", false, true);

        using var factory = CreateFactory(adminStub, senderStub, enforceAppCheck: false);

        using var anonClient = factory.CreateClient();
        var unauthResponse = await anonClient.PostAsync("/api/auth/verification-email", null);
        Assert.Equal(HttpStatusCode.Unauthorized, unauthResponse.StatusCode);

        using var verifiedClient = CreateAuthClient(factory, verifiedUid);
        var alreadyVerifiedResponse = await verifiedClient.PostAsync("/api/auth/verification-email", null);
        Assert.Equal(HttpStatusCode.OK, alreadyVerifiedResponse.StatusCode);
        var alreadyVerifiedBody = await alreadyVerifiedResponse.Content.ReadFromJsonAsync<VerificationEmailResponse>();
        Assert.NotNull(alreadyVerifiedBody);
        Assert.False(alreadyVerifiedBody.Sent);
        Assert.True(alreadyVerifiedBody.AlreadyVerified);
        Assert.Empty(senderStub.Sent);

        using var disabledClient = CreateAuthClient(factory, disabledUid);
        var disabledResponse = await disabledClient.PostAsync("/api/auth/verification-email", null);
        Assert.Equal(HttpStatusCode.PreconditionFailed, disabledResponse.StatusCode);

        using var unverifiedClient = CreateAuthClient(factory, unverifiedUid);
        var firstSend = await unverifiedClient.PostAsync("/api/auth/verification-email", null);
        Assert.Equal(HttpStatusCode.OK, firstSend.StatusCode);
        var firstBody = await firstSend.Content.ReadFromJsonAsync<VerificationEmailResponse>();
        Assert.NotNull(firstBody);
        Assert.True(firstBody.Sent);
        Assert.False(firstBody.AlreadyVerified);

        var sent = Assert.Single(senderStub.Sent);
        Assert.Equal(AuthEmailKind.VerifyEmail, sent.Kind);
        Assert.Equal($"{unverifiedUid}@example.com", sent.Recipient);
        Assert.StartsWith("https://gymvia.app/auth/action.html?mode=verifyEmail&oobCode=", sent.ActionUrl);

        // Immediate repeat must be throttled by the 60-second cooldown.
        var throttledSend = await unverifiedClient.PostAsync("/api/auth/verification-email", null);
        Assert.Equal(HttpStatusCode.TooManyRequests, throttledSend.StatusCode);
        Assert.Single(senderStub.Sent);
    }

    [Fact]
    public async Task PasswordReset_ValidatesInputPreventsEnumerationAndEnforcesCooldown()
    {
        var adminStub = new FakeFirebaseAuthEmailAdminClient();
        var senderStub = new FakeAuthEmailSender();

        var knownEmail = $"reset-{Guid.NewGuid():N}@example.com";
        var unknownEmail = $"missing-{Guid.NewGuid():N}@example.com";
        var disabledEmail = $"disabled-{Guid.NewGuid():N}@example.com";

        adminStub.UsersByEmail[knownEmail] = new FirebaseAuthUserInfo("uid-known", knownEmail, true, false);
        adminStub.UsersByEmail[disabledEmail] = new FirebaseAuthUserInfo("uid-disabled", disabledEmail, true, true);

        using var factory = CreateFactory(adminStub, senderStub, enforceAppCheck: false);
        using var client = factory.CreateClient();

        // Reject invalid emails and unexpected payload properties.
        var badEmail = await client.PostAsJsonAsync("/api/auth/password-reset", new { email = "not-an-email" });
        Assert.Equal(HttpStatusCode.BadRequest, badEmail.StatusCode);

        var extraKey = await client.PostAsJsonAsync("/api/auth/password-reset", new { email = knownEmail, admin = true });
        Assert.Equal(HttpStatusCode.BadRequest, extraKey.StatusCode);

        // Known email receives a rewritten Resend password reset email.
        var knownFirst = await client.PostAsJsonAsync("/api/auth/password-reset", new { email = $"  {knownEmail.ToUpperInvariant()}  " });
        Assert.Equal(HttpStatusCode.OK, knownFirst.StatusCode);
        var knownBody = await knownFirst.Content.ReadFromJsonAsync<PasswordResetResponse>();
        Assert.NotNull(knownBody);
        Assert.True(knownBody.Accepted);
        Assert.Equal(
            knownBody.ServerNowMs + AuthEmailRateLimiter.PasswordResetCooldownMs,
            knownBody.NextAllowedAtMs);

        var sent = Assert.Single(senderStub.Sent);
        Assert.Equal(AuthEmailKind.ResetPassword, sent.Kind);
        Assert.Equal(knownEmail, sent.Recipient);
        Assert.StartsWith("https://gymvia.app/auth/action.html?mode=resetPassword&oobCode=", sent.ActionUrl);

        // Immediate repeat returns the same 200 shape without dispatching another email.
        var knownRepeat = await client.PostAsJsonAsync("/api/auth/password-reset", new { email = knownEmail });
        Assert.Equal(HttpStatusCode.OK, knownRepeat.StatusCode);
        Assert.Single(senderStub.Sent);

        // Unknown and disabled emails return the exact same 200 accepted shape without sending.
        var unknownResponse = await client.PostAsJsonAsync("/api/auth/password-reset", new { email = unknownEmail });
        Assert.Equal(HttpStatusCode.OK, unknownResponse.StatusCode);
        var unknownBody = await unknownResponse.Content.ReadFromJsonAsync<PasswordResetResponse>();
        Assert.NotNull(unknownBody);
        Assert.True(unknownBody.Accepted);
        Assert.Equal(
            unknownBody.ServerNowMs + AuthEmailRateLimiter.PasswordResetCooldownMs,
            unknownBody.NextAllowedAtMs);

        var disabledResponse = await client.PostAsJsonAsync("/api/auth/password-reset", new { email = disabledEmail });
        Assert.Equal(HttpStatusCode.OK, disabledResponse.StatusCode);
        Assert.Single(senderStub.Sent);
    }

    [Fact]
    public async Task AuthEmailEndpoints_RejectMissingAppCheckTokenWhenEnforced()
    {
        var adminStub = new FakeFirebaseAuthEmailAdminClient();
        var senderStub = new FakeAuthEmailSender();

        var uid = $"appcheck-{Guid.NewGuid():N}";
        var email = $"{uid}@example.com";
        adminStub.UsersByUid[uid] = new FirebaseAuthUserInfo(uid, email, false, false);
        adminStub.UsersByEmail[email] = new FirebaseAuthUserInfo(uid, email, false, false);

        using var factory = CreateFactory(adminStub, senderStub, enforceAppCheck: true);
        using var client = CreateAuthClient(factory, uid);

        var missingReset = await client.PostAsJsonAsync("/api/auth/password-reset", new { email });
        Assert.Equal(HttpStatusCode.Unauthorized, missingReset.StatusCode);

        var missingVerify = await client.PostAsync("/api/auth/verification-email", null);
        Assert.Equal(HttpStatusCode.Unauthorized, missingVerify.StatusCode);

        client.DefaultRequestHeaders.Add(FirebaseAppCheckVerifier.HeaderName, "dev-appcheck:test");
        var allowedVerify = await client.PostAsync("/api/auth/verification-email", null);
        Assert.Equal(HttpStatusCode.OK, allowedVerify.StatusCode);
        Assert.Single(senderStub.Sent);
    }

    private Microsoft.AspNetCore.Mvc.Testing.WebApplicationFactory<Program> CreateFactory(
        FakeFirebaseAuthEmailAdminClient adminStub,
        FakeAuthEmailSender senderStub,
        bool enforceAppCheck) =>
        baseFactory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureAppConfiguration((_, config) =>
            {
                config.AddInMemoryCollection(new Dictionary<string, string?>
                {
                    ["AuthEmail:PasswordResetHmacKey"] = "unit-test-hmac-secret-key",
                    ["AuthEmail:ResendApiKey"] = "re_unit_test_key",
                    ["AuthEmail:ActionPageUrl"] = "https://gymvia.app/auth/action.html",
                    ["AuthEmail:EnforceAppCheck"] = enforceAppCheck ? "true" : "false"
                });
            });
            builder.ConfigureServices(services =>
            {
                services.RemoveAll<IFirebaseAuthEmailAdminClient>();
                services.RemoveAll<IAuthEmailSender>();
                services.AddSingleton<IFirebaseAuthEmailAdminClient>(adminStub);
                services.AddSingleton<IAuthEmailSender>(senderStub);
            });
        });

    private static HttpClient CreateAuthClient(
        Microsoft.AspNetCore.Mvc.Testing.WebApplicationFactory<Program> factory,
        string uid)
    {
        var client = factory.CreateClient();
        var jwt = PostgresApiFactory.CreateFirebaseJwt(uid: uid, email: $"{uid}@example.com");
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", jwt);
        return client;
    }

    private sealed class FakeFirebaseAuthEmailAdminClient : IFirebaseAuthEmailAdminClient
    {
        public Dictionary<string, FirebaseAuthUserInfo> UsersByUid { get; } = new(StringComparer.Ordinal);
        public Dictionary<string, FirebaseAuthUserInfo> UsersByEmail { get; } = new(StringComparer.OrdinalIgnoreCase);

        public Task<FirebaseAuthUserInfo?> GetUserByUidAsync(string uid, CancellationToken cancellationToken = default) =>
            Task.FromResult(UsersByUid.GetValueOrDefault(uid));

        public Task<FirebaseAuthUserInfo?> GetUserByEmailAsync(string email, CancellationToken cancellationToken = default) =>
            Task.FromResult(UsersByEmail.GetValueOrDefault(email));

        public Task<string> GenerateEmailVerificationLinkAsync(string email, string continueUrl, CancellationToken cancellationToken = default) =>
            Task.FromResult($"https://gymtracker-dd0d6.firebaseapp.com/__/auth/action?mode=verifyEmail&oobCode=verify-code-123&continueUrl={Uri.EscapeDataString(continueUrl)}");

        public Task<string> GeneratePasswordResetLinkAsync(string email, string continueUrl, CancellationToken cancellationToken = default) =>
            Task.FromResult($"https://gymtracker-dd0d6.firebaseapp.com/__/auth/action?mode=resetPassword&oobCode=reset-code-456&continueUrl={Uri.EscapeDataString(continueUrl)}");
    }

    private sealed class FakeAuthEmailSender : IAuthEmailSender
    {
        public List<(AuthEmailKind Kind, string Recipient, string ActionUrl)> Sent { get; } = [];

        public Task SendAsync(AuthEmailKind kind, string recipientEmail, string actionUrl, CancellationToken cancellationToken = default)
        {
            Sent.Add((kind, recipientEmail, actionUrl));
            return Task.CompletedTask;
        }
    }
}
