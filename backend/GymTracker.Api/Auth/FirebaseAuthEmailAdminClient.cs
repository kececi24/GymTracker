using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using FirebaseAdmin;
using FirebaseAdmin.Auth;
using Google.Apis.Auth.OAuth2;
using Microsoft.Extensions.Options;

namespace GymTracker.Api.Auth;

public sealed record FirebaseAuthUserInfo(
    string Uid,
    string? Email,
    bool EmailVerified,
    bool Disabled);

public interface IFirebaseAuthEmailAdminClient
{
    Task<FirebaseAuthUserInfo?> GetUserByUidAsync(string uid, CancellationToken cancellationToken = default);
    Task<FirebaseAuthUserInfo?> GetUserByEmailAsync(string email, CancellationToken cancellationToken = default);
    Task<string> GenerateEmailVerificationLinkAsync(string email, string continueUrl, CancellationToken cancellationToken = default);
    Task<string> GeneratePasswordResetLinkAsync(string email, string continueUrl, CancellationToken cancellationToken = default);
}

public interface IAuthEmailSender
{
    Task SendAsync(AuthEmailKind kind, string recipientEmail, string actionUrl, CancellationToken cancellationToken = default);
}

/// <summary>
/// Wraps the official Firebase Admin SDK for .NET to look up users and mint
/// one-time email verification and password reset links without sending default
/// Firebase emails.
/// </summary>
public sealed class FirebaseAdminAuthEmailClient(
    IOptions<AuthEmailOptions> authEmailOptions,
    IConfiguration configuration) : IFirebaseAuthEmailAdminClient
{
    private const string FirebaseAppName = "gymvia-auth-email";
    private readonly Lock _initLock = new();
    private FirebaseAuth? _firebaseAuth;

    public async Task<FirebaseAuthUserInfo?> GetUserByUidAsync(
        string uid,
        CancellationToken cancellationToken = default)
    {
        try
        {
            var user = await GetFirebaseAuth().GetUserAsync(uid, cancellationToken);
            return new FirebaseAuthUserInfo(user.Uid, user.Email, user.EmailVerified, user.Disabled);
        }
        catch (FirebaseAuthException ex) when (ex.AuthErrorCode == AuthErrorCode.UserNotFound)
        {
            return null;
        }
    }

    public async Task<FirebaseAuthUserInfo?> GetUserByEmailAsync(
        string email,
        CancellationToken cancellationToken = default)
    {
        try
        {
            var user = await GetFirebaseAuth().GetUserByEmailAsync(email, cancellationToken);
            return new FirebaseAuthUserInfo(user.Uid, user.Email, user.EmailVerified, user.Disabled);
        }
        catch (FirebaseAuthException ex) when (ex.AuthErrorCode == AuthErrorCode.UserNotFound)
        {
            return null;
        }
    }

    public Task<string> GenerateEmailVerificationLinkAsync(
        string email,
        string continueUrl,
        CancellationToken cancellationToken = default) =>
        GetFirebaseAuth().GenerateEmailVerificationLinkAsync(
            email,
            new ActionCodeSettings { Url = continueUrl, HandleCodeInApp = false },
            cancellationToken);

    public Task<string> GeneratePasswordResetLinkAsync(
        string email,
        string continueUrl,
        CancellationToken cancellationToken = default) =>
        GetFirebaseAuth().GeneratePasswordResetLinkAsync(
            email,
            new ActionCodeSettings { Url = continueUrl, HandleCodeInApp = false },
            cancellationToken);

    private FirebaseAuth GetFirebaseAuth()
    {
        if (_firebaseAuth is not null)
        {
            return _firebaseAuth;
        }

        lock (_initLock)
        {
            if (_firebaseAuth is not null)
            {
                return _firebaseAuth;
            }

            var existing = FirebaseApp.GetInstance(FirebaseAppName);
            if (existing is null)
            {
                GoogleCredential credential;
                try
                {
                    var serviceAccountJson = ResolveServiceAccountJson();
                    credential = !string.IsNullOrWhiteSpace(serviceAccountJson)
                        ? CredentialFactory.FromJson<ServiceAccountCredential>(serviceAccountJson).ToGoogleCredential()
                        : GoogleCredential.GetApplicationDefault();
                }
                catch (Exception error)
                {
                    throw new AuthEmailDeliveryException(
                        "missing_firebase_credentials",
                        $"Firebase Admin credentials are not configured: {error.Message}");
                }

                existing = FirebaseApp.Create(
                    new AppOptions { Credential = credential },
                    FirebaseAppName);
            }

            _firebaseAuth = FirebaseAuth.GetAuth(existing);
            return _firebaseAuth;
        }
    }

    private string? ResolveServiceAccountJson()
    {
        var configured = authEmailOptions.Value.FirebaseServiceAccountJson;
        if (!string.IsNullOrWhiteSpace(configured))
        {
            return configured;
        }

        var fallback = configuration["Fcm:ServiceAccountJson"];
        return string.IsNullOrWhiteSpace(fallback) ? null : fallback;
    }
}

