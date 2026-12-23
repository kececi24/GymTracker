using System.Text;
using FirebaseAdmin.Auth;
using Microsoft.AspNetCore.WebUtilities;

namespace GymTracker.Api.Auth;

public enum AuthEmailKind
{
    VerifyEmail = 0,
    ResetPassword = 1,
    AccountDeleted = 2
}

public sealed class AuthEmailOptions
{
    public const string SectionName = "AuthEmail";
    public const string DefaultActionPageUrl = "https://gymvia.app/auth/action.html";
    public const string DefaultFrom = "GymVia <noreply@gymvia.app>";
    public const string DefaultResendApiBaseUrl = "https://api.resend.com";

    public string ActionPageUrl { get; set; } = DefaultActionPageUrl;
    public string From { get; set; } = DefaultFrom;
    public string ResendApiKey { get; set; } = string.Empty;
    public string ResendApiBaseUrl { get; set; } = DefaultResendApiBaseUrl;
    public string PasswordResetHmacKey { get; set; } = string.Empty;
    public string FirebaseServiceAccountJson { get; set; } = string.Empty;
    public string FirebaseProjectNumber { get; set; } = string.Empty;
    public bool EnforceAppCheck { get; set; }
}

public sealed class AuthEmailDeliveryException(string code, string message = "Resend did not accept the email.")
    : Exception(message)
{
    public string Code { get; } = code;
}

/// <summary>
/// Firebase owns action codes; Resend only delivers the branded GymVia messages.
/// Mirrors Unible's functions/src/authEmail.ts with GymVia branding and palette.
/// </summary>
public static class AuthEmailTemplates
{
    public static string ModeName(AuthEmailKind kind) => kind switch
    {
        AuthEmailKind.VerifyEmail => "verifyEmail",
        AuthEmailKind.ResetPassword => "resetPassword",
        _ => throw new ArgumentOutOfRangeException(nameof(kind), kind, "Unsupported auth email kind.")
    };

    /// <summary>
    /// ActionCodeSettings.Url is a continue URL, not the email's action URL.
    /// Extract mode and oobCode from the Firebase Admin generated link and point
    /// directly to GymVia's standalone auth/action.html handler.
    /// </summary>
    public static string DirectActionUrl(
        string generatedLink,
        AuthEmailKind kind,
        string actionPageUrl = AuthEmailOptions.DefaultActionPageUrl)
    {
        if (!Uri.TryCreate(generatedLink, UriKind.Absolute, out var generated))
        {
            throw new InvalidOperationException("Firebase returned an invalid email action link.");
        }

        var query = QueryHelpers.ParseQuery(generated.Query);
        var mode = query.TryGetValue("mode", out var modeValues) ? modeValues.ToString() : null;
        var code = query.TryGetValue("oobCode", out var codeValues) ? codeValues.ToString() : null;
        var expectedMode = ModeName(kind);

        if (!string.Equals(mode, expectedMode, StringComparison.Ordinal) || string.IsNullOrWhiteSpace(code))
        {
            throw new InvalidOperationException("Firebase returned an invalid email action link.");
        }

        if (!Uri.TryCreate(actionPageUrl, UriKind.Absolute, out var baseUri))
        {
            throw new InvalidOperationException("Configured auth action page URL is invalid.");
        }

        var cleanBase = baseUri.GetLeftPart(UriPartial.Path);
        return $"{cleanBase}?mode={Uri.EscapeDataString(expectedMode)}&oobCode={Uri.EscapeDataString(code)}";
    }

    public static string RenderSubject(AuthEmailKind kind) => kind switch
    {
        AuthEmailKind.VerifyEmail => "Verify your GymVia email",
        AuthEmailKind.ResetPassword => "Reset your GymVia password",
        AuthEmailKind.AccountDeleted => "Your GymVia account has been deleted",
        _ => throw new ArgumentOutOfRangeException(nameof(kind), kind, "Unsupported auth email kind.")
    };

    public static string RenderText(AuthEmailKind kind, string actionUrl) => kind switch
    {
        AuthEmailKind.VerifyEmail => $"Verify your GymVia email: {actionUrl}",
        AuthEmailKind.ResetPassword => $"Reset your GymVia password: {actionUrl}",
        AuthEmailKind.AccountDeleted =>
            "Your GymVia account and personal workout data have been permanently deleted. Thank you for training with us — if you ever want to return, feel free to create a new account and use GymVia again anytime.",
        _ => throw new ArgumentOutOfRangeException(nameof(kind), kind, "Unsupported auth email kind.")
    };

