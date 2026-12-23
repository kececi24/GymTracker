using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using GymTracker.Api.Data;
using Microsoft.Extensions.Options;

namespace GymTracker.Api.AccountDeletion;

public sealed class AccountDeletionAuditHasher(IOptions<AccountDeletionOptions> optionsAccessor)
{
    public const string GenesisHash = "GENESIS";

    public string HashUid(string uid)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(uid);
        return ComputeHmacHex($"uid:{uid.Trim()}");
    }

    public string? HashEmail(string? email)
    {
        if (string.IsNullOrWhiteSpace(email))
        {
            return null;
        }

        return ComputeHmacHex($"email:{email.Trim().ToLowerInvariant()}");
    }

    public string ComputeRecordHash(string prevRecordHash, AccountDeletionAuditLog record)
    {
        var canonical = string.Join(
            '|',
            prevRecordHash,
            record.DeletionId.ToString("D"),
            record.SequenceNumber.ToString(CultureInfo.InvariantCulture),
            record.SubjectUidHash,
            record.EmailHash ?? string.Empty,
            record.AuthProvider,
            record.RequestChannel,
            record.ActorType,
            record.LegalBasis,
            record.PolicyVersion,
            FormatTimestamp(record.ReauthenticatedAtUtc),
            FormatTimestamp(record.RequestedAtUtc),
            FormatTimestamp(record.DbErasedAtUtc),
            FormatTimestamp(record.FirebaseDeletedAtUtc),
            FormatTimestamp(record.CompletedAtUtc),
            record.Status,
            record.FailureCode ?? string.Empty,
            CanonicalizeManifestJson(record.ErasureManifestJson),
            FormatTimestamp(record.RetentionExpiresAtUtc));

        var digest = SHA256.HashData(Encoding.UTF8.GetBytes(canonical));
        return Convert.ToHexStringLower(digest);
    }

    public static DateTimeOffset TruncateToMilliseconds(DateTimeOffset value) =>
        DateTimeOffset.FromUnixTimeMilliseconds(value.ToUniversalTime().ToUnixTimeMilliseconds());

    private static string CanonicalizeManifestJson(string json)
    {
        if (string.IsNullOrWhiteSpace(json))
        {
            return string.Empty;
        }

        try
        {
            var entries = JsonSerializer.Deserialize<Dictionary<string, int>>(json);
            if (entries is null || entries.Count == 0)
            {
                return string.Empty;
            }

            return string.Join(
                ',',
                entries
                    .OrderBy(kv => kv.Key, StringComparer.Ordinal)
                    .Select(kv => $"{kv.Key}={kv.Value.ToString(CultureInfo.InvariantCulture)}"));
        }
        catch (JsonException)
        {
            return json.Trim();
        }
    }

    private string ComputeHmacHex(string value)
    {
        var configuredKey = optionsAccessor.Value.AuditHmacKey?.Trim();
        var effectiveKey = string.IsNullOrWhiteSpace(configuredKey)
            ? AccountDeletionOptions.DefaultDevelopmentHmacKey
            : configuredKey;

        using var hmac = new HMACSHA256(Encoding.UTF8.GetBytes(effectiveKey));
        var hash = hmac.ComputeHash(Encoding.UTF8.GetBytes(value));
        return Convert.ToHexStringLower(hash);
    }

    private static string FormatTimestamp(DateTimeOffset? value) =>
        value?.ToUniversalTime().ToUnixTimeMilliseconds().ToString(CultureInfo.InvariantCulture) ?? string.Empty;
}
