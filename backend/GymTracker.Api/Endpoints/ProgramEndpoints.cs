using System.Security.Claims;
using System.Text.Json.Serialization;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Endpoints;

public static class ProgramEndpoints
{
    private const int MaxCatalogueKeyLength = 64;

    public static IEndpointRouteBuilder MapProgramEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api")
            .RequireAuthorization();

        group.MapGet("/exercises", ListExercisesAsync)
            .WithName("ListExercises")
            .WithSummary("Browse reviewed exercises and the caller's custom exercises with optional primary target and muscle group filters")
            .Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized);

        group.MapGet("/exercises/custom", ListCustomExercisesAsync)
            .WithName("ListCustomExercises")
            .WithSummary("List owner-scoped custom exercises created by the authenticated user")
            .Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized);

        group.MapPost("/exercises/custom", CreateCustomExerciseAsync)
            .WithName("CreateCustomExercise")
            .WithSummary("Create an owner-scoped custom exercise after explicit user confirmation")
            .Produces<ApiErrorResponse>(StatusCodes.Status400BadRequest)
            .Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized)
            .Produces<ApiErrorResponse>(StatusCodes.Status409Conflict);

        group.MapGet("/exercises/{exerciseId}", GetExerciseByIdAsync)
            .WithName("GetExercise")
            .WithSummary("Get catalogue or owned custom exercise details by ID")
            .Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized);

        group.MapGet("/program-templates", ListTemplatesAsync)
            .WithName("ListProgramTemplates")
            .WithSummary("List predefined training program templates")
            .Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized);

        group.MapGet("/program-templates/{templateId}", GetTemplateByIdAsync)
            .WithName("GetProgramTemplate")
            .WithSummary("Get a predefined training program template with ordered exercise prescriptions")
            .Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized);

        group.MapGet("/programs", ListOwnedProgramsAsync)
            .WithName("ListPrograms")
            .WithSummary("List active training programs owned by the authenticated user");

        group.MapPost("/programs", CreateProgramAsync)
            .WithName("CreateProgram")
            .WithSummary("Create a new owner-scoped training program with initial version snapshot v1");

        group.MapGet("/programs/{programId:guid}", GetProgramAsync)
            .WithName("GetProgram")
            .WithSummary("Get an owned training program and its current version snapshot");

        group.MapGet("/programs/{programId:guid}/versions/{versionNumber:int}", GetProgramVersionByNumberAsync)
            .WithName("GetProgramVersionByNumber")
            .WithSummary("Get a specific immutable version snapshot of an owned training program");

        group.MapGet("/program-versions/{versionId:guid}", GetProgramVersionByIdAsync)
            .WithName("GetProgramVersionById")
            .WithSummary("Get an immutable program version snapshot by its version ID");

        group.MapPut("/programs/{programId:guid}", UpdateProgramAsync)
            .WithName("UpdateProgram")
            .WithSummary("Update an owned program by recording a new immutable version snapshot");

        group.MapDelete("/programs/{programId:guid}", ArchiveProgramAsync)
            .WithName("ArchiveProgram")
            .WithSummary("Archive an owned program while retaining immutable version snapshots for historical workouts");

        return app;
    }

    internal static string? NormalizeMuscleGroupFilter(string? muscleGroup) =>
        string.IsNullOrWhiteSpace(muscleGroup) ? null : muscleGroup.Trim().ToLowerInvariant();

    internal static IQueryable<Exercise> FilterExercisesByNormalizedMuscleGroup(
        IQueryable<Exercise> query,
        string normalized) =>
        query.Where(e => EF.Functions.Collate(e.PrimaryMuscleGroup, "C").ToLower() == normalized);

    private static bool TryNormalizeCatalogueKey(string? rawId, out string normalizedId)
    {
        normalizedId = string.Empty;
        if (string.IsNullOrWhiteSpace(rawId) || rawId.Contains('\0'))
        {
            return false;
        }

        var trimmed = rawId.Trim();
        if (trimmed.Length > MaxCatalogueKeyLength)
        {
            return false;
        }

        normalizedId = trimmed;
        return true;
    }

    private static async Task<Ok<IReadOnlyList<ExerciseDto>>> ListExercisesAsync(
        string? muscleGroup,
        string? primaryTargetId,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var query = db.Exercises.AsNoTracking()
            .Where(exercise => exercise.IsSelectable && (exercise.OwnerUid == null || exercise.OwnerUid == uid));
        if (!string.IsNullOrWhiteSpace(primaryTargetId))
        {
            var target = ExerciseTargets.Find(primaryTargetId.Trim().ToLowerInvariant());
            if (target is null)
            {
                return TypedResults.Ok<IReadOnlyList<ExerciseDto>>([]);
            }
            query = query.Where(exercise => exercise.PrimaryTargetId == target.Id);
        }

        if (!string.IsNullOrWhiteSpace(muscleGroup))
        {
            var trimmed = muscleGroup.Trim();
            if (muscleGroup.Contains('\0') || trimmed.Length > MaxCatalogueKeyLength)
            {
                return TypedResults.Ok<IReadOnlyList<ExerciseDto>>([]);
            }

            var normalized = NormalizeMuscleGroupFilter(trimmed)!;
            if (normalized.Length > MaxCatalogueKeyLength)
            {
                return TypedResults.Ok<IReadOnlyList<ExerciseDto>>([]);
            }

            query = FilterExercisesByNormalizedMuscleGroup(query, normalized);
        }

        var items = await query
            .OrderBy(e => e.PrimaryMuscleGroup)
            .ThenBy(e => e.Name)
            .ThenBy(e => e.Id)
            .Select(e => new ExerciseDto(
                e.Id,
                e.Name,
                e.PrimaryMuscleGroup,
                e.Category,
                e.DefaultEquipment,
                e.Description,
                e.PrimaryMuscles,
                e.SecondaryMuscles,
                e.Difficulty,
                e.Instructions,
                null,
                null,
                null,
                null,
                ExerciseTargets.Find(e.PrimaryTargetId),
                e.SecondaryTargetIds,
                e.IsSelectable,
                e.OwnerUid != null))
            .ToListAsync(cancellationToken);

        return TypedResults.Ok<IReadOnlyList<ExerciseDto>>(items);
    }

    private static async Task<Ok<IReadOnlyList<ExerciseDto>>> ListCustomExercisesAsync(
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var items = await db.Exercises.AsNoTracking()
            .Where(e => e.OwnerUid == uid && e.IsSelectable)
            .OrderBy(e => e.Name)
            .ThenBy(e => e.Id)
            .Select(e => new ExerciseDto(
                e.Id,
                e.Name,
                e.PrimaryMuscleGroup,
                e.Category,
                e.DefaultEquipment,
                e.Description,
                e.PrimaryMuscles,
                e.SecondaryMuscles,
                e.Difficulty,
                e.Instructions,
                null,
                null,
                null,
                null,
                ExerciseTargets.Find(e.PrimaryTargetId),
                e.SecondaryTargetIds,
                e.IsSelectable,
                true))
            .ToListAsync(cancellationToken);

        return TypedResults.Ok<IReadOnlyList<ExerciseDto>>(items);
    }

    private static readonly Dictionary<string, string> AllowedCustomCategories = new(StringComparer.OrdinalIgnoreCase)
    {
        ["Resistance"] = "Resistance",
        ["Bodyweight"] = "Bodyweight",
        ["Cardio"] = "Cardio"
    };

    private static async Task<Results<Created<ExerciseDto>, BadRequest<ApiErrorResponse>, Conflict<ApiErrorResponse>>> CreateCustomExerciseAsync(
        CreateCustomExerciseRequest request,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        if (!request.Confirmed)
        {
            return TypedResults.BadRequest(new ApiErrorResponse(
                "Explicit user confirmation is required before creating a custom exercise."));
        }

        var rawName = request.Name ?? string.Empty;
        if (rawName.Contains('\0') || rawName.Any(char.IsControl))
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Exercise name contains invalid characters."));
        }

        var name = rawName.Trim();
        if (name.Length is < 2 or > 120)
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Exercise name must be between 2 and 120 characters."));
        }

        if (string.IsNullOrWhiteSpace(request.Category) ||
            !AllowedCustomCategories.TryGetValue(request.Category.Trim(), out var normalizedCategory))
        {
            return TypedResults.BadRequest(new ApiErrorResponse(
                "Exercise category must be Resistance, Bodyweight, or Cardio."));
        }

        var target = ExerciseTargets.Find(request.PrimaryTargetId?.Trim().ToLowerInvariant());
        if (target is null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse(
                "A valid canonical muscle region/target (primaryTargetId) is required."));
        }

        var equipment = string.IsNullOrWhiteSpace(request.DefaultEquipment)
            ? (normalizedCategory == "Bodyweight" ? "Bodyweight" : "Custom")
            : request.DefaultEquipment.Trim();
        if (equipment.Length > 64 || equipment.Any(char.IsControl))
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Default equipment must be 64 characters or fewer."));
        }

        var uid = principal.GetFirebaseUid()!;
        var normalizedName = name.ToLowerInvariant();
        var duplicateExists = await db.Exercises.AsNoTracking()
            .AnyAsync(e => e.OwnerUid == uid && EF.Functions.Collate(e.Name, "C").ToLower() == normalizedName, cancellationToken);
        if (duplicateExists)
        {
            return TypedResults.Conflict(new ApiErrorResponse(
                $"You already have a custom exercise named '{name}'."));
        }

        var id = BuildCustomExerciseId(name);
        var exercise = new Exercise
        {
            Id = id,
            OwnerUid = uid,
            Name = name,
            PrimaryMuscleGroup = target.Label,
            Category = normalizedCategory,
            DefaultEquipment = equipment,
            Description = string.Empty,
            PrimaryMuscles = [],
            SecondaryMuscles = [],
            Instructions = [],
            PrimaryTargetId = target.Id,
            SecondaryTargetIds = [],
            IsSelectable = true
        };

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await UserAccountPersistence.EnsureExistsAsync(db, principal, timeProvider.GetUtcNow(), cancellationToken);
        db.Exercises.Add(exercise);
        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        var dto = new ExerciseDto(
            exercise.Id,
            exercise.Name,
            exercise.PrimaryMuscleGroup,
            exercise.Category,
            exercise.DefaultEquipment,
            exercise.Description,
            exercise.PrimaryMuscles,
            exercise.SecondaryMuscles,
            exercise.Difficulty,
            exercise.Instructions,
            null,
            null,
            null,
            null,
            target,
            exercise.SecondaryTargetIds,
            exercise.IsSelectable,
            true);

        return TypedResults.Created($"/api/exercises/{exercise.Id}", dto);
    }

    private static string BuildCustomExerciseId(string name)
    {
        var token = Guid.NewGuid().ToString("N")[..8];
        var slugChars = name.ToLowerInvariant()
            .Select(ch => char.IsAsciiLetterOrDigit(ch) ? ch : '-')
            .ToArray();
        var slug = string.Join('-', new string(slugChars).Split('-', StringSplitOptions.RemoveEmptyEntries));
        if (string.IsNullOrEmpty(slug))
        {
            slug = "exercise";
        }
        var prefix = $"custom-{token}-";
        var maxSlugLength = MaxCatalogueKeyLength - prefix.Length;
        if (slug.Length > maxSlugLength)
        {
            slug = slug[..maxSlugLength].TrimEnd('-');
        }
        return $"{prefix}{slug}";
    }

    private static async Task<Results<Ok<ExerciseDto>, NotFound<ApiErrorResponse>>> GetExerciseByIdAsync(
        string exerciseId,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        CancellationToken cancellationToken)
    {
        if (!TryNormalizeCatalogueKey(exerciseId, out var normalizedId))
        {
            return TypedResults.NotFound(new ApiErrorResponse("Exercise not found."));
        }

        var uid = principal.GetFirebaseUid()!;
        var exercise = await db.Exercises
            .AsNoTracking()
            .Where(e => e.Id == normalizedId && (e.OwnerUid == null || e.OwnerUid == uid))
            .Select(e => new ExerciseDto(
                e.Id,
                e.Name,
                e.PrimaryMuscleGroup,
                e.Category,
                e.DefaultEquipment,
                e.Description,
                e.PrimaryMuscles,
                e.SecondaryMuscles,
                e.Difficulty,
                e.Instructions,
                e.Force,
                e.Mechanic,
                e.SourceId == null ? null : "free-exercise-db",
                e.SourceId,
                ExerciseTargets.Find(e.PrimaryTargetId),
                e.SecondaryTargetIds,
                e.IsSelectable,
                e.OwnerUid != null))
            .SingleOrDefaultAsync(cancellationToken);

        return exercise is null
            ? TypedResults.NotFound(new ApiErrorResponse("Exercise not found."))
            : TypedResults.Ok(exercise);
    }

    private static async Task<Ok<IReadOnlyList<ProgramTemplateDto>>> ListTemplatesAsync(
        ProgramTemplateReader reader,
        CancellationToken cancellationToken) =>
        TypedResults.Ok(await reader.ReadAsync(cancellationToken));

    private static async Task<Results<Ok<ProgramTemplateDto>, NotFound<ApiErrorResponse>>> GetTemplateByIdAsync(
        string templateId,
        ProgramTemplateReader reader,
        CancellationToken cancellationToken)
    {
        if (!TryNormalizeCatalogueKey(templateId, out var normalizedId))
        {
            return TypedResults.NotFound(new ApiErrorResponse("Program template not found."));
        }

        var templates = await reader.ReadAsync(cancellationToken);
        var template = templates.FirstOrDefault(t => string.Equals(t.Id, normalizedId, StringComparison.Ordinal));

        return template is null
            ? TypedResults.NotFound(new ApiErrorResponse("Program template not found."))
            : TypedResults.Ok(template);
    }

    private static async Task<Ok<IReadOnlyList<ProgramSummaryResponse>>> ListOwnedProgramsAsync(
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var programs = await db.TrainingPrograms
            .AsNoTracking()
            .Where(p => p.OwnerUid == uid && !p.IsArchived)
            .OrderByDescending(p => p.UpdatedAtUtc)
            .Select(p => new ProgramSummaryResponse(
                p.Id,
                p.OwnerUid,
                p.Name,
                p.Description,
                p.SourceTemplateId,
                p.CurrentVersionNumber,
                p.CurrentVersionId,
                p.CreatedAtUtc,
                p.UpdatedAtUtc))
            .ToListAsync(cancellationToken);

        return TypedResults.Ok<IReadOnlyList<ProgramSummaryResponse>>(programs);
    }

    private static async Task<Results<Created<ProgramDetailResponse>, BadRequest<ApiErrorResponse>, Conflict<ApiErrorResponse>>> CreateProgramAsync(
        UpsertProgramRequest request,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var now = timeProvider.GetUtcNow();

        if (request.ClientProgramId == Guid.Empty)
            return TypedResults.BadRequest(new ApiErrorResponse("Program ID must not be empty."));

        var programId = request.ClientProgramId ?? Guid.NewGuid();
        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        string? resolvedName = request.Name?.Trim();
        string? resolvedDescription = request.Description?.Trim();
        List<ProgramExerciseInput>? resolvedExercises = request.Exercises?.ToList();

        if (!string.IsNullOrWhiteSpace(request.TemplateId))
        {
            var templateId = request.TemplateId.Trim();
            var template = await db.ProgramTemplates
                .AsNoTracking()
                .Include(t => t.Exercises)
                .SingleOrDefaultAsync(t => t.Id == templateId, cancellationToken);

            if (template is null)
            {
                return TypedResults.BadRequest(new ApiErrorResponse($"Program template '{templateId}' does not exist."));
            }

            if (string.IsNullOrWhiteSpace(resolvedName))
            {
                resolvedName = template.Name;
            }

            if (string.IsNullOrWhiteSpace(resolvedDescription))
            {
                resolvedDescription = template.Description;
            }

            if (resolvedExercises is null || resolvedExercises.Count == 0)
            {
                resolvedExercises = template.Exercises
                    .OrderBy(e => e.DisplayOrder)
                    .Select(e => new ProgramExerciseInput(
                        e.ExerciseId,
                        e.TargetSets,
                        e.TargetReps,
                        e.TargetLoadKg,
                        e.RestSeconds))
                    .ToList();
            }
        }

        if (request.CoachConversationId is not null && request.ClientProgramId is null)
            return TypedResults.BadRequest(new ApiErrorResponse("A coach draft ID is required."));

        if (request.ClientProgramId is not null)
        {
            var lockKey = $"program-create:{programId}";
            await db.Database.ExecuteSqlInterpolatedAsync(
                $"SELECT pg_advisory_xact_lock(hashtextextended({lockKey}, 0))", cancellationToken);
            var existing = await db.TrainingPrograms.AsNoTracking()
                .Include(p => p.Versions).ThenInclude(v => v.Exercises).ThenInclude(e => e.Exercise)
                .SingleOrDefaultAsync(p => p.Id == programId, cancellationToken);
            if (existing is not null)
            {
                if (existing.OwnerUid != uid || existing.IsArchived)
                    return TypedResults.BadRequest(new ApiErrorResponse("This program ID is unavailable."));

                // Compare against the immutable creation snapshot, not the latest edit.
                var first = existing.Versions.Single(v => v.VersionNumber == 1);
                var original = first.Exercises.OrderBy(e => e.DisplayOrder).Select(e =>
                    new ProgramExerciseInput(e.ExerciseId, e.TargetSets, e.TargetReps, e.TargetLoadKg, e.RestSeconds));
                if (first.Name != resolvedName || first.Description != resolvedDescription ||
                    existing.SourceTemplateId != request.TemplateId?.Trim() || resolvedExercises is null ||
                    !original.SequenceEqual(resolvedExercises.Select(e => e with
                    {
                        ExerciseId = e.ExerciseId?.Trim() ?? "",
                        // PostgreSQL numeric(6,2) uses this rounding for the creation snapshot.
                        TargetLoadKg = e.TargetLoadKg is decimal load ? Math.Round(load, 2, MidpointRounding.AwayFromZero) : null
                    })))
                {
                    return TypedResults.Conflict(new ApiErrorResponse(
                        "This draft was already saved with different details. Open My Programs to edit the saved workout."));
                }

                var current = existing.Versions.Single(v => v.Id == existing.CurrentVersionId);
                return TypedResults.Created($"/api/programs/{programId}", ToProgramDetailResponse(existing, current));
            }
        }

        var (validationError, exerciseMap) = await ValidateProgramInputAsync(resolvedName, resolvedExercises, uid, db, cancellationToken);
        if (validationError is not null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse(validationError));
        }

        if (request.CoachConversationId is Guid conversationId)
        {
            var consumed = await db.CoachProgramDrafts.Where(d => d.Id == programId &&
                d.ConversationId == conversationId && d.Conversation.OwnerUid == uid)
                .ExecuteDeleteAsync(cancellationToken);
            if (consumed == 0)
                return TypedResults.Conflict(new ApiErrorResponse("This coach draft is no longer pending. Reopen the conversation."));
        }

        var versionId = Guid.NewGuid();

        var version = BuildProgramVersion(
            versionId,
            programId,
            versionNumber: 1,
            resolvedName!,
            resolvedDescription,
            resolvedExercises!,
            now);

        var program = new TrainingProgram
        {
            Id = programId,
            OwnerUid = uid,
            Name = resolvedName!,
            Description = resolvedDescription,
            SourceTemplateId = request.TemplateId?.Trim(),
            CurrentVersionNumber = 1,
            CurrentVersionId = versionId,
            PublishedVersionId = null,
            IsArchived = false,
            CreatedAtUtc = now,
            UpdatedAtUtc = now,
            Versions = [version]
        };

        await UserAccountPersistence.EnsureExistsAsync(db, principal, now, cancellationToken);
        db.TrainingPrograms.Add(program);
        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        var detail = BuildProgramDetailResponse(program, version, exerciseMap);
        return TypedResults.Created($"/api/programs/{program.Id}", detail);
    }

    private static async Task<Results<Ok<ProgramDetailResponse>, NotFound<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> GetProgramAsync(
        Guid programId,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        CancellationToken cancellationToken)
    {
        var program = await db.TrainingPrograms
            .AsNoTracking()
            .Include(p => p.Versions)
            .ThenInclude(v => v.Exercises)
            .ThenInclude(e => e.Exercise)
            .SingleOrDefaultAsync(p => p.Id == programId && !p.IsArchived, cancellationToken);

        if (program is null)
        {
            return TypedResults.NotFound(new ApiErrorResponse("Program not found."));
        }

        if (!principal.IsOwner(program.OwnerUid))
        {
            return ForbiddenResult();
        }

        var currentVersion = program.Versions
            .OrderByDescending(v => v.VersionNumber)
            .First();

        return TypedResults.Ok(ToProgramDetailResponse(program, currentVersion));
    }

    private static async Task<Results<Ok<ProgramVersionResponse>, NotFound<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> GetProgramVersionByNumberAsync(
        Guid programId,
        int versionNumber,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        CancellationToken cancellationToken)
    {
        var program = await db.TrainingPrograms
            .AsNoTracking()
            .SingleOrDefaultAsync(p => p.Id == programId, cancellationToken);

        if (program is null)
        {
            return TypedResults.NotFound(new ApiErrorResponse("Program not found."));
        }

        if (!principal.IsOwner(program.OwnerUid))
        {
            return ForbiddenResult();
        }

        var version = await db.ProgramVersions
            .AsNoTracking()
            .Include(v => v.Exercises)
            .ThenInclude(e => e.Exercise)
            .SingleOrDefaultAsync(v => v.ProgramId == programId && v.VersionNumber == versionNumber, cancellationToken);

        if (version is null)
        {
            return TypedResults.NotFound(new ApiErrorResponse($"Version {versionNumber} was not found for this program."));
        }

        return TypedResults.Ok(ToProgramVersionResponse(version));
    }

    private static async Task<Results<Ok<ProgramVersionResponse>, NotFound<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> GetProgramVersionByIdAsync(
        Guid versionId,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        CancellationToken cancellationToken)
    {
        var version = await db.ProgramVersions
            .AsNoTracking()
            .Include(v => v.Program)
            .Include(v => v.Exercises)
            .ThenInclude(e => e.Exercise)
            .SingleOrDefaultAsync(v => v.Id == versionId, cancellationToken);

        if (version?.Program is null)
        {
            return TypedResults.NotFound(new ApiErrorResponse("Program version not found."));
        }

        if (!principal.IsOwner(version.Program.OwnerUid))
        {
            return ForbiddenResult();
        }

        return TypedResults.Ok(ToProgramVersionResponse(version));
    }

    private static async Task<Results<Ok<ProgramDetailResponse>, BadRequest<ApiErrorResponse>, NotFound<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> UpdateProgramAsync(
        Guid programId,
        UpsertProgramRequest request,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        var program = await db.LockTrainingProgramAsync(programId, cancellationToken);

        if (program is null || program.IsArchived)
        {
            return TypedResults.NotFound(new ApiErrorResponse("Program not found."));
        }

        if (!principal.IsOwner(program.OwnerUid))
        {
            return ForbiddenResult();
        }

        await db.Entry(program).Collection(p => p.Versions).LoadAsync(cancellationToken);

        var resolvedName = request.Name?.Trim();
        var resolvedDescription = request.Description?.Trim();
        var resolvedExercises = request.Exercises?.ToList();

        var (validationError, exerciseMap) = await ValidateProgramInputAsync(resolvedName, resolvedExercises, program.OwnerUid, db, cancellationToken);
        if (validationError is not null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse(validationError));
        }

        var now = timeProvider.GetUtcNow();
        var nextVersionNumber = program.CurrentVersionNumber + 1;
        var nextVersionId = Guid.NewGuid();

        var newVersion = BuildProgramVersion(
            nextVersionId,
            program.Id,
            nextVersionNumber,
            resolvedName!,
            resolvedDescription,
            resolvedExercises!,
            now);

        program.Name = resolvedName!;
        program.Description = resolvedDescription;
        program.CurrentVersionNumber = nextVersionNumber;
        program.CurrentVersionId = nextVersionId;
        program.UpdatedAtUtc = now;

        db.ProgramVersions.Add(newVersion);
        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        var detail = BuildProgramDetailResponse(program, newVersion, exerciseMap);
        return TypedResults.Ok(detail);
    }

    private static async Task<Results<NoContent, NotFound<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> ArchiveProgramAsync(
        Guid programId,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        var program = await db.LockTrainingProgramAsync(programId, cancellationToken);

        if (program is null || program.IsArchived)
        {
            return TypedResults.NotFound(new ApiErrorResponse("Program not found."));
        }

        if (!principal.IsOwner(program.OwnerUid))
        {
            return ForbiddenResult();
        }

        program.IsArchived = true;
        program.PublishedVersionId = null;
        program.UpdatedAtUtc = timeProvider.GetUtcNow();
        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        return TypedResults.NoContent();
    }

    private static async Task<(string? Error, Dictionary<string, Exercise> ExercisesById)> ValidateProgramInputAsync(
        string? name,
        IReadOnlyList<ProgramExerciseInput>? exercises,
        string ownerUid,
        GymTrackerDbContext db,
        CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(name))
        {
            return ("Program name is required.", []);
        }

        if (name.Length > 120)
        {
            return ("Program name must not exceed 120 characters.", []);
        }

        if (exercises is null || exercises.Count == 0)
        {
            return ("A program must contain at least one exercise.", []);
        }

        if (exercises.Count > 30)
        {
            return ("A program must not exceed 30 exercises.", []);
        }

        var requestedIds = exercises
            .Select(e => e.ExerciseId?.Trim() ?? string.Empty)
            .Where(id => !string.IsNullOrWhiteSpace(id))
            .Distinct(StringComparer.Ordinal)
            .ToList();

        var catalogExercises = await db.Exercises
            .AsNoTracking()
            .Where(e => requestedIds.Contains(e.Id) && (e.OwnerUid == null || e.OwnerUid == ownerUid))
            .ToDictionaryAsync(e => e.Id, StringComparer.Ordinal, cancellationToken);

        return (ValidateProgramExercises(exercises, catalogExercises), catalogExercises);
    }

    internal static string? ValidateProgramExercises(
        IReadOnlyList<ProgramExerciseInput> exercises,
        IReadOnlyDictionary<string, Exercise> catalogExercises)
    {
        for (var i = 0; i < exercises.Count; i++)
        {
            var item = exercises[i];
            var exerciseId = item.ExerciseId?.Trim() ?? string.Empty;
            if (string.IsNullOrWhiteSpace(exerciseId) || !catalogExercises.TryGetValue(exerciseId, out var catalogExercise))
            {
                return $"Exercise '{exerciseId}' at position {i + 1} is not in the reviewed catalogue.";
            }

            if (item.TargetSets <= 0 || item.TargetSets > 50)
            {
                return $"Target sets for '{catalogExercise.Name}' must be between 1 and 50.";
            }

            if (item.TargetReps <= 0 || item.TargetReps > 500)
            {
                return $"Target repetitions for '{catalogExercise.Name}' must be between 1 and 500.";
            }

            if (item.TargetLoadKg is < 0 or > 1000)
            {
                return $"Target load (kg) for '{catalogExercise.Name}' must be between 0 and 1000.";
            }

            if (item.RestSeconds is < 0 or > 3600)
            {
                return $"Rest seconds for '{catalogExercise.Name}' must be between 0 and 3600.";
            }
        }

        return null;
    }

    private static ProgramVersion BuildProgramVersion(
        Guid versionId,
        Guid programId,
        int versionNumber,
        string name,
        string? description,
        IReadOnlyList<ProgramExerciseInput> exercises,
        DateTimeOffset createdAtUtc)
    {
        var items = exercises.Select((item, index) => new ProgramVersionExercise
        {
            Id = Guid.NewGuid(),
            ProgramVersionId = versionId,
            ExerciseId = item.ExerciseId.Trim(),
            DisplayOrder = index + 1,
            TargetSets = item.TargetSets,
            TargetReps = item.TargetReps,
            TargetLoadKg = item.TargetLoadKg,
            RestSeconds = item.RestSeconds
        }).ToList();

        return new ProgramVersion
        {
            Id = versionId,
            ProgramId = programId,
            VersionNumber = versionNumber,
            Name = name,
            Description = description,
            CreatedAtUtc = createdAtUtc,
            Exercises = items
        };
    }

    private static ProgramDetailResponse BuildProgramDetailResponse(
        TrainingProgram program,
        ProgramVersion currentVersion,
        IReadOnlyDictionary<string, Exercise> exerciseMap)
    {
        var currentVersionDto = new ProgramVersionResponse(
            currentVersion.Id,
            currentVersion.ProgramId,
            currentVersion.VersionNumber,
            currentVersion.Name,
            currentVersion.Description,
            currentVersion.CreatedAtUtc,
            currentVersion.Exercises
                .OrderBy(e => e.DisplayOrder)
                .Select(e =>
                {
                    exerciseMap.TryGetValue(e.ExerciseId, out var ex);
                    return new ProgramExerciseSnapshotDto(
                        e.ExerciseId,
                        ex?.Name ?? e.ExerciseId,
                        ex?.PrimaryMuscleGroup ?? string.Empty,
                        ex?.Category ?? "Resistance",
                        e.DisplayOrder,
                        e.TargetSets,
                        e.TargetReps,
                        e.TargetLoadKg,
                        e.RestSeconds,
                        ExerciseTargets.Find(ex?.PrimaryTargetId));
                })
                .ToList());

        var versionInfos = program.Versions
            .OrderBy(v => v.VersionNumber)
            .Select(v => new ProgramVersionHeaderDto(v.Id, v.VersionNumber, v.Name, v.CreatedAtUtc))
            .ToList();

        return new ProgramDetailResponse(
            program.Id,
            program.OwnerUid,
            program.Name,
            program.Description,
            program.SourceTemplateId,
            program.CurrentVersionNumber,
            program.CurrentVersionId,
            program.CreatedAtUtc,
            program.UpdatedAtUtc,
            currentVersionDto,
            versionInfos);
    }

    private static ProgramDetailResponse ToProgramDetailResponse(
        TrainingProgram program,
        ProgramVersion currentVersion)
    {
        var currentVersionDto = ToProgramVersionResponse(currentVersion);
        var versionInfos = program.Versions
            .OrderBy(v => v.VersionNumber)
            .Select(v => new ProgramVersionHeaderDto(v.Id, v.VersionNumber, v.Name, v.CreatedAtUtc))
            .ToList();

        return new ProgramDetailResponse(
            program.Id,
            program.OwnerUid,
            program.Name,
            program.Description,
            program.SourceTemplateId,
            program.CurrentVersionNumber,
            program.CurrentVersionId,
            program.CreatedAtUtc,
            program.UpdatedAtUtc,
            currentVersionDto,
            versionInfos);
    }

    private static ProgramVersionResponse ToProgramVersionResponse(ProgramVersion version) =>
        new(
            version.Id,
            version.ProgramId,
            version.VersionNumber,
            version.Name,
            version.Description,
            version.CreatedAtUtc,
            version.Exercises
                .OrderBy(e => e.DisplayOrder)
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
                .ToList());

    private static JsonHttpResult<ApiErrorResponse> ForbiddenResult() =>
        TypedResults.Json(
            new ApiErrorResponse("You do not have permission to access another user's resource."),
            statusCode: StatusCodes.Status403Forbidden);
}

