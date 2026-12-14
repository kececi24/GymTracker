using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using GymTracker.Api.AccountDeletion;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace GymTracker.Api.Endpoints;

public static class AccountDeletionEndpoints
{
    public const string ComplianceApiKeyHeader = "X-Compliance-Api-Key";

    public static IEndpointRouteBuilder MapAccountDeletionEndpoints(this IEndpointRouteBuilder app)
    {
        var userGroup = app.MapGroup("/api")
            .RequireAuthorization();

        userGroup.MapDelete("/users/{uid}", DeleteAccountAsync)
            .WithName("DeleteUserAccount")
            .WithSummary("Permanently delete the authenticated user's account, all personal data, Firebase Auth credentials, and record a zero-PII legal deletion audit log");

        var adminGroup = app.MapGroup("/api/admin/account-deletions")
            .AllowAnonymous()
            .AddEndpointFilter(RequireComplianceApiKeyAsync);

        adminGroup.MapGet(string.Empty, ListDeletionLogsAsync)
            .WithName("ListAccountDeletionAuditLogs")
            .WithSummary("List zero-PII legal account deletion audit records (compliance API key required)");

        adminGroup.MapGet("/{deletionId:guid}", GetDeletionLogByIdAsync)
            .WithName("GetAccountDeletionAuditLog")
            .WithSummary("Get a single legal account deletion audit record by receipt ID (compliance API key required)");

        adminGroup.MapPost("/verify", VerifyDeletionAsync)
            .WithName("VerifyAccountDeletion")
            .WithSummary("Verify whether a given email or Firebase UID was erased using in-memory HMAC lookup without logging PII (compliance API key required)");

        adminGroup.MapGet("/integrity-check", CheckAuditChainIntegrityAsync)
            .WithName("CheckAccountDeletionAuditIntegrity")
            .WithSummary("Verify SHA-256 hash-chain integrity across finalized legal account deletion audit logs (compliance API key required)");

        return app;
    }

    private static async Task<IResult> DeleteAccountAsync(
        string uid,
        ClaimsPrincipal principal,
        AccountDeletionService deletionService,
        CancellationToken cancellationToken)
    {
        if (!principal.IsOwner(uid))
        {
            return TypedResults.Json(
                new ApiErrorResponse("You do not have permission to delete another user's account."),
                statusCode: StatusCodes.Status403Forbidden);
        }

        var outcome = await deletionService.DeleteSelfAsync(
            principal,
            uid,
            requestChannel: "mobile_in_app",
            cancellationToken);

        if (outcome.ReauthenticationRequired)
        {
            return TypedResults.Json(
                new AccountDeletionErrorResponse(
                    outcome.ErrorMessage ?? "Recent re-authentication is required.",
                    outcome.ErrorCode ?? "reauthentication_required"),
                statusCode: StatusCodes.Status403Forbidden);
        }

        if (!outcome.Succeeded || outcome.Receipt is null)
        {
            return TypedResults.Json(
                new AccountDeletionErrorResponse(
                    outcome.ErrorMessage ?? "Account deletion failed.",
                    outcome.ErrorCode ?? "account_deletion_failed"),
                statusCode: StatusCodes.Status500InternalServerError);
        }

        return TypedResults.Ok(outcome.Receipt);
    }

    private static async ValueTask<object?> RequireComplianceApiKeyAsync(
        EndpointFilterInvocationContext context,
        EndpointFilterDelegate next)
    {
        var options = context.HttpContext.RequestServices
            .GetRequiredService<IOptions<AccountDeletionOptions>>()
            .Value;
        var configuredKey = options.ComplianceApiKey?.Trim();
        if (string.IsNullOrWhiteSpace(configuredKey))
        {
            return TypedResults.NotFound(new ApiErrorResponse("Compliance audit endpoint is not enabled."));
        }

        if (!context.HttpContext.Request.Headers.TryGetValue(ComplianceApiKeyHeader, out var providedValues))
        {
            return TypedResults.Json(
                new ApiErrorResponse("Compliance API key is required."),
                statusCode: StatusCodes.Status401Unauthorized);
        }

        var providedKey = providedValues.ToString().Trim();
        var configuredBytes = Encoding.UTF8.GetBytes(configuredKey);
        var providedBytes = Encoding.UTF8.GetBytes(providedKey);
        if (configuredBytes.Length != providedBytes.Length ||
            !CryptographicOperations.FixedTimeEquals(configuredBytes, providedBytes))
        {
            return TypedResults.Json(
                new ApiErrorResponse("Invalid compliance API key."),
                statusCode: StatusCodes.Status403Forbidden);
        }

        return await next(context);
    }

