namespace GymTracker.Api.AccountDeletion;

public sealed class AccountDeletionOptions
{
    public const string SectionName = "AccountDeletion";
    internal const string DefaultDevelopmentHmacKey = "gymtracker-dev-account-deletion-audit-hmac-key-not-for-production";

    /// <summary>
    /// Server-side HMAC pepper used to compute non-PII subject_uid_hash and email_hash
    /// values in account_deletion_audit_logs and deleted_account_tombstones.
    /// Must be a unique high-entropy secret in production.
    /// </summary>
    public string AuditHmacKey { get; set; } = string.Empty;

    /// <summary>
    /// Retention period for zero-PII legal deletion audit logs.
    /// Defaults to 1096 days (3 years) to satisfy KVKK Art. 7/3 (3 years) and CCPA (24 months).
    /// </summary>
    public int RetentionDays { get; set; } = 1096;

    /// <summary>
    /// How long a deleted account tombstone blocks replayed tokens.
    /// Defaults to 120 minutes (exceeds Firebase ID token 60-minute lifetime).
    /// </summary>
    public int TombstoneTtlMinutes { get; set; } = 120;

    /// <summary>
    /// Maximum age in seconds of the JWT auth_time claim allowed for self-service account deletion.
    /// Defaults to 300 seconds (5 minutes).
    /// </summary>
    public int ReauthMaxAgeSeconds { get; set; } = 300;

    /// <summary>
    /// Enforces recent re-authentication (auth_time) on DELETE /api/users/{uid}.
    /// </summary>
    public bool EnforceRecentReauth { get; set; } = true;

    /// <summary>
    /// Allows local/CI development runs without Firebase Admin credentials to complete
    /// DB erasure without calling Google Firebase Auth. Must be false in production.
    /// </summary>
    public bool AllowLocalStubFirebaseDeletion { get; set; } = true;

    /// <summary>
    /// Active privacy policy / erasure procedure version stamped on each legal audit record.
    /// </summary>
    public string PolicyVersion { get; set; } = "2026-12";

    /// <summary>
    /// External live privacy policy / web deletion URL (configured once live URL is supplied).
    /// </summary>
    public string PrivacyPolicyUrl { get; set; } = string.Empty;

    /// <summary>
    /// Secret API key required in the X-Compliance-Api-Key header to access
    /// /api/admin/account-deletions/* developer/compliance endpoints.
    /// When empty, those endpoints are disabled and return 404.
    /// </summary>
    public string ComplianceApiKey { get; set; } = string.Empty;
}