public sealed record ExerciseDto(
    string Id,
    string Name,
    string PrimaryMuscleGroup,
    string Category,
    string DefaultEquipment,
    string Description,
    string[]? PrimaryMuscles = null,
    string[]? SecondaryMuscles = null,
    string? Difficulty = null,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] string[]? Instructions = null,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] string? Force = null,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] string? Mechanic = null,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] string? Source = null,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] string? SourceId = null,
    ExerciseTarget? PrimaryTarget = null,
    string[]? SecondaryTargetIds = null,
    bool IsSelectable = true,
    bool IsCustom = false);

public sealed record CreateCustomExerciseRequest(
    string Name,
    string Category,
    string PrimaryTargetId,
    bool Confirmed,
    string? DefaultEquipment = null);

public sealed record ProgramTemplateDto(
    string Id,
    string Name,
    string Description,
    string RecommendedExperienceLevel,
    IReadOnlyList<ProgramExerciseSnapshotDto> Exercises);

public sealed record ProgramExerciseInput(
    string ExerciseId,
    int TargetSets,
    int TargetReps,
    decimal? TargetLoadKg,
    int? RestSeconds);

public sealed record UpsertProgramRequest(
    string? Name,
    string? Description,
    string? TemplateId,
    IReadOnlyList<ProgramExerciseInput>? Exercises,
    Guid? ClientProgramId = null,
    Guid? CoachConversationId = null);

