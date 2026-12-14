using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Microsoft.Extensions.Options;

namespace GymTracker.Api.Auth;

public sealed record AppCheckVerificationResult(bool IsValid, string? ErrorMessage = null)
{
    public static AppCheckVerificationResult Valid() => new(true, null);
    public static AppCheckVerificationResult Invalid(string message) => new(false, message);
}

public interface IFirebaseAppCheckVerifier
{
    Task<AppCheckVerificationResult> VerifyAsync(string? rawToken, CancellationToken cancellationToken = default);
}

public sealed class FirebaseAppCheckVerifier(
    IOptions<AuthEmailOptions> authEmailOptions,
    IOptions<FirebaseAuthOptions> firebaseAuthOptions,
    IHttpClientFactory httpClientFactory,
    TimeProvider timeProvider) : IFirebaseAppCheckVerifier
{
    public const string HeaderName = "X-Firebase-AppCheck";
    private const string JwksEndpoint = "https://firebaseappcheck.googleapis.com/v1/jwks";
    private static readonly TimeSpan JwksCacheDuration = TimeSpan.FromHours(6);

    private readonly SemaphoreSlim _jwksLock = new(1, 1);
    private Dictionary<string, RSAParameters> _cachedKeys = new(StringComparer.Ordinal);
    private DateTimeOffset _jwksExpiresAtUtc = DateTimeOffset.MinValue;

    public async Task<AppCheckVerificationResult> VerifyAsync(
        string? rawToken,
        CancellationToken cancellationToken = default)
    {
        var emailOptions = authEmailOptions.Value;
        if (!emailOptions.EnforceAppCheck)
        {
            return AppCheckVerificationResult.Valid();
        }

        if (string.IsNullOrWhiteSpace(rawToken))
        {
            return AppCheckVerificationResult.Invalid("App Check token is missing.");
        }

        var token = rawToken.Trim();
        var authOptions = firebaseAuthOptions.Value;
        if (authOptions.AllowDevelopmentTokens && token.StartsWith("dev-appcheck:", StringComparison.Ordinal))
        {
            return AppCheckVerificationResult.Valid();
        }

        var parts = token.Split('.');
        if (parts.Length != 3 || parts.Any(string.IsNullOrWhiteSpace))
        {
            return AppCheckVerificationResult.Invalid("Malformed App Check token.");
        }

        try
        {
            using var headerDoc = JsonDocument.Parse(DecodeBase64Url(parts[0]));
            using var payloadDoc = JsonDocument.Parse(DecodeBase64Url(parts[1]));
            var header = headerDoc.RootElement;
            var payload = payloadDoc.RootElement;

            var alg = TryGetString(header, "alg");
            var kid = TryGetString(header, "kid");
            if (!string.Equals(alg, "RS256", StringComparison.Ordinal) || string.IsNullOrWhiteSpace(kid))
            {
                return AppCheckVerificationResult.Invalid("Unsupported App Check token header.");
            }

            if (!payload.TryGetProperty("exp", out var expElement) || !expElement.TryGetInt64(out var expSeconds))
            {
                return AppCheckVerificationResult.Invalid("App Check token is missing expiration.");
            }

            var now = timeProvider.GetUtcNow();
            if (DateTimeOffset.FromUnixTimeSeconds(expSeconds) <= now)
            {
                return AppCheckVerificationResult.Invalid("App Check token has expired.");
            }

            var iss = TryGetString(payload, "iss");
            if (string.IsNullOrWhiteSpace(iss) ||
                !iss.StartsWith("https://firebaseappcheck.googleapis.com/", StringComparison.Ordinal))
            {
                return AppCheckVerificationResult.Invalid("Invalid App Check token issuer.");
            }

            if (!string.IsNullOrWhiteSpace(emailOptions.FirebaseProjectNumber))
            {
                var expectedIssuer = $"https://firebaseappcheck.googleapis.com/{emailOptions.FirebaseProjectNumber.Trim()}";
                if (!string.Equals(iss, expectedIssuer, StringComparison.Ordinal))
                {
                    return AppCheckVerificationResult.Invalid("App Check token issuer does not match Firebase project.");
                }
            }

            if (!AudienceMatches(payload, emailOptions.FirebaseProjectNumber, authOptions.ProjectId))
            {
                return AppCheckVerificationResult.Invalid("App Check token audience does not match Firebase project.");
            }

            var key = await GetKeyAsync(kid, cancellationToken);
            if (key is null)
            {
                return AppCheckVerificationResult.Invalid("App Check signing key was not found.");
            }

            var signedBytes = Encoding.ASCII.GetBytes($"{parts[0]}.{parts[1]}");
            var signatureBytes = DecodeBase64Url(parts[2]);

            using var rsa = RSA.Create();
            rsa.ImportParameters(key.Value);
            var signatureValid = rsa.VerifyData(
                signedBytes,
                signatureBytes,
                HashAlgorithmName.SHA256,
                RSASignaturePadding.Pkcs1);

            return signatureValid
                ? AppCheckVerificationResult.Valid()
                : AppCheckVerificationResult.Invalid("App Check token signature is invalid.");
        }
        catch (Exception)
        {
            return AppCheckVerificationResult.Invalid("Invalid App Check token.");
        }
    }

    private async Task<RSAParameters?> GetKeyAsync(string kid, CancellationToken cancellationToken)
    {
        var now = timeProvider.GetUtcNow();
        if (_jwksExpiresAtUtc > now && _cachedKeys.TryGetValue(kid, out var cached))
        {
            return cached;
        }

        await _jwksLock.WaitAsync(cancellationToken);
        try
        {
            now = timeProvider.GetUtcNow();
            if (_jwksExpiresAtUtc > now && _cachedKeys.TryGetValue(kid, out cached))
            {
                return cached;
            }

            var client = httpClientFactory.CreateClient();
            using var response = await client.GetAsync(JwksEndpoint, cancellationToken);
            if (!response.IsSuccessStatusCode)
            {
                return _cachedKeys.TryGetValue(kid, out var fallback) ? fallback : null;
            }

            using var doc = JsonDocument.Parse(await response.Content.ReadAsStringAsync(cancellationToken));
            var refreshed = new Dictionary<string, RSAParameters>(StringComparer.Ordinal);
            if (doc.RootElement.TryGetProperty("keys", out var keys) && keys.ValueKind == JsonValueKind.Array)
            {
                foreach (var entry in keys.EnumerateArray())
                {
                    var keyId = TryGetString(entry, "kid");
                    var n = TryGetString(entry, "n");
                    var e = TryGetString(entry, "e");
                    if (!string.IsNullOrWhiteSpace(keyId) &&
                        !string.IsNullOrWhiteSpace(n) &&
                        !string.IsNullOrWhiteSpace(e))
                    {
                        refreshed[keyId] = new RSAParameters
                        {
                            Modulus = DecodeBase64Url(n),
                            Exponent = DecodeBase64Url(e)
                        };
                    }
                }
            }

            _cachedKeys = refreshed;
            _jwksExpiresAtUtc = now + JwksCacheDuration;
            return _cachedKeys.TryGetValue(kid, out var matched) ? matched : null;
        }
        finally
        {
            _jwksLock.Release();
        }
    }

    private static bool AudienceMatches(JsonElement payload, string? projectNumber, string? projectId)
    {
        var expected = new HashSet<string>(StringComparer.Ordinal);
        if (!string.IsNullOrWhiteSpace(projectNumber))
        {
            expected.Add($"projects/{projectNumber.Trim()}");
        }

        if (!string.IsNullOrWhiteSpace(projectId))
        {
            expected.Add($"projects/{projectId.Trim()}");
        }

        if (expected.Count == 0)
        {
            return true;
        }

        if (!payload.TryGetProperty("aud", out var audElement))
        {
            return false;
        }

        if (audElement.ValueKind == JsonValueKind.String)
        {
            var value = audElement.GetString();
            return !string.IsNullOrWhiteSpace(value) && expected.Contains(value);
        }

        if (audElement.ValueKind == JsonValueKind.Array)
        {
            foreach (var item in audElement.EnumerateArray())
            {
                if (item.ValueKind == JsonValueKind.String)
                {
                    var value = item.GetString();
                    if (!string.IsNullOrWhiteSpace(value) && expected.Contains(value))
                    {
                        return true;
                    }
                }
            }
        }

        return false;
    }

    private static string? TryGetString(JsonElement element, string propertyName) =>
        element.TryGetProperty(propertyName, out var prop) && prop.ValueKind == JsonValueKind.String
            ? prop.GetString()
            : null;

    private static byte[] DecodeBase64Url(string input)
    {
        var padded = input.Replace('-', '+').Replace('_', '/');
        switch (padded.Length % 4)
        {
            case 2:
                padded += "==";
                break;
            case 3:
                padded += "=";
                break;
        }

        return Convert.FromBase64String(padded);
    }
}