/// <summary>
/// Sends branded GymVia auth emails through the Resend REST API.
/// </summary>
public sealed class ResendAuthEmailSender(
    HttpClient httpClient,
    IOptions<AuthEmailOptions> authEmailOptions) : IAuthEmailSender
{
    public async Task SendAsync(
        AuthEmailKind kind,
        string recipientEmail,
        string actionUrl,
        CancellationToken cancellationToken = default)
    {
        var options = authEmailOptions.Value;
        var apiKey = options.ResendApiKey?.Trim();
        if (string.IsNullOrWhiteSpace(apiKey))
        {
            throw new AuthEmailDeliveryException("missing_resend_api_key", "Resend API key is not configured.");
        }

        var baseUrl = string.IsNullOrWhiteSpace(options.ResendApiBaseUrl)
            ? AuthEmailOptions.DefaultResendApiBaseUrl
            : options.ResendApiBaseUrl.TrimEnd('/');
        var from = string.IsNullOrWhiteSpace(options.From)
            ? AuthEmailOptions.DefaultFrom
            : options.From.Trim();

        using var request = new HttpRequestMessage(HttpMethod.Post, $"{baseUrl}/emails");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", apiKey);
        request.Content = JsonContent.Create(new
        {
            from,
            to = new[] { recipientEmail },
            subject = AuthEmailTemplates.RenderSubject(kind),
            html = AuthEmailTemplates.RenderHtml(kind, actionUrl),
            text = AuthEmailTemplates.RenderText(kind, actionUrl)
        });

        using var response = await httpClient.SendAsync(request, cancellationToken);
        var body = await response.Content.ReadAsStringAsync(cancellationToken);

        if (!response.IsSuccessStatusCode)
        {
            var errorName = TryExtractResendErrorName(body) ?? $"http_{(int)response.StatusCode}";
            throw new AuthEmailDeliveryException(errorName);
        }

        if (!HasResendEmailId(body))
        {
            throw new AuthEmailDeliveryException("missing_email_id");
        }
    }

    private static bool HasResendEmailId(string body)
    {
        if (string.IsNullOrWhiteSpace(body))
        {
            return false;
        }

        try
        {
            using var doc = JsonDocument.Parse(body);
            return doc.RootElement.TryGetProperty("id", out var idElement) &&
                   idElement.ValueKind == JsonValueKind.String &&
                   !string.IsNullOrWhiteSpace(idElement.GetString());
        }
        catch (JsonException)
        {
            return false;
        }
    }

    private static string? TryExtractResendErrorName(string body)
    {
        if (string.IsNullOrWhiteSpace(body))
        {
            return null;
        }

        try
        {
            using var doc = JsonDocument.Parse(body);
            if (doc.RootElement.TryGetProperty("name", out var nameElement) &&
                nameElement.ValueKind == JsonValueKind.String)
            {
                return nameElement.GetString();
            }
        }
        catch (JsonException)
        {
            // Ignore malformed error body.
        }

        return null;
    }
}