    private static async Task<Ok<AccountDeletionAuditListResponse>> ListDeletionLogsAsync(
        GymTrackerDbContext db,
        string? status = null,
        DateTimeOffset? fromUtc = null,
        DateTimeOffset? toUtc = null,
        int limit = 50,
        CancellationToken cancellationToken = default)
    {
        var boundedLimit = Math.Clamp(limit, 1, 200);
        var query = db.AccountDeletionAuditLogs.AsNoTracking();

        if (!string.IsNullOrWhiteSpace(status))
        {
            var normalizedStatus = status.Trim().ToLowerInvariant();
            query = query.Where(x => x.Status == normalizedStatus);
        }

        if (fromUtc is not null)
        {
            query = query.Where(x => x.RequestedAtUtc >= fromUtc.Value);
        }

        if (toUtc is not null)
        {
            query = query.Where(x => x.RequestedAtUtc <= toUtc.Value);
        }

        var totalCount = await query.CountAsync(cancellationToken);
        var rows = await query
            .OrderByDescending(x => x.SequenceNumber)
            .Take(boundedLimit)
            .ToListAsync(cancellationToken);

        return TypedResults.Ok(new AccountDeletionAuditListResponse(
            TotalCount: totalCount,
            Items: rows.Select(ToDto).ToArray()));
    }

    private static async Task<Results<Ok<AccountDeletionAuditRecordResponse>, NotFound<ApiErrorResponse>>> GetDeletionLogByIdAsync(
        Guid deletionId,
        GymTrackerDbContext db,
        CancellationToken cancellationToken)
    {
        var row = await db.AccountDeletionAuditLogs
            .AsNoTracking()
            .SingleOrDefaultAsync(x => x.DeletionId == deletionId, cancellationToken);

        if (row is null)
        {
            return TypedResults.NotFound(new ApiErrorResponse("Deletion audit record was not found."));
        }

        return TypedResults.Ok(ToDto(row));
    }

    private static async Task<Results<Ok<AccountDeletionVerificationResponse>, BadRequest<ApiErrorResponse>>> VerifyDeletionAsync(
        VerifyAccountDeletionRequest request,
        GymTrackerDbContext db,
        AccountDeletionAuditHasher hasher,
        CancellationToken cancellationToken)
    {
        var hasUid = !string.IsNullOrWhiteSpace(request.Uid);
        var hasEmail = !string.IsNullOrWhiteSpace(request.Email);
        if (!hasUid && !hasEmail)
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Provide either 'uid' or 'email' to verify deletion."));
        }

        var uidHash = hasUid ? hasher.HashUid(request.Uid!) : null;
        var emailHash = hasEmail ? hasher.HashEmail(request.Email!) : null;

        var query = db.AccountDeletionAuditLogs.AsNoTracking();
        if (uidHash is not null && emailHash is not null)
        {
            query = query.Where(x => x.SubjectUidHash == uidHash || x.EmailHash == emailHash);
        }
        else if (uidHash is not null)
        {
            query = query.Where(x => x.SubjectUidHash == uidHash);
        }
        else
        {
            query = query.Where(x => x.EmailHash == emailHash);
        }

        var matches = await query
            .OrderByDescending(x => x.SequenceNumber)
            .Take(25)
            .ToListAsync(cancellationToken);

