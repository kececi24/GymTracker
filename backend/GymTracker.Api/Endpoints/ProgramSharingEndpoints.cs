using System.Security.Claims;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;

namespace GymTracker.Api.Endpoints;

public static class ProgramSharingEndpoints
{
    private const int DefaultPageSize = 20;
    private const int MaximumPageSize = 50;

    public static IEndpointRouteBuilder MapProgramSharingEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api").RequireAuthorization();

        group.MapPut("/programs/{programId:guid}/publication", SetProgramPublicationAsync)
            .WithName("SetProgramPublication")
            .WithSummary("Publish or unpublish an owned active program version for authenticated trainees");

        group.MapGet("/shared-programs", ListPublishedProgramsAsync)
            .WithName("ListPublishedPrograms")
            .WithSummary("Browse published program titles with stable, bounded keyset pagination");

        group.MapGet("/shared-programs/{programId:guid}", GetPublishedProgramAsync)
            .WithName("GetPublishedProgram")
            .WithSummary("Get the title and structured exercise targets for a published program");

        group.MapPost("/shared-programs/{programId:guid}/imports", ImportPublishedProgramAsync)
            .WithName("ImportPublishedProgram")
            .WithSummary("Create an independent version-one copy of a published program")
            .Produces<ApiErrorResponse>(StatusCodes.Status400BadRequest)
            .Produces<ApiErrorResponse>(StatusCodes.Status409Conflict);

