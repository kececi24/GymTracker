using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.Configuration;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class ModerationPanelHostingTests(PostgresApiFactory factory)
{
    [Theory]
    [InlineData("/admin/moderation/")]
    [InlineData("/admin/moderation/config.json")]
    [InlineData("/admin/moderation/entry.js")]
    public async Task PanelIsClosedByDefault(string path)
    {
        using var client = factory.CreateClient();
        using var response = await client.GetAsync(path);
        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
    }

    [Theory]
    [InlineData(true, "gymtracker-pilot")]
    [InlineData(false, "different-project")]
    public async Task PanelDoesNotStartWithDevelopmentAuthOrTheWrongFirebaseProject(
        bool allowDevelopmentTokens,
        string panelProject)
    {
        using var app = ConfiguredApp(allowDevelopmentTokens, panelProject);
        using var client = app.CreateClient();
        using var response = await client.GetAsync("/admin/moderation/config.json");
        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
    }

    [Fact]
    public async Task EnabledPanelServesOnlyPublicClientConfigurationAndExplicitStaticAssets()
    {
        using var app = ConfiguredApp(false, "gymtracker-pilot");
        using var client = app.CreateClient(new WebApplicationFactoryClientOptions { AllowAutoRedirect = false });
        using var redirect = await client.GetAsync("/admin/moderation");
        Assert.Equal(HttpStatusCode.Redirect, redirect.StatusCode);
        Assert.Equal("/admin/moderation/", redirect.Headers.Location?.OriginalString);

        using var config = await client.GetAsync("/admin/moderation/config.json");
        config.EnsureSuccessStatusCode();
        Assert.True(config.Headers.CacheControl?.NoStore);
        Assert.Equal("DENY", Assert.Single(config.Headers.GetValues("X-Frame-Options")));
        var json = await config.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("gymtracker-pilot", json.GetProperty("projectId").GetString());
        Assert.Equal(4, json.EnumerateObject().Count());

        using var page = await client.GetAsync("/admin/moderation/");
        Assert.Equal(HttpStatusCode.OK, page.StatusCode);
        Assert.Equal("text/html", page.Content.Headers.ContentType?.MediaType);
        using var script = await client.GetAsync("/admin/moderation/panel.mjs");
        Assert.Equal("text/javascript", script.Content.Headers.ContentType?.MediaType);
        using var other = await client.GetAsync("/admin/moderation/not-an-asset");
        Assert.Equal(HttpStatusCode.NotFound, other.StatusCode);
    }

    private WebApplicationFactory<Program> ConfiguredApp(bool allowDevelopmentTokens, string panelProject) =>
        factory.WithWebHostBuilder(builder => builder.ConfigureAppConfiguration((_, cfg) =>
            cfg.AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["FirebaseAuth:AllowDevelopmentTokens"] = allowDevelopmentTokens.ToString(),
                ["FirebaseAuth:VerifySignatureAndRevocation"] = "true",
                ["Moderation:Enabled"] = "true",
                ["Moderation:Panel:Enabled"] = "true",
                ["Moderation:Panel:Firebase:ApiKey"] = "test-public-firebase-web-key",
                ["Moderation:Panel:Firebase:AuthDomain"] = "gymtracker-pilot.firebaseapp.com",
                ["Moderation:Panel:Firebase:ProjectId"] = panelProject,
                ["Moderation:Panel:Firebase:AppId"] = "test-web-app"
            })));
}