        return TypedResults.Ok(new AccountDeletionVerificationResponse(
            Deleted: matches.Count > 0,
            MatchCount: matches.Count,
            Records: matches.Select(ToDto).ToArray()));
    }

    private static async Task<Ok<AccountDeletionIntegrityResponse>> CheckAuditChainIntegrityAsync(
        GymTrackerDbContext db,
        AccountDeletionAuditHasher hasher,
        CancellationToken cancellationToken)
    {
        var finalized = await db.AccountDeletionAuditLogs
            .AsNoTracking()
            .Where(x => x.RecordHash != "")
            .OrderBy(x => x.SequenceNumber)
            .ToListAsync(cancellationToken);

        var expectedPrev = AccountDeletionAuditHasher.GenesisHash;
        Guid? brokenAt = null;

        foreach (var record in finalized)
        {
            var recomputed = hasher.ComputeRecordHash(expectedPrev, record);
            if (!string.Equals(record.PrevRecordHash, expectedPrev, StringComparison.Ordinal) ||
                !string.Equals(record.RecordHash, recomputed, StringComparison.Ordinal))
            {
                brokenAt = record.DeletionId;
                break;
            }

            expectedPrev = record.RecordHash;
        }

        return TypedResults.Ok(new AccountDeletionIntegrityResponse(
            Valid: brokenAt is null,
            CheckedRecordCount: finalized.Count,
            BrokenAtDeletionId: brokenAt));
    }

    private static AccountDeletionAuditRecordResponse ToDto(AccountDeletionAuditLog row)
    {
        Dictionary<string, int> manifest;
        try
        {
            manifest = JsonSerializer.Deserialize<Dictionary<string, int>>(row.ErasureManifestJson)
                       ?? new Dictionary<string, int>();
        }
        catch (JsonException)
        {
            manifest = new Dictionary<string, int>();
        }

        return new AccountDeletionAuditRecordResponse(
            DeletionId: row.DeletionId,
            SequenceNumber: row.SequenceNumber,
            SubjectUidHash: row.SubjectUidHash,
            EmailHash: row.EmailHash,
            AuthProvider: row.AuthProvider,
            RequestChannel: row.RequestChannel,
            ActorType: row.ActorType,
            LegalBasis: row.LegalBasis,
            PolicyVersion: row.PolicyVersion,
            ReauthenticatedAtUtc: row.ReauthenticatedAtUtc,
            RequestedAtUtc: row.RequestedAtUtc,
            DbErasedAtUtc: row.DbErasedAtUtc,
            FirebaseDeletedAtUtc: row.FirebaseDeletedAtUtc,
            CompletedAtUtc: row.CompletedAtUtc,
            Status: row.Status,
            FailureCode: row.FailureCode,
            ErasureManifest: manifest,
            RetentionExpiresAtUtc: row.RetentionExpiresAtUtc,
            PrevRecordHash: row.PrevRecordHash,
            RecordHash: row.RecordHash);
    }
}

public sealed record AccountDeletionErrorResponse(string Error, string Code);

public sealed record VerifyAccountDeletionRequest(string? Uid, string? Email);

public sealed record AccountDeletionAuditListResponse(
    int TotalCount,
    IReadOnlyList<AccountDeletionAuditRecordResponse> Items);

public sealed record AccountDeletionVerificationResponse(
    bool Deleted,
    int MatchCount,
    IReadOnlyList<AccountDeletionAuditRecordResponse> Records);

public sealed record AccountDeletionIntegrityResponse(
    bool Valid,
    int CheckedRecordCount,
    Guid? BrokenAtDeletionId);

public sealed record AccountDeletionAuditRecordResponse(
    Guid DeletionId,
    long SequenceNumber,
    string SubjectUidHash,
    string? EmailHash,
    string AuthProvider,
    string RequestChannel,
    string ActorType,
    string LegalBasis,
    string PolicyVersion,
    DateTimeOffset? ReauthenticatedAtUtc,
    DateTimeOffset RequestedAtUtc,
    DateTimeOffset? DbErasedAtUtc,
    DateTimeOffset? FirebaseDeletedAtUtc,
    DateTimeOffset? CompletedAtUtc,
    string Status,
    string? FailureCode,
    IReadOnlyDictionary<string, int> ErasureManifest,
    DateTimeOffset RetentionExpiresAtUtc,
    string PrevRecordHash,
    string RecordHash);
