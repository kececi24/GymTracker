using Microsoft.Extensions.Options;

namespace GymTracker.Api.Ai;

public sealed class AiProviderOptions
{
    public const string SectionName = "Ai";
    public string Provider { get; set; } = "Gemini";
    // Legacy settings are fallback values for Gemini only.
    public string ModelId { get; set; } = "gemini-2.5-flash";
    public string Endpoint { get; set; } = "https://generativelanguage.googleapis.com/v1beta";
    public string? ApiKey { get; set; }
    public decimal EstimatedCostPerRequestUsd { get; set; } = 0.0005m;
    public bool ZeroDataRetention { get; set; }
    public bool UseStub { get; set; }
    public bool Enabled { get; set; } = true;
    public int TimeoutSeconds { get; set; } = 30;
    public int MaxInputCharacters { get; set; } = 2000;
    public int MaxOutputTokens { get; set; } = 1024;
    public int MaxRequestsPerPeriod { get; set; } = 200;
    public decimal BudgetCapUsd { get; set; } = 5m;
    public AiBackendOptions Gemini { get; set; } = new();
    public AiBackendOptions OpenAI { get; set; } = new()
    {
        ModelId = "gpt-5.4-mini",
        Endpoint = "https://api.openai.com/v1/responses",
        EstimatedCostPerRequestUsd = 0.015m,
        EstimatedCostPerImageUsd = 0.01m
    };
    public AiDeveloperTestOptions DeveloperTest { get; set; } = new();

    internal int ProviderRequestLimit { get; private set; }
    internal decimal ProviderBudgetCapUsd { get; private set; }
    internal decimal ImageCostUsd { get; private set; }

    internal AiProviderOptions For(AiBackend provider)
    {
        var resolved = (AiProviderOptions)MemberwiseClone();
        if (provider == AiBackend.Stub)
        {
            resolved.Provider = "Stub";
            resolved.ModelId = "deterministic";
            resolved.ZeroDataRetention = true;
            resolved.ProviderRequestLimit = MaxRequestsPerPeriod;
            resolved.ProviderBudgetCapUsd = BudgetCapUsd;
            return resolved;
        }

        var gemini = provider == AiBackend.Gemini;
        var settings = gemini ? Gemini : OpenAI;
        resolved.Provider = gemini ? "GoogleGemini" : "OpenAI";
        resolved.ModelId = settings.ModelId ?? (gemini ? ModelId : string.Empty);
        resolved.Endpoint = settings.Endpoint ?? (gemini ? Endpoint : string.Empty);
        resolved.ApiKey = string.IsNullOrWhiteSpace(settings.ApiKey) && gemini ? ApiKey : settings.ApiKey;
        resolved.EstimatedCostPerRequestUsd = settings.EstimatedCostPerRequestUsd ?? (gemini ? EstimatedCostPerRequestUsd : 0.015m);
        resolved.ZeroDataRetention = settings.ZeroDataRetentionVerified ?? (gemini && ZeroDataRetention);
        resolved.ImageCostUsd = settings.EstimatedCostPerImageUsd ?? 0.001m;
        resolved.ProviderRequestLimit = settings.MaxRequests ?? MaxRequestsPerPeriod;
        resolved.ProviderBudgetCapUsd = settings.BudgetCapUsd ?? BudgetCapUsd;
        return resolved;
    }

    public static bool IsValid(AiProviderOptions options) =>
        AiProviderSelector.Parse(options.Provider, acceptLegacy: true) is not null &&
        options.TimeoutSeconds is > 0 and <= 300 && options.MaxInputCharacters > 0 && options.MaxOutputTokens > 0 &&
        options.MaxRequestsPerPeriod >= 0 && options.BudgetCapUsd >= 0 &&
        ValidBackend(options.For(AiBackend.Gemini)) && ValidBackend(options.For(AiBackend.OpenAI));

    private static bool ValidBackend(AiProviderOptions provider) =>
        !string.IsNullOrWhiteSpace(provider.ModelId) &&
        Uri.TryCreate(provider.Endpoint, UriKind.Absolute, out var endpoint) &&
        endpoint.Scheme == Uri.UriSchemeHttps && endpoint.UserInfo.Length == 0 &&
        endpoint.Query.Length == 0 && endpoint.Fragment.Length == 0 &&
        provider.EstimatedCostPerRequestUsd >= 0 && provider.ImageCostUsd >= 0 &&
        provider.ProviderRequestLimit >= 0 && provider.ProviderBudgetCapUsd >= 0;
}

public sealed class AiBackendOptions
{
    public string? ApiKey { get; set; }
    public string? ModelId { get; set; }
    public string? Endpoint { get; set; }
    public decimal? EstimatedCostPerRequestUsd { get; set; }
    public decimal? EstimatedCostPerImageUsd { get; set; }
    public int? MaxRequests { get; set; }
    public decimal? BudgetCapUsd { get; set; }
    public bool? ZeroDataRetentionVerified { get; set; }
}

public sealed class AiDeveloperTestOptions
{
    public bool Enabled { get; set; }
    public string? Credential { get; set; }
}

internal enum AiBackend { Gemini, OpenAI, Stub }

internal sealed class AiProviderSelector(IServiceProvider services, IOptions<AiProviderOptions> options)
{
    internal static AiBackend? Parse(string? name, bool acceptLegacy = false) =>
        name?.Trim().ToLowerInvariant() switch
        {
            "gemini" => AiBackend.Gemini,
            "googlegemini" when acceptLegacy => AiBackend.Gemini,
            "openai" => AiBackend.OpenAI,
            _ => null
        };

    internal IAiProviderAdapter Active() => Resolve(options.Value.UseStub
        ? AiBackend.Stub
        : Parse(options.Value.Provider, acceptLegacy: true) ??
            throw new InvalidOperationException("Unknown AI provider."));

    internal IAiProviderAdapter Resolve(AiBackend provider) => provider switch
    {
        AiBackend.Gemini => services.GetRequiredService<GeminiAiProviderAdapter>(),
        AiBackend.OpenAI => services.GetRequiredService<OpenAiProviderAdapter>(),
        AiBackend.Stub => services.GetRequiredService<StubAiProviderAdapter>(),
        _ => throw new ArgumentOutOfRangeException(nameof(provider))
    };
}
