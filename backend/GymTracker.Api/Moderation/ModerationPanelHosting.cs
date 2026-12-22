using GymTracker.Api.Auth;
using Microsoft.AspNetCore.Cors;
using Microsoft.Extensions.Options;

namespace GymTracker.Api.Moderation;

public static class ModerationPanelHosting
{
    private const string Route = "/admin/moderation";
    private const string AssetDirectory = "admin/moderation/";

    public static void MapGymTrackerModerationPanel(this WebApplication app)
    {
        MapAsset(app, "", "index.html", "text/html; charset=utf-8");
        MapAsset(app, "/moderation.css", "moderation.css", "text/css; charset=utf-8");
        MapAsset(app, "/entry.js", "entry.js", "text/javascript; charset=utf-8");
        MapAsset(app, "/panel.mjs", "panel.mjs", "text/javascript; charset=utf-8");
        MapAsset(app, "/queue.mjs", "queue.mjs", "text/javascript; charset=utf-8");

        app.MapGet(Route + "/config.json", (HttpContext context, IConfiguration config, IOptions<FirebaseAuthOptions> firebase) =>
        {
            var settings = ReadSettings(config, firebase.Value);
            if (settings is null)
            {
                return Results.NotFound();
            }

            SetHeaders(context.Response, settings.AuthDomain);
            return Results.Json(settings);
        }).WithMetadata(new DisableCorsAttribute()).ExcludeFromDescription();
    }

    private static void MapAsset(WebApplication app, string routeSuffix, string filename, string contentType)
    {
        app.MapGet(Route + routeSuffix,
            (HttpContext context, IConfiguration config, IOptions<FirebaseAuthOptions> firebase, IWebHostEnvironment web) =>
            {
                var settings = ReadSettings(config, firebase.Value);
                if (settings is null)
                {
                    return Results.NotFound();
                }

                SetHeaders(context.Response, settings.AuthDomain);
                if (routeSuffix.Length == 0 && !context.Request.Path.Value!.EndsWith('/'))
                {
                    return Results.LocalRedirect(context.Request.PathBase + Route + "/");
                }

                var file = web.WebRootFileProvider.GetFileInfo(AssetDirectory + filename);
                return file.Exists
                    ? Results.File(file.CreateReadStream(), contentType)
                    : Results.NotFound();
            }).WithMetadata(new DisableCorsAttribute()).ExcludeFromDescription();
    }

    private static BrowserFirebaseConfig? ReadSettings(IConfiguration config, FirebaseAuthOptions firebase)
    {
        if (!config.GetValue<bool>("Moderation:Enabled") ||
            !config.GetValue<bool>("Moderation:Panel:Enabled") ||
            firebase.AllowDevelopmentTokens ||
            !firebase.VerifySignatureAndRevocation)
        {
            return null;
        }

        var section = config.GetSection("Moderation:Panel:Firebase");
        var apiKey = section["ApiKey"];
        var authDomain = section["AuthDomain"];
        var projectId = section["ProjectId"];
        var appId = section["AppId"];
        if (string.IsNullOrWhiteSpace(apiKey) ||
            string.IsNullOrWhiteSpace(authDomain) ||
            string.IsNullOrWhiteSpace(projectId) ||
            string.IsNullOrWhiteSpace(appId) ||
            !string.Equals(projectId, firebase.ProjectId, StringComparison.Ordinal) ||
            Uri.CheckHostName(authDomain) != UriHostNameType.Dns)
        {
            return null;
        }

        // Firebase Web configuration is public client metadata; service-account settings never leave the server.
        return new BrowserFirebaseConfig(apiKey, authDomain, projectId, appId);
    }

    private static void SetHeaders(HttpResponse response, string authDomain)
    {
        response.Headers.CacheControl = "no-store";
        response.Headers["X-Content-Type-Options"] = "nosniff";
        response.Headers["X-Frame-Options"] = "DENY";
        response.Headers["X-Robots-Tag"] = "noindex, nofollow";
        response.Headers["Referrer-Policy"] = "no-referrer";
        response.Headers["Cross-Origin-Opener-Policy"] = "same-origin-allow-popups";
        response.Headers["Content-Security-Policy"] =
            "default-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'; " +
            "style-src 'self'; img-src 'self'; " +
            "script-src 'self' https://www.gstatic.com/firebasejs/ https://apis.google.com; " +
            "connect-src 'self' https://identitytoolkit.googleapis.com https://securetoken.googleapis.com https://www.googleapis.com; " +
            $"frame-src https://{authDomain} https://accounts.google.com;";
    }

    private sealed record BrowserFirebaseConfig(string ApiKey, string AuthDomain, string ProjectId, string AppId);
}
