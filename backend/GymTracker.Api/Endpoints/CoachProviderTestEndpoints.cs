using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using GymTracker.Api.Ai;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.Extensions.Options;

namespace GymTracker.Api.Endpoints;

public static partial class CoachEndpoints
{
    private static async Task<IResult> TestProviderAsync(
        CoachProviderTestRequest input, HttpContext context, ClaimsPrincipal principal,
        IOptions<AiProviderOptions> options, AiProviderSelector selector, GymTrackerDbContext db,
        TimeProvider clock, CancellationToken token)
    {
        var settings = options.Value.DeveloperTest;
        if (!settings.Enabled || string.IsNullOrWhiteSpace(settings.Credential))
            return Results.NotFound();

        var received = context.Request.Headers["X-Coach-Test-Credential"];
        if (received.Count != 1 || received[0] is not { Length: > 0 and <= 512 } credential ||
            !CryptographicOperations.FixedTimeEquals(Encoding.UTF8.GetBytes(settings.Credential),
                Encoding.UTF8.GetBytes(credential)))
            return Results.Forbid();

        if (AiProviderSelector.Parse(input.Provider) is not AiBackend backend)
            return InvalidTestInput("Choose gemini or openai as the provider.");

        var purpose = CoachPurposes.Normalize(input.Purpose);
        if (!CoachPurposes.IsActive(purpose))
            return InvalidTestInput("Choose an active coach purpose.");

        var text = input.Text?.Trim() ?? string.Empty;
        var instruction = input.InstructionOverride?.Trim();
        var image = CoachImage.Parse(input.ImageData);
        if (image.Error is not null)
            return InvalidTestInput(image.Error, image.FailureReason);
        if (text.Length == 0 || input.Text!.Length > 1000 || input.InstructionOverride?.Length > 500)
            return InvalidTestInput("Provide a message of up to 1000 characters and an optional instruction of up to 500 characters.",
                text.Length == 0 ? AiFailureReason.SchemaValidationFailed : AiFailureReason.InputTooLarge);

        var uid = principal.GetFirebaseUid()!;
        var status = await ReadPermissionAsync(uid, purpose!, db, token);
        var hasPermission = status == CoachPermissionStatuses.Granted;
        var adapter = selector.Resolve(backend);
        var metadata = adapter.GetMetadata();
        if (input.RequireDataAccess && !hasPermission)
        {
            return Results.Json(new CoachProviderTestResult(metadata.Provider, metadata.ModelId, purpose!,
                0, false, AiFailureReason.MissingPermission.ToString(),
                "Access to your workout history and goals is off for this coach area.", null, true, true),
                statusCode: StatusCodes.Status403Forbidden);
        }

        var preview = new CoachConversation { OwnerUid = uid, Purpose = purpose! };
        var result = await GenerateReplyAsync(preview, uid, hasPermission, text, image, adapter, db, clock,
            string.IsNullOrEmpty(instruction) ? null : instruction, token);
        // Domain errors may contain provider-generated values.
        var error = result.FailureReason == AiFailureReason.SchemaValidationFailed
            ? "The request or output did not pass validation."
            : result.ErrorMessage;
        var response = new CoachProviderTestResult(result.Provider, result.ModelId, purpose!, result.LatencyMs,
            result.IsSuccess, result.FailureReason.ToString(), error, result.Proposal,
            result.ManualFallbackAvailable, !hasPermission);
        return Results.Json(response,
            statusCode: result.IsSuccess ? StatusCodes.Status200OK : AiAdapterEndpoints.GetAiFailureStatus(result.FailureReason));
    }

    private static IResult InvalidTestInput(string error, AiFailureReason reason = AiFailureReason.SchemaValidationFailed) =>
        Results.BadRequest(new { error, failureReason = reason.ToString(), manualFallbackAvailable = true });
}

public sealed record CoachProviderTestRequest(
    string? Provider, string? Purpose, string? Text, string? InstructionOverride = null,
    string? ImageData = null, bool RequireDataAccess = false);

public sealed record CoachProviderTestResult(
    string Provider, string ModelId, string Purpose, long LatencyMs, bool Success,
    string FailureReason, string? Error, CoachReply? Answer, bool ManualFallbackAvailable, bool LimitedContext);

internal sealed record CoachImage(byte[]? Bytes, string? MimeType, string? Error = null,
    AiFailureReason FailureReason = AiFailureReason.None)
{
    internal static CoachImage Parse(string? data)
    {
        if (data is null) return new(null, null);
        const string sizeError = "Image must be 1 MB or smaller.";
        if (data.Length > 1_400_000) return new(null, null, sizeError, AiFailureReason.InputTooLarge);
        byte[] bytes;
        try { bytes = Convert.FromBase64String(data); }
        catch (FormatException)
        {
            return new(null, null, "Invalid image data.", AiFailureReason.SchemaValidationFailed);
        }

        if (bytes.Length is 0 or > 1_000_000) return new(null, null, sizeError, AiFailureReason.InputTooLarge);
        if (bytes.AsSpan().StartsWith(new byte[] { 0xFF, 0xD8, 0xFF })) return new(bytes, "image/jpeg");
        if (bytes.AsSpan().StartsWith(new byte[] { 0x89, 0x50, 0x4E, 0x47 })) return new(bytes, "image/png");
        return new(null, null, "Only JPEG and PNG images are supported.", AiFailureReason.SchemaValidationFailed);
    }
}
