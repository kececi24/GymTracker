using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.ModelBinding;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Endpoints;

public static class WorkoutEndpoints
{
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);

    public static IEndpointRouteBuilder MapWorkoutEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/workouts").RequireAuthorization();
        group.MapGet("", ListAsync).WithName("ListWorkouts")
            .WithSummary("List the authenticated user's workout records, newest first");
        group.MapPost("", CreateAsync).WithName("CreateWorkout")
            .WithSummary("Create a workout and its ordered sets atomically; loads are in kilograms");
        group.MapGet("/{workoutId:guid}", GetAsync).WithName("GetWorkout")
            .WithSummary("Get an owned workout and its sets");
        group.MapPut("/{workoutId:guid}", UpdateAsync).WithName("UpdateWorkout")
            .WithSummary("Replace an owned workout and its complete ordered set list atomically");
        group.MapDelete("/{workoutId:guid}", DeleteAsync).WithName("DeleteWorkout")
            .WithSummary("Delete an owned workout and its sets");
        return app;
    }

    private static async Task<Ok<IReadOnlyList<WorkoutResponse>>> ListAsync(
        ClaimsPrincipal principal, GymTrackerDbContext db, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var records = await db.WorkoutRecords.AsNoTracking().Include(w => w.Sets)
            .Where(w => w.OwnerUid == uid)
            .OrderByDescending(w => w.PerformedAtUtc).ThenBy(w => w.Id)
            .ToListAsync(cancellationToken);
        return TypedResults.Ok<IReadOnlyList<WorkoutResponse>>(records.Select(ToResponse).ToList());
    }

    private static async Task<Results<Ok<WorkoutResponse>, NotFound<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> GetAsync(
        Guid workoutId, ClaimsPrincipal principal, GymTrackerDbContext db, CancellationToken cancellationToken)
    {
        var record = await db.WorkoutRecords.AsNoTracking().Include(w => w.Sets)
            .SingleOrDefaultAsync(w => w.Id == workoutId, cancellationToken);
        if (record is null)
        {
            return TypedResults.NotFound(new ApiErrorResponse("Workout not found."));
        }
        if (!principal.IsOwner(record.OwnerUid))
        {
            return ForbiddenResult();
        }
        return TypedResults.Ok(ToResponse(record));
    }

    private static async Task<Results<Created<WorkoutResponse>, BadRequest<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> CreateAsync(
        UpsertWorkoutRequest request, ClaimsPrincipal principal, GymTrackerDbContext db,
        TimeProvider timeProvider, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        if (request.OperationId == Guid.Empty)
        {
            return TypedResults.BadRequest(new ApiErrorResponse("A non-empty operationId is required."));
        }
        var requestHash = ComputeRequestHash("POST", null, request);
        var priorOperation = await FindOperationAsync(uid, request.OperationId, db, cancellationToken);
        if (priorOperation is not null)
        {
            return ReplayCreate(priorOperation, requestHash);
        }

        var error = await ValidateAsync(request, uid, db, cancellationToken);
        if (error is not null)
        {
            return error.Status == StatusCodes.Status403Forbidden
                ? ForbiddenResult()
                : TypedResults.BadRequest(new ApiErrorResponse(error.Message));
        }

        var now = timeProvider.GetUtcNow();
        var record = new WorkoutRecord
        {
            Id = Guid.NewGuid(),
            OwnerUid = uid,
            PerformedAtUtc = request.PerformedAtUtc.ToUniversalTime(),
            ProgramVersionId = request.ProgramVersionId,
            CreatedAtUtc = now,
            UpdatedAtUtc = now
        };
        record.Sets = request.Sets!.Select((set, index) => NewSet(record.Id, index + 1, set)).ToList();

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await UserAccountPersistence.EnsureExistsAsync(db, principal, now, cancellationToken);
        db.WorkoutRecords.Add(record);
        if (request.ScheduledSessionId is Guid sessionId)
        {
            var scheduled = await db.ScheduledSessions.SingleAsync(s => s.Id == sessionId && s.OwnerUid == uid, cancellationToken);
            scheduled.CompletedWorkoutId = record.Id;
        }
        var response = ToResponse(record);
        db.WorkoutSyncOperations.Add(NewOperation(uid, request.OperationId, requestHash,
            record.Id, StatusCodes.Status201Created, response, now));
        try
        {
            // The workout, sets and replay receipt commit atomically.
            await db.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException)
        {
            await transaction.RollbackAsync(cancellationToken);
            db.ChangeTracker.Clear();
            var racedOperation = await FindOperationAsync(uid, request.OperationId, db, cancellationToken);
            if (racedOperation is null)
            {
                throw;
            }
            return ReplayCreate(racedOperation, requestHash);
        }
        await transaction.CommitAsync(cancellationToken);
        return TypedResults.Created($"/api/workouts/{record.Id}", response);
    }

    private static async Task<Results<Ok<WorkoutResponse>, BadRequest<ApiErrorResponse>, NotFound<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> UpdateAsync(
        Guid workoutId, UpsertWorkoutRequest request, ClaimsPrincipal principal, GymTrackerDbContext db,
        TimeProvider timeProvider, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        if (request.OperationId == Guid.Empty)
        {
            return TypedResults.BadRequest(new ApiErrorResponse("A non-empty operationId is required."));
        }
        var requestHash = ComputeRequestHash("PUT", workoutId, request);
        var priorOperation = await FindOperationAsync(uid, request.OperationId, db, cancellationToken);
        if (priorOperation is not null)
        {
            return ReplayUpdate(priorOperation, requestHash);
        }

        var record = await db.WorkoutRecords.Include(w => w.Sets)
            .SingleOrDefaultAsync(w => w.Id == workoutId, cancellationToken);
        if (record is null)
        {
            return TypedResults.NotFound(new ApiErrorResponse("Workout not found."));
        }
        if (!principal.IsOwner(record.OwnerUid))
        {
            return ForbiddenResult();
        }
        var error = await ValidateAsync(request, uid, db, cancellationToken);
        if (error is not null)
        {
            return error.Status == StatusCodes.Status403Forbidden
                ? ForbiddenResult()
                : TypedResults.BadRequest(new ApiErrorResponse(error.Message));
        }

        record.PerformedAtUtc = request.PerformedAtUtc.ToUniversalTime();
        record.ProgramVersionId = request.ProgramVersionId;
        record.UpdatedAtUtc = timeProvider.GetUtcNow();
        var oldSets = record.Sets.OrderBy(s => s.DisplayOrder).ToList();
        for (var index = 0; index < request.Sets!.Count; index++)
        {
            var input = request.Sets[index];
            if (index < oldSets.Count)
            {
                oldSets[index].ExerciseId = input.ExerciseId.Trim();
                oldSets[index].Repetitions = input.Repetitions;
                oldSets[index].LoadKg = input.LoadKg;
            }
            else
            {
                var added = NewSet(record.Id, index + 1, input);
                record.Sets.Add(added);
                db.WorkoutSets.Add(added);
            }
        }
        foreach (var removed in oldSets.Skip(request.Sets.Count))
        {
            record.Sets.Remove(removed);
            db.WorkoutSets.Remove(removed);
        }
        var response = ToResponse(record);
        db.WorkoutSyncOperations.Add(NewOperation(uid, request.OperationId, requestHash,
            record.Id, StatusCodes.Status200OK, response, record.UpdatedAtUtc));
        try
        {
            // The edited record, replacement set list and replay receipt commit atomically.
            await db.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException)
        {
            var racedOperation = await FindOperationAsync(uid, request.OperationId, db, cancellationToken);
            if (racedOperation is null)
            {
                throw;
            }
            return ReplayUpdate(racedOperation, requestHash);
        }
        return TypedResults.Ok(response);
    }

    private static async Task<Results<NoContent, BadRequest<ApiErrorResponse>, NotFound<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>>> DeleteAsync(
        Guid workoutId, [FromBody(EmptyBodyBehavior = EmptyBodyBehavior.Allow)] DeleteWorkoutRequest? request,
        ClaimsPrincipal principal, GymTrackerDbContext db, TimeProvider timeProvider, CancellationToken cancellationToken)
    {
        // Older clients send a bodyless DELETE. Queued clients send the same key on each retry.
        if (request?.OperationId == Guid.Empty)
        {
            return TypedResults.BadRequest(new ApiErrorResponse("A non-empty operationId is required."));
        }
        var uid = principal.GetFirebaseUid()!;
        var record = await db.WorkoutRecords.SingleOrDefaultAsync(w => w.Id == workoutId, cancellationToken);
        if (request is not null)
        {
            var prior = await FindOperationAsync(uid, request.OperationId, db, cancellationToken);
            if (prior is not null)
            {
                return ReplayDelete(prior, workoutId);
            }
        }
        if (record is null)
        {
            return TypedResults.NotFound(new ApiErrorResponse("Workout not found."));
        }
        if (!principal.IsOwner(record.OwnerUid))
        {
            return ForbiddenResult();
        }

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.ScheduledSessions.Where(s => s.OwnerUid == uid && s.CompletedWorkoutId == workoutId)
            .ExecuteUpdateAsync(s => s.SetProperty(x => x.CompletedWorkoutId, (Guid?)null), cancellationToken);
        db.WorkoutRecords.Remove(record);
        if (request is not null)
        {
            var hash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes($"DELETE:{workoutId:D}")));
            db.WorkoutSyncOperations.Add(NewOperation(uid, request.OperationId, hash, workoutId,
                StatusCodes.Status204NoContent, null, timeProvider.GetUtcNow()));
        }
        try
        {
            await db.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException ex) when (request is not null)
        {
            await transaction.RollbackAsync(cancellationToken);
            db.ChangeTracker.Clear();
            var raced = await FindOperationAsync(uid, request.OperationId, db, cancellationToken);
            if (raced is not null)
            {
                return ReplayDelete(raced, workoutId);
            }
            if (ex is DbUpdateConcurrencyException && !await db.WorkoutRecords.AnyAsync(w => w.Id == workoutId, cancellationToken))
            {
                return TypedResults.NotFound(new ApiErrorResponse("Workout not found."));
            }
            throw;
        }
        await transaction.CommitAsync(cancellationToken);
        return TypedResults.NoContent();
    }

    private static Results<NoContent, BadRequest<ApiErrorResponse>, NotFound<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>> ReplayDelete(
        WorkoutSyncOperation operation, Guid workoutId) =>
        operation.ResponseStatusCode == StatusCodes.Status204NoContent && operation.WorkoutId == workoutId
            ? TypedResults.NoContent()
            : OperationConflict();

    private static async Task<ValidationError?> ValidateAsync(
        UpsertWorkoutRequest request, string uid, GymTrackerDbContext db, CancellationToken cancellationToken)
    {
        if (request.PerformedAtUtc == default)
        {
            return new("Workout time is required.");
        }
        if (request.Sets is null || request.Sets.Count == 0 || request.Sets.Count > 1500)
        {
            return new("A workout must contain between 1 and 1500 sets.");
        }
        if (request.Sets.Any(s => s is null || string.IsNullOrWhiteSpace(s.ExerciseId)
            || s.Repetitions is <= 0 or > 500 || s.LoadKg is < 0 or > 1000
            || (s.LoadKg.HasValue && decimal.Round(s.LoadKg.Value, 2) != s.LoadKg.Value)))
        {
            return new("Each set requires a catalogue exercise, 1–500 repetitions and an optional load of 0–1000 kg with at most two decimal places.");
        }
        var ids = request.Sets.Select(s => s.ExerciseId.Trim()).Distinct().ToList();
        if (await db.Exercises.CountAsync(e => ids.Contains(e.Id) && (e.OwnerUid == null || e.OwnerUid == uid), cancellationToken) != ids.Count)
        {
            return new("A referenced exercise is not in the reviewed catalogue or your custom exercises.");
        }
        if (request.ProgramVersionId is Guid versionId)
        {
            var version = await db.ProgramVersions.AsNoTracking()
                .Where(v => v.Id == versionId).Select(v => new { v.Program!.OwnerUid })
                .SingleOrDefaultAsync(cancellationToken);
            if (version is null)
            {
                return new("Program version not found.");
            }
            if (version.OwnerUid != uid)
            {
                return new("You do not have permission to access another user's resource.", StatusCodes.Status403Forbidden);
            }
        }
        if (request.ScheduledSessionId is Guid sessionId)
        {
            var session = await db.ScheduledSessions.AsNoTracking()
                .SingleOrDefaultAsync(s => s.Id == sessionId, cancellationToken);
            if (session is null || session.CancelledAtUtc is not null || session.CompletedWorkoutId is not null)
                return new("Scheduled session is not active.");
            if (session.OwnerUid != uid)
                return new("You do not have permission to access another user's resource.", StatusCodes.Status403Forbidden);
            if (session.ProgramVersionId != request.ProgramVersionId)
                return new("Workout program must match the scheduled session.");
        }
        return null;
    }

    private static WorkoutSet NewSet(Guid workoutId, int order, WorkoutSetInput input) => new()
    {
        Id = Guid.NewGuid(),
        WorkoutId = workoutId,
        DisplayOrder = order,
        ExerciseId = input.ExerciseId.Trim(),
        Repetitions = input.Repetitions,
        LoadKg = input.LoadKg
    };

    private static WorkoutResponse ToResponse(WorkoutRecord record) => new(
        record.Id, record.PerformedAtUtc, record.ProgramVersionId,
        record.Sets.OrderBy(s => s.DisplayOrder)
            .Select(s => new WorkoutSetInput(s.ExerciseId, s.Repetitions, s.LoadKg)).ToList());

    private static string ComputeRequestHash(string method, Guid? workoutId, UpsertWorkoutRequest request)
    {
        var canonical = JsonSerializer.Serialize(new
        {
            Method = method,
            WorkoutId = workoutId,
            request.PerformedAtUtc,
            request.ProgramVersionId,
            request.ScheduledSessionId,
            Sets = request.Sets?.Select(s => s is null
                ? null
                : new { ExerciseId = s.ExerciseId?.Trim(), s.Repetitions, s.LoadKg })
        }, JsonOptions);
        return Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(canonical)));
    }

    private static WorkoutSyncOperation NewOperation(
        string uid, Guid operationId, string requestHash, Guid workoutId, int statusCode,
        WorkoutResponse? response, DateTimeOffset createdAtUtc) => new()
        {
            OwnerUid = uid,
            OperationId = operationId,
            RequestHash = requestHash,
            WorkoutId = workoutId,
            ResponseStatusCode = statusCode,
            ResponseJson = JsonSerializer.Serialize(response, JsonOptions),
            CreatedAtUtc = createdAtUtc
        };

    private static Task<WorkoutSyncOperation?> FindOperationAsync(
        string uid, Guid operationId, GymTrackerDbContext db, CancellationToken cancellationToken) =>
        db.WorkoutSyncOperations.AsNoTracking()
            .SingleOrDefaultAsync(x => x.OwnerUid == uid && x.OperationId == operationId, cancellationToken);

    private static Results<Created<WorkoutResponse>, BadRequest<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>> ReplayCreate(
        WorkoutSyncOperation operation, string requestHash)
    {
        if (!StringComparer.Ordinal.Equals(operation.RequestHash, requestHash)
            || operation.ResponseStatusCode != StatusCodes.Status201Created)
        {
            return OperationConflict();
        }
        var response = JsonSerializer.Deserialize<WorkoutResponse>(operation.ResponseJson, JsonOptions)!;
        return TypedResults.Created($"/api/workouts/{operation.WorkoutId}", response);
    }

    private static Results<Ok<WorkoutResponse>, BadRequest<ApiErrorResponse>, NotFound<ApiErrorResponse>, JsonHttpResult<ApiErrorResponse>> ReplayUpdate(
        WorkoutSyncOperation operation, string requestHash)
    {
        if (!StringComparer.Ordinal.Equals(operation.RequestHash, requestHash)
            || operation.ResponseStatusCode != StatusCodes.Status200OK)
        {
            return OperationConflict();
        }
        var response = JsonSerializer.Deserialize<WorkoutResponse>(operation.ResponseJson, JsonOptions)!;
        return TypedResults.Ok(response);
    }

    private static JsonHttpResult<ApiErrorResponse> OperationConflict() => TypedResults.Json(
        new ApiErrorResponse("This operationId was already used for a different workout write."),
        statusCode: StatusCodes.Status409Conflict);

    private static JsonHttpResult<ApiErrorResponse> ForbiddenResult() => TypedResults.Json(
        new ApiErrorResponse("You do not have permission to access another user's resource."),
        statusCode: StatusCodes.Status403Forbidden);

    private sealed record ValidationError(string Message, int Status = StatusCodes.Status400BadRequest);
}

public sealed record WorkoutSetInput(string ExerciseId, int Repetitions, decimal? LoadKg);
public sealed record UpsertWorkoutRequest(
    DateTimeOffset PerformedAtUtc, Guid? ProgramVersionId, IReadOnlyList<WorkoutSetInput>? Sets,
    Guid OperationId, Guid? ScheduledSessionId = null);
public sealed record DeleteWorkoutRequest(Guid OperationId);
public sealed record WorkoutResponse(
    Guid Id, DateTimeOffset PerformedAtUtc, Guid? ProgramVersionId, IReadOnlyList<WorkoutSetInput> Sets);
