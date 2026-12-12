using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using GymTracker.Api.Auth;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.Extensions.Options;

namespace GymTracker.Api.Endpoints;

public static partial class AuthEmailEndpoints
{
    private const int MaxEmailLength = 320;

    [GeneratedRegex(@"^[^\s@]+@[^\s@]+\.[^\s@]+$", RegexOptions.CultureInvariant)]
    private static partial Regex EmailFormatRegex();

    public static IEndpointRouteBuilder MapAuthEmailEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/auth");

        group.MapPost("/verification-email", SendVerificationEmailAsync)
            .RequireAuthorization()
            .WithName("SendVerificationEmail")
            .WithSummary("Generate a Firebase email verification link and deliver it via Resend");

        group.MapPost("/password-reset", RequestPasswordResetAsync)
            .AllowAnonymous()
            .WithName("RequestPasswordReset")
            .WithSummary("Rate-limited, anti-enumeration password reset email dispatch via Resend");

        return app;
    }

    private static async Task<IResult> SendVerificationEmailAsync(
        HttpContext httpContext,
        ClaimsPrincipal principal,
        IFirebaseAppCheckVerifier appCheckVerifier,
        IFirebaseAuthEmailAdminClient firebaseAdmin,
        IAuthEmailSender emailSender,
        AuthEmailRateLimitStore rateLimitStore,
        IOptions<AuthEmailOptions> optionsAccessor,
        TimeProvider timeProvider,
        ILoggerFactory loggerFactory,
        CancellationToken cancellationToken)
    {
        var appCheckToken = httpContext.Request.Headers[FirebaseAppCheckVerifier.HeaderName].ToString();
        var appCheck = await appCheckVerifier.VerifyAsync(appCheckToken, cancellationToken);
        if (!appCheck.IsValid)
        {
            return TypedResults.Json(
                new ApiErrorResponse(appCheck.ErrorMessage ?? "Invalid App Check token."),
                statusCode: StatusCodes.Status401Unauthorized);
        }

        var uid = principal.GetFirebaseUid();
        if (string.IsNullOrWhiteSpace(uid))
        {
            return TypedResults.Json(
                new ApiErrorResponse("Sign in first."),
                statusCode: StatusCodes.Status401Unauthorized);
        }

        FirebaseAuthUserInfo? user;
        try
        {
            user = await firebaseAdmin.GetUserByUidAsync(uid, cancellationToken);
        }
        catch (Exception error)
        {
            loggerFactory.CreateLogger("AuthEmailEndpoints").LogError(
                "Verification user lookup failed with error_code={ErrorCode}",
                AuthEmailTemplates.ExtractErrorCode(error));
            return TypedResults.Json(
                new ApiErrorResponse("Verification email could not be sent."),
                statusCode: StatusCodes.Status503ServiceUnavailable);
        }

        if (user is null || string.IsNullOrWhiteSpace(user.Email) || user.Disabled)
        {
            return TypedResults.Json(
                new ApiErrorResponse("Email verification is unavailable."),
                statusCode: StatusCodes.Status412PreconditionFailed);
        }

        if (user.EmailVerified)
        {
            return TypedResults.Ok(new VerificationEmailResponse(Sent: false, AlreadyVerified: true));
        }

        var nowMs = timeProvider.GetUtcNow().ToUnixTimeMilliseconds();
        var allowed = await rateLimitStore.TryReserveVerificationAsync(user.Uid, nowMs, cancellationToken);
        if (!allowed)
        {
            return TypedResults.Json(
                new ApiErrorResponse("Wait before requesting another email."),
                statusCode: StatusCodes.Status429TooManyRequests);
        }

        var options = optionsAccessor.Value;
        var actionPageUrl = string.IsNullOrWhiteSpace(options.ActionPageUrl)
            ? AuthEmailOptions.DefaultActionPageUrl
            : options.ActionPageUrl.Trim();

        try
        {
            var generatedLink = await firebaseAdmin.GenerateEmailVerificationLinkAsync(
                user.Email,
                actionPageUrl,
                cancellationToken);
            var directUrl = AuthEmailTemplates.DirectActionUrl(
                generatedLink,
                AuthEmailKind.VerifyEmail,
                actionPageUrl);
            await emailSender.SendAsync(AuthEmailKind.VerifyEmail, user.Email, directUrl, cancellationToken);
            return TypedResults.Ok(new VerificationEmailResponse(Sent: true, AlreadyVerified: false));
        }
        catch (Exception error)
        {
            loggerFactory.CreateLogger("AuthEmailEndpoints").LogError(
                "Verification email dispatch failed with error_code={ErrorCode}",
                AuthEmailTemplates.ExtractErrorCode(error));
            return TypedResults.Json(
                new ApiErrorResponse("Verification email could not be sent."),
                statusCode: StatusCodes.Status503ServiceUnavailable);
        }
    }

    private static async Task<IResult> RequestPasswordResetAsync(
        HttpContext httpContext,
        IFirebaseAppCheckVerifier appCheckVerifier,
        IFirebaseAuthEmailAdminClient firebaseAdmin,
        IAuthEmailSender emailSender,
        AuthEmailRateLimitStore rateLimitStore,
        IOptions<AuthEmailOptions> optionsAccessor,
        TimeProvider timeProvider,
        ILoggerFactory loggerFactory,
        CancellationToken cancellationToken)
    {
        var appCheckToken = httpContext.Request.Headers[FirebaseAppCheckVerifier.HeaderName].ToString();
        var appCheck = await appCheckVerifier.VerifyAsync(appCheckToken, cancellationToken);
        if (!appCheck.IsValid)
        {
            return TypedResults.Json(
                new ApiErrorResponse(appCheck.ErrorMessage ?? "Invalid App Check token."),
                statusCode: StatusCodes.Status401Unauthorized);
        }

        // --- 1. STRICT PUBLIC-INPUT VALIDATION ---
        JsonDocument bodyDoc;
        try
        {
            bodyDoc = await JsonDocument.ParseAsync(httpContext.Request.Body, cancellationToken: cancellationToken);
        }
        catch (JsonException)
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Invalid password reset request."));
        }

        string email;
        using (bodyDoc)
        {
            if (bodyDoc.RootElement.ValueKind != JsonValueKind.Object)
            {
                return TypedResults.BadRequest(new ApiErrorResponse("Invalid password reset request."));
            }

            foreach (var property in bodyDoc.RootElement.EnumerateObject())
            {
                if (!string.Equals(property.Name, "email", StringComparison.Ordinal) &&
                    !string.Equals(property.Name, "locale", StringComparison.Ordinal))
                {
                    return TypedResults.BadRequest(new ApiErrorResponse("Invalid password reset request."));
                }
            }

            if (!bodyDoc.RootElement.TryGetProperty("email", out var emailElement) ||
                emailElement.ValueKind != JsonValueKind.String)
            {
                return TypedResults.BadRequest(new ApiErrorResponse("Enter a valid email address."));
            }

            var normalized = NormalizeEmail(emailElement.GetString());
            if (normalized is null)
            {
                return TypedResults.BadRequest(new ApiErrorResponse("Enter a valid email address."));
            }

            email = normalized;
        }

        var options = optionsAccessor.Value;
        var hmacKey = options.PasswordResetHmacKey?.Trim();
        if (string.IsNullOrWhiteSpace(hmacKey))
        {
            loggerFactory.CreateLogger("AuthEmailEndpoints").LogError(
                "Password reset HMAC key is not configured.");
            return TypedResults.Json(
                new ApiErrorResponse("Password reset is temporarily unavailable."),
                statusCode: StatusCodes.Status503ServiceUnavailable);
        }

        var ip = ResolveClientIp(httpContext);
        var emailKey = $"email_{ComputePrivateKey(hmacKey, "email", email)}";
        var ipKey = $"ip_{ComputePrivateKey(hmacKey, "ip", ip)}";
        var nowMs = timeProvider.GetUtcNow().ToUnixTimeMilliseconds();

        // --- 2. ATOMIC POSTGRESQL RATE-LIMIT RESERVATION ---
        var reservation = await rateLimitStore.ReservePasswordResetAsync(
            emailKey,
            ipKey,
            nowMs,
            cancellationToken);

        if (reservation.Allowed)
        {
            // --- 3. FIREBASE ACTION CODE AND RESEND DELIVERY ---
            var actionPageUrl = string.IsNullOrWhiteSpace(options.ActionPageUrl)
                ? AuthEmailOptions.DefaultActionPageUrl
                : options.ActionPageUrl.Trim();

            try
            {
                var user = await firebaseAdmin.GetUserByEmailAsync(email, cancellationToken);
                if (user is not null && !user.Disabled)
                {
                    var generatedLink = await firebaseAdmin.GeneratePasswordResetLinkAsync(
                        email,
                        actionPageUrl,
                        cancellationToken);
                    var directUrl = AuthEmailTemplates.DirectActionUrl(
                        generatedLink,
                        AuthEmailKind.ResetPassword,
                        actionPageUrl);
                    await emailSender.SendAsync(AuthEmailKind.ResetPassword, email, directUrl, cancellationToken);
                }
            }
            catch (Exception error)
            {
                // Never expose account existence or delivery details to callers.
                loggerFactory.CreateLogger("AuthEmailEndpoints").LogError(
                    "Password reset email dispatch failed with error_code={ErrorCode}",
                    AuthEmailTemplates.ExtractErrorCode(error));
            }
        }

        // --- 4. GENERIC, ANTI-ENUMERATION RESPONSE ---
        return TypedResults.Ok(new PasswordResetResponse(
            Accepted: true,
            ServerNowMs: reservation.ServerNowMs,
            NextAllowedAtMs: reservation.NextAllowedAtMs));
    }

    private static string? NormalizeEmail(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw))
        {
            return null;
        }

        var email = raw.Trim().ToLowerInvariant();
        if (email.Length > MaxEmailLength || !EmailFormatRegex().IsMatch(email))
        {
            return null;
        }

        return email;
    }

    private static string ComputePrivateKey(string secret, string kind, string value)
    {
        var keyBytes = Encoding.UTF8.GetBytes(secret);
        var payloadBytes = Encoding.UTF8.GetBytes($"{kind}:{value}");
        var hash = HMACSHA256.HashData(keyBytes, payloadBytes);
        return Convert.ToHexStringLower(hash);
    }

    private static string ResolveClientIp(HttpContext context)
    {
        var forwarded = context.Request.Headers["X-Forwarded-For"].FirstOrDefault();
        if (!string.IsNullOrWhiteSpace(forwarded))
        {
            var first = forwarded.Split(',', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries)
                .FirstOrDefault();
            if (!string.IsNullOrWhiteSpace(first))
            {
                return first;
            }
        }

        return context.Connection.RemoteIpAddress?.ToString() ?? "unknown";
    }
}

public sealed record VerificationEmailResponse(bool Sent, bool AlreadyVerified = false);

public sealed record PasswordResetResponse(
    bool Accepted,
    [property: System.Text.Json.Serialization.JsonPropertyName("server_now_ms")] long ServerNowMs,
    [property: System.Text.Json.Serialization.JsonPropertyName("next_allowed_at_ms")] long NextAllowedAtMs);
