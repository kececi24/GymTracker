using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Options;

namespace GymTracker.Api.Endpoints;

internal sealed class ProgramTemplateCacheOptions
{
    public const string SectionName = "ProgramTemplateCache";

    public int TtlSeconds { get; set; } = 600;
}

internal sealed class ProgramTemplateReader(
    IMemoryCache cache,
    IServiceScopeFactory scopeFactory,
    IOptions<ProgramTemplateCacheOptions> options) : IDisposable
{
    private static readonly object CacheKey = new();
    private readonly TimeSpan ttl = TimeSpan.FromSeconds(options.Value.TtlSeconds);
    private readonly SemaphoreSlim refreshLock = new(1, 1);

    public async Task<IReadOnlyList<ProgramTemplateDto>> ReadAsync(CancellationToken cancellationToken)
    {
        if (cache.TryGetValue<IReadOnlyList<ProgramTemplateDto>>(CacheKey, out var snapshot))
        {
            return snapshot!;
        }

        await refreshLock.WaitAsync(cancellationToken);
        try
        {
            if (cache.TryGetValue<IReadOnlyList<ProgramTemplateDto>>(CacheKey, out snapshot))
            {
                return snapshot!;
            }

            await using var scope = scopeFactory.CreateAsyncScope();
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            var templates = await db.ProgramTemplates
                .AsNoTracking()
                .Include(template => template.Exercises.Where(item => item.Exercise!.OwnerUid == null))
                .ThenInclude(item => item.Exercise)
                .OrderBy(template => template.Id)
                .ToListAsync(cancellationToken);

            snapshot = templates.Select(ToDto).ToList().AsReadOnly();
            return cache.Set(CacheKey, snapshot, ttl);
        }
        finally
        {
            refreshLock.Release();
        }
    }

    public void Dispose() => refreshLock.Dispose();

    private static ProgramTemplateDto ToDto(ProgramTemplate template) =>
        new(
            template.Id,
            template.Name,
            template.Description,
            template.RecommendedExperienceLevel,
            template.Exercises
                .OrderBy(e => e.DisplayOrder)
                .ThenBy(e => e.ExerciseId, StringComparer.Ordinal)
                .Select(e => new ProgramExerciseSnapshotDto(
                    e.ExerciseId,
                    e.Exercise?.Name ?? e.ExerciseId,
                    e.Exercise?.PrimaryMuscleGroup ?? string.Empty,
                    e.Exercise?.Category ?? "Resistance",
                    e.DisplayOrder,
                    e.TargetSets,
                    e.TargetReps,
                    e.TargetLoadKg,
                    e.RestSeconds,
                    ExerciseTargets.Find(e.Exercise?.PrimaryTargetId)))
                .ToList()
                .AsReadOnly());
}