        return app;
    }

    private static async Task<Results<Ok<ProgramPublicationResponse>, BadRequest<ApiErrorResponse>,
        NotFound<ApiErrorResponse>, Conflict<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> SetProgramPublicationAsync(
        Guid programId,
        ProgramPublicationRequest request,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        if (request.Published is null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse("The published field is required."));
        }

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

        if (request.Published.Value)
        {
            // The already published version stays accepted so a retry after a lost response succeeds.
            if (request.VersionId is Guid previewed && previewed != program.CurrentVersionId &&
                previewed != program.PublishedVersionId)
            {
                return TypedResults.Conflict(new ApiErrorResponse(
                    "This program changed after you previewed it. Review the latest version, then try again."));
            }

            var versionId = request.VersionId ?? program.CurrentVersionId;
            var containsCustomExercise = await db.ProgramVersionExercises
                .AsNoTracking()
                .Where(item => item.ProgramVersionId == versionId)
                .Join(db.Exercises.AsNoTracking(), item => item.ExerciseId, ex => ex.Id, (_, ex) => ex.OwnerUid)
                .AnyAsync(ownerUid => ownerUid != null, cancellationToken);
            if (containsCustomExercise)
            {
                return TypedResults.BadRequest(new ApiErrorResponse(
                    "Programs containing owner-scoped custom exercises cannot be published publicly."));
            }

            if (!await db.AcceptedCommunityTermsAsync(program.OwnerUid, cancellationToken))
                return TypedResults.Json(new ApiErrorResponse("Accept the current community terms before publishing."),
                    statusCode: StatusCodes.Status428PreconditionRequired);

            // Without an explicit version, a retry of publish must preserve the version that was intentionally shared.
            if (program.PublishedVersionId is null || (request.VersionId is not null && program.PublishedVersionId != versionId))
            {
                program.PublishedVersionId = versionId;
                program.UpdatedAtUtc = timeProvider.GetUtcNow();
                await db.SaveChangesAsync(cancellationToken);
            }
        }
        else if (program.PublishedVersionId is not null)
        {
            program.PublishedVersionId = null;
            program.UpdatedAtUtc = timeProvider.GetUtcNow();
            await db.SaveChangesAsync(cancellationToken);
        }

        await transaction.CommitAsync(cancellationToken);
        return TypedResults.Ok(new ProgramPublicationResponse(program.Id, program.PublishedVersionId is not null));
    }

    private static async Task<Results<Ok<SharedProgramPageResponse>, BadRequest<ApiErrorResponse>>> ListPublishedProgramsAsync(
        int? pageSize,
        Guid? afterId,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        CancellationToken cancellationToken)
    {
        var size = pageSize ?? DefaultPageSize;
        if (size < 1 || size > MaximumPageSize)
        {
            return TypedResults.BadRequest(new ApiErrorResponse($"pageSize must be between 1 and {MaximumPageSize}."));
        }

        var hidden = db.HiddenPeers(principal.GetFirebaseUid()!);
        var query = from program in db.TrainingPrograms.AsNoTracking()
                    join version in db.ProgramVersions.AsNoTracking()
                        on program.PublishedVersionId equals (Guid?)version.Id
                    where !hidden.Contains(program.OwnerUid) && !program.IsArchived && program.PublishedVersionId != null && version.ProgramId == program.Id
                    select new { program.Id, Title = version.Name };

        if (afterId is not null)
        {
            var cursor = afterId.Value;
            query = query.Where(item => item.Id > cursor);
        }

        var rows = await query
            .OrderBy(item => item.Id)
            .Take(size + 1)
            .ToListAsync(cancellationToken);

        var hasMore = rows.Count > size;
        if (hasMore)
        {
            rows.RemoveAt(rows.Count - 1);
        }

        var items = rows.Select(item => new SharedProgramSummaryResponse(item.Id, item.Title)).ToList();
        Guid? nextCursor = hasMore && items.Count > 0 ? items[^1].Id : null;
        return TypedResults.Ok(new SharedProgramPageResponse(items, nextCursor));
    }

    private static async Task<Results<Ok<SharedProgramResponse>, NotFound<ApiErrorResponse>>> GetPublishedProgramAsync(
        Guid programId,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        CancellationToken cancellationToken)
    {
        var hidden = db.HiddenPeers(principal.GetFirebaseUid()!);
        var version = await db.ProgramVersions.AsNoTracking()
            .Include(item => item.Exercises)
            .ThenInclude(item => item.Exercise)
            .SingleOrDefaultAsync(item => item.ProgramId == programId && item.Program != null &&
                !hidden.Contains(item.Program.OwnerUid) && !item.Program.IsArchived && item.Program.PublishedVersionId == item.Id, cancellationToken);

        if (version is null)
        {
            return TypedResults.NotFound(new ApiErrorResponse("Published program not found."));
        }

        return TypedResults.Ok(ToSharedProgramResponse(programId, version));
    }

    private static async Task<Results<Created<ProgramImportResponse>, Ok<ProgramImportResponse>,
        BadRequest<ApiErrorResponse>, NotFound<ApiErrorResponse>, Conflict<ApiErrorResponse>>> ImportPublishedProgramAsync(
        Guid programId,
        [FromHeader(Name = "Idempotency-Key")] string idempotencyKeyHeader,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider timeProvider,
        CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        if (!Guid.TryParse(idempotencyKeyHeader?.Trim(), out var parsedKey))
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Idempotency-Key must be a UUID."));
        }

        var idempotencyKey = parsedKey.ToString("D");
        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await AcquireImportKeyLockAsync(db, uid, idempotencyKey, cancellationToken);

        var previousOperation = await db.ProgramImportOperations.AsNoTracking()
            .SingleOrDefaultAsync(item => item.OwnerUid == uid && item.IdempotencyKey == idempotencyKey,
                cancellationToken);
        if (previousOperation is not null)
        {
            if (previousOperation.SourceProgramId != programId)
            {
                return TypedResults.Conflict(new ApiErrorResponse(
                    "This Idempotency-Key was already used for a different program."));
            }

            await transaction.CommitAsync(cancellationToken);
            return TypedResults.Ok(new ProgramImportResponse(previousOperation.ImportedProgramId, Replayed: true));
        }

        var source = await db.LockTrainingProgramAsync(programId, cancellationToken);
        if (source is null || source.IsArchived || source.PublishedVersionId is null)
        {
            return TypedResults.NotFound(new ApiErrorResponse("Published program not found."));
        }
        // Serialize the final visibility check and the grant of an independent copy with blocks.
        await db.LockCommunityPairAsync(uid, source.OwnerUid, cancellationToken);
        if (await db.HiddenPeers(uid).ContainsAsync(source.OwnerUid, cancellationToken))
        {
            return TypedResults.NotFound(new ApiErrorResponse("Published program not found."));
        }

        var publishedVersion = await db.ProgramVersions.AsNoTracking()
            .Include(item => item.Exercises)
            .SingleOrDefaultAsync(item => item.Id == source.PublishedVersionId.Value && item.ProgramId == source.Id,
                cancellationToken);
        if (publishedVersion is null)
        {
            return TypedResults.NotFound(new ApiErrorResponse("Published program not found."));
        }

        var now = timeProvider.GetUtcNow();
        await UserAccountPersistence.EnsureExistsAsync(db, principal, now, cancellationToken);

        var importedProgramId = Guid.NewGuid();
        var importedVersionId = Guid.NewGuid();
        var importedVersion = new ProgramVersion
        {
            Id = importedVersionId,
            ProgramId = importedProgramId,
            VersionNumber = 1,
            Name = publishedVersion.Name,
            Description = null,
            CreatedAtUtc = now,
            Exercises = publishedVersion.Exercises
                .OrderBy(item => item.DisplayOrder)
                .Select(item => new ProgramVersionExercise
                {
                    Id = Guid.NewGuid(),
                    ProgramVersionId = importedVersionId,
                    ExerciseId = item.ExerciseId,
                    DisplayOrder = item.DisplayOrder,
                    TargetSets = item.TargetSets,
                    TargetReps = item.TargetReps,
                    TargetLoadKg = item.TargetLoadKg,
                    RestSeconds = item.RestSeconds
                })
                .ToList()
        };

        var importedProgram = new TrainingProgram
        {
            Id = importedProgramId,
            OwnerUid = uid,
            Name = publishedVersion.Name,
            Description = null,
            SourceTemplateId = null,
            CurrentVersionNumber = 1,
            CurrentVersionId = importedVersionId,
            PublishedVersionId = null,
            IsArchived = false,
            CreatedAtUtc = now,
            UpdatedAtUtc = now,
            Versions = [importedVersion]
        };

        db.TrainingPrograms.Add(importedProgram);
        db.ProgramImportOperations.Add(new ProgramImportOperation
        {
            OwnerUid = uid,
            IdempotencyKey = idempotencyKey,
            SourceProgramId = source.Id,
            ImportedProgramId = importedProgramId,
            CreatedAtUtc = now
        });
        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        return TypedResults.Created($"/api/programs/{importedProgramId}",
            new ProgramImportResponse(importedProgramId, Replayed: false));
    }

    private static async Task AcquireImportKeyLockAsync(
        GymTrackerDbContext db,
        string ownerUid,
        string idempotencyKey,
        CancellationToken cancellationToken)
    {
        var currentTransaction = db.Database.CurrentTransaction
            ?? throw new InvalidOperationException("Import idempotency locking requires an active transaction.");
        var command = db.Database.GetDbConnection().CreateCommand();
        command.Transaction = currentTransaction.GetDbTransaction();
        command.CommandText = "SELECT pg_advisory_xact_lock(hashtextextended(@lock_key, 0))";
        var lockKey = command.CreateParameter();
        lockKey.ParameterName = "lock_key";
        lockKey.Value = $"gymtracker:program-import:{ownerUid}:{idempotencyKey}";
        command.Parameters.Add(lockKey);

        await using (command)
        {
            await command.ExecuteScalarAsync(cancellationToken);
        }
    }

    private static SharedProgramResponse ToSharedProgramResponse(Guid programId, ProgramVersion version) =>
        new(programId, version.Name, version.Exercises
            .OrderBy(item => item.DisplayOrder)
            .Select(item => new SharedProgramExerciseResponse(
                item.ExerciseId,
                item.Exercise?.Name ?? item.ExerciseId,
                item.DisplayOrder,
                item.TargetSets,
                item.TargetReps,
                item.TargetLoadKg,
                item.RestSeconds))
            .ToList());

    private static JsonHttpResult<ApiErrorResponse> ForbiddenResult() =>
        TypedResults.Json(
            new ApiErrorResponse("You do not have permission to publish another user's program."),
            statusCode: StatusCodes.Status403Forbidden);
}

public sealed record ProgramPublicationRequest(bool? Published, Guid? VersionId = null);

public sealed record ProgramPublicationResponse(Guid ProgramId, bool Published);

public sealed record SharedProgramSummaryResponse(Guid Id, string Title);

public sealed record SharedProgramPageResponse(
    IReadOnlyList<SharedProgramSummaryResponse> Items,
    Guid? NextCursor);

public sealed record SharedProgramResponse(
    Guid Id,
    string Title,
    IReadOnlyList<SharedProgramExerciseResponse> Exercises);

public sealed record SharedProgramExerciseResponse(
    string ExerciseId,
    string ExerciseName,
    int DisplayOrder,
    int TargetSets,
    int TargetReps,
    decimal? TargetLoadKg,
    int? RestSeconds);

public sealed record ProgramImportResponse(Guid ProgramId, bool Replayed);