    public static string RenderHtml(AuthEmailKind kind, string actionUrl)
    {
        if (kind == AuthEmailKind.AccountDeleted)
        {
            return """
<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"></head>
<body style="margin:0;padding:0;background:#f3f3f7;font-family:Arial,Helvetica,sans-serif;color:#14141c">
<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="background:#f3f3f7"><tr><td align="center" style="padding:32px 16px">
<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="max-width:560px;background:#ffffff;border-radius:18px;overflow:hidden">
<tr><td style="background:#080810;padding:28px 32px;color:#f0f0f8;font-size:24px;font-weight:800;letter-spacing:3px">GYMVIA</td></tr>
<tr><td style="padding:36px 32px 12px;font-size:26px;font-weight:700;line-height:1.25;color:#14141c">Account deleted</td></tr>
<tr><td style="padding:0 32px 24px;font-size:16px;line-height:1.6;color:#515166">Your GymVia account and associated personal workout data have been permanently deleted.</td></tr>
<tr><td style="padding:0 32px 32px"><table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%"><tr><td style="background:#f3f3f7;border-radius:10px;padding:16px 18px;color:#515166;font-size:14px;line-height:1.55">Thank you for training with GymVia. If you ever want to return, feel free to create a new account and use the app again anytime.</td></tr></table></td></tr>
<tr><td style="background:#eef0f5;padding:20px 32px;color:#6b6b80;font-size:12px;line-height:1.5">GymVia · Track your evolution.</td></tr>
</table></td></tr></table></body></html>
""";
        }

        var verification = kind == AuthEmailKind.VerifyEmail;
        var title = verification ? "Verify your email" : "Reset your password";
        var body = verification
            ? "Confirm your email address to finish setting up your GymVia account."
            : "We received a request to reset your GymVia password. If this was you, choose a new password below.";
        var label = verification ? "Verify email" : "Reset password";
        var note = verification
            ? "If you didn't create a GymVia account, you can ignore this email."
            : "If you didn't request a password reset, you can ignore this email. Your password won't change.";

        var escapedUrl = EscapeHtml(actionUrl);

        return $"""
<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"></head>
<body style="margin:0;padding:0;background:#f3f3f7;font-family:Arial,Helvetica,sans-serif;color:#14141c">
<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="background:#f3f3f7"><tr><td align="center" style="padding:32px 16px">
<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="max-width:560px;background:#ffffff;border-radius:18px;overflow:hidden">
<tr><td style="background:#080810;padding:28px 32px;color:#f0f0f8;font-size:24px;font-weight:800;letter-spacing:3px">GYMVIA</td></tr>
<tr><td style="padding:36px 32px 12px;font-size:26px;font-weight:700;line-height:1.25;color:#14141c">{title}</td></tr>
<tr><td style="padding:0 32px 24px;font-size:16px;line-height:1.6;color:#515166">{body}</td></tr>
<tr><td align="center" style="padding:0 32px 30px"><table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr><td bgcolor="#ff3d00" style="border-radius:10px"><a href="{escapedUrl}" style="display:inline-block;padding:16px 30px;color:#080810;font-size:16px;font-weight:700;text-decoration:none">{label}</a></td></tr></table></td></tr>
<tr><td style="padding:0 32px 32px"><table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%"><tr><td style="background:#f3f3f7;border-radius:10px;padding:16px 18px;color:#515166;font-size:13px;line-height:1.5">{note}</td></tr></table></td></tr>
<tr><td style="background:#eef0f5;padding:20px 32px;color:#6b6b80;font-size:12px;line-height:1.5">GymVia · Track your evolution.</td></tr>
</table></td></tr></table></body></html>
""";
    }

    public static string EscapeHtml(string value)
    {
        var sb = new StringBuilder(value.Length + 16);
        foreach (var ch in value)
        {
            sb.Append(ch switch
            {
                '&' => "&amp;",
                '<' => "&lt;",
                '>' => "&gt;",
                '"' => "&quot;",
                '\'' => "&#39;",
                _ => ch.ToString()
            });
        }

        return sb.ToString();
    }

    public static string ExtractErrorCode(Exception error)
    {
        if (error is AuthEmailDeliveryException delivery)
        {
            return TruncateCode(delivery.Code);
        }

        if (error is FirebaseAuthException authError)
        {
            if (authError.AuthErrorCode is not null)
            {
                return TruncateCode($"auth/{authError.AuthErrorCode.Value}");
            }

            return TruncateCode(authError.ErrorCode.ToString());
        }

        return "unknown";
    }

    private static string TruncateCode(string? code)
    {
        if (string.IsNullOrWhiteSpace(code))
        {
            return "unknown";
        }

        var trimmed = code.Trim();
        return trimmed.Length <= 80 ? trimmed : trimmed[..80];
    }
}
