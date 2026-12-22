using GymTracker.Api.AccountDeletion;
using GymTracker.Api.Ai;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using GymTracker.Api.Endpoints;
using GymTracker.Api.Moderation;
using GymTracker.Api.Notifications;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddSingleton(TimeProvider.System);
builder.Services.AddHttpClient();
builder.Services.AddHostedService<FcmReminderService>();
builder.Services.AddHostedService<AuthEmailRateLimitCleanupService>();
builder.Services.AddHostedService<AccountDeletionMaintenanceService>();
builder.Services.AddOpenApi();
builder.Services.AddCors(options =>
{
    options.AddPolicy("LocalFlutterWeb", policy =>
        policy.WithOrigins("http://localhost:7357", "http://127.0.0.1:7357")
            .AllowAnyHeader()
            .AllowAnyMethod());
});
builder.Services.AddDbContext<GymTrackerDbContext>(options =>
    options.UseNpgsql(builder.Configuration.GetConnectionString("GymTracker")));
builder.Services.AddMemoryCache();
builder.Services.AddOptions<ProgramTemplateCacheOptions>()
    .BindConfiguration(ProgramTemplateCacheOptions.SectionName)
    .Validate(options => options.TtlSeconds > 0, "ProgramTemplateCache:TtlSeconds must be positive.")
    .ValidateOnStart();
builder.Services.AddSingleton<ProgramTemplateReader>();

builder.Services.Configure<FirebaseAuthOptions>(
    builder.Configuration.GetSection(FirebaseAuthOptions.SectionName));
builder.Services.Configure<AuthEmailOptions>(
    builder.Configuration.GetSection(AuthEmailOptions.SectionName));
builder.Services.Configure<AccountDeletionOptions>(
    builder.Configuration.GetSection(AccountDeletionOptions.SectionName));
builder.Services.AddSingleton<AccountDeletionAuditHasher>();
builder.Services.AddSingleton<FirebaseAdminAuthEmailClient>();
builder.Services.AddSingleton<IFirebaseAuthEmailAdminClient>(sp =>
    sp.GetRequiredService<FirebaseAdminAuthEmailClient>());
builder.Services.AddSingleton<IFirebaseAccountAdminClient>(sp =>
    sp.GetRequiredService<FirebaseAdminAuthEmailClient>());
builder.Services.AddSingleton<IFirebaseTokenVerifier, FirebaseTokenVerifier>();
builder.Services.AddSingleton<IFirebaseAppCheckVerifier, FirebaseAppCheckVerifier>();
builder.Services.AddHttpClient<IAuthEmailSender, ResendAuthEmailSender>();
builder.Services.AddScoped<AuthEmailRateLimitStore>();
builder.Services.AddScoped<AccountDeletionService>();
builder.Services.AddAuthentication(FirebaseAuthConstants.SchemeName)
    .AddScheme<FirebaseAuthOptions, FirebaseAuthenticationHandler>(
        FirebaseAuthConstants.SchemeName,
        _ => { });
builder.Services.AddAuthorization();
builder.Services.AddGymTrackerModeration(builder.Configuration);

builder.Services.AddOptions<AiProviderOptions>()
    .BindConfiguration(AiProviderOptions.SectionName)
    .Validate(AiProviderOptions.IsValid, "Invalid AI provider, endpoint, or limits configuration.")
    .ValidateOnStart();
builder.Services.AddSingleton<AiBudgetTracker>();
builder.Services.AddSingleton<StubAiProviderAdapter>();
builder.Services.AddHttpClient<GeminiAiProviderAdapter>(ConfigureAiHttpClient)
    .ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false })
    .RemoveAllLoggers();
builder.Services.AddHttpClient<OpenAiProviderAdapter>(ConfigureAiHttpClient)
    .ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false })
    .RemoveAllLoggers();
builder.Services.AddScoped<AiProviderSelector>();
builder.Services.AddScoped<IAiProviderAdapter>(sp => sp.GetRequiredService<AiProviderSelector>().Active());

var app = builder.Build();

static void ConfigureAiHttpClient(HttpClient client)
{
    client.Timeout = Timeout.InfiniteTimeSpan;
    client.MaxResponseContentBufferSize = 1_000_000;
}

if (app.Environment.IsProduction())
{
    var startupLogger = app.Services.GetRequiredService<ILoggerFactory>().CreateLogger("StartupSecurity");
    var firebaseAuthOpts = app.Services.GetRequiredService<IOptions<FirebaseAuthOptions>>().Value;
    var deletionOpts = app.Services.GetRequiredService<IOptions<AccountDeletionOptions>>().Value;

    if (firebaseAuthOpts.AllowDevelopmentTokens || !firebaseAuthOpts.VerifySignatureAndRevocation)
    {
        startupLogger.LogCritical(
            "Production security warning: FirebaseAuth:AllowDevelopmentTokens={AllowDev}, VerifySignatureAndRevocation={VerifySig}. See docs/Account_Deletion_And_Release_Checklist.md before public release.",
            firebaseAuthOpts.AllowDevelopmentTokens,
            firebaseAuthOpts.VerifySignatureAndRevocation);
    }

    if (deletionOpts.AllowLocalStubFirebaseDeletion || string.IsNullOrWhiteSpace(deletionOpts.AuditHmacKey))
    {
        startupLogger.LogCritical(
            "Production security warning: AccountDeletion:AllowLocalStubFirebaseDeletion={AllowStub}, AuditHmacKeyConfigured={HasKey}. See docs/Account_Deletion_And_Release_Checklist.md before public release.",
            deletionOpts.AllowLocalStubFirebaseDeletion,
            !string.IsNullOrWhiteSpace(deletionOpts.AuditHmacKey));
    }
}

if (app.Configuration.GetValue<bool>("Database:MigrateOnStartup"))
{
    await using var scope = app.Services.CreateAsyncScope();
    await scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>().Database.MigrateAsync();
}

app.MapOpenApi();

app.UseCors("LocalFlutterWeb");
app.UseAuthentication();
app.UseAuthorization();

app.MapGet("/health", () => TypedResults.Ok(new HealthResponse("ok")))
    .WithName("GetHealth")
    .WithSummary("Check whether the API process is running");

app.MapIdentityAndProfileEndpoints();
app.MapAccountDeletionEndpoints();
app.MapAuthEmailEndpoints();
app.MapGoalsAndPreferencesEndpoints();
app.MapProgramEndpoints();
app.MapProgramSharingEndpoints();
app.MapWorkoutEndpoints();
app.MapProgressEndpoints();
app.MapSchedulingEndpoints();
app.MapJointWorkoutEndpoints();
app.MapFriendEndpoints();
app.MapGroupChatEndpoints();
app.MapCommunitySafetyEndpoints();
app.MapGymTrackerModeration();
app.MapGymTrackerModerationPanel();
app.MapWorkoutShareEndpoints();
app.MapAiAdapterEndpoints();
app.MapCoachEndpoints();
app.MapDeviceTokenEndpoints();

await app.RunAsync();

public sealed record HealthResponse(string Status);

public partial class Program
{
}