public sealed record ProgramExerciseSnapshotDto(
    string ExerciseId,
    string ExerciseName,
    string PrimaryMuscleGroup,
    string Category,
    int DisplayOrder,
    int TargetSets,
    int TargetReps,
    decimal? TargetLoadKg,
    int? RestSeconds,
    ExerciseTarget? PrimaryTarget = null);

public sealed record ProgramVersionHeaderDto(
    Guid VersionId,
    int VersionNumber,
    string Name,
    DateTimeOffset CreatedAtUtc);

public sealed record ProgramVersionResponse(
    Guid VersionId,
    Guid ProgramId,
    int VersionNumber,
    string Name,
    string? Description,
    DateTimeOffset CreatedAtUtc,
    IReadOnlyList<ProgramExerciseSnapshotDto> Exercises);

public sealed record ProgramSummaryResponse(
    Guid Id,
    string OwnerUid,
    string Name,
    string? Description,
    string? SourceTemplateId,
    int CurrentVersionNumber,
    Guid CurrentVersionId,
    DateTimeOffset CreatedAtUtc,
    DateTimeOffset UpdatedAtUtc);

public sealed record ProgramDetailResponse(
    Guid Id,
    string OwnerUid,
    string Name,
    string? Description,
    string? SourceTemplateId,
    int CurrentVersionNumber,
    Guid CurrentVersionId,
    DateTimeOffset CreatedAtUtc,
    DateTimeOffset UpdatedAtUtc,
    ProgramVersionResponse CurrentVersion,
    IReadOnlyList<ProgramVersionHeaderDto> Versions);
