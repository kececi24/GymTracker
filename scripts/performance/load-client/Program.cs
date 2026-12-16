using System.Collections.Concurrent;
using System.Diagnostics;
using System.Globalization;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Text.Json.Serialization;

// WBS-11.7 performance harness.
//
//   dotnet run --project scripts/performance/load-client -c Release -- seed --base-url http://127.0.0.1:8081
//   dotnet run --project scripts/performance/load-client -c Release -- run  --base-url http://127.0.0.1:8081 --output artifacts/wbs-11.7
//
// Seed creates 100 deterministic development-token accounts with a program,
// upcoming sessions, and 10,000 workout sets. Run drives 10 concurrent
// simulated users over a measured five-minute window and writes JSON/Markdown
// results. AI and sign-in endpoints are excluded, matching NFR-04.

var parsed = Options.Parse(args);
if (parsed.Mode is null)
{
    Options.PrintUsage();
    return 2;
}

using var cancellation = new CancellationTokenSource();
Console.CancelKeyPress += (_, eventArgs) =>
{
    eventArgs.Cancel = true;
    cancellation.Cancel();
};

try
{
    return parsed.Mode switch
    {
        "seed" => await SeedAsync(parsed, cancellation.Token),
        "run" => await RunAsync(parsed, cancellation.Token),
        _ => Unknown(parsed.Mode)
    };
}
catch (OperationCanceledException)
{
    Console.Error.WriteLine("Cancelled.");
    return 130;
}

static int Unknown(string mode)
{
    Console.Error.WriteLine($"Unknown mode '{mode}'.");
    Options.PrintUsage();
    return 2;
}

static async Task<int> SeedAsync(Options options, CancellationToken cancellationToken)
{
    Console.WriteLine($"Seeding {options.Users} users x {options.WorkoutsPerUser} workouts x {options.SetsPerWorkout} sets " +
        $"= {options.Users * options.WorkoutsPerUser * options.SetsPerWorkout:N0} sets at {options.BaseUrl}");
    var started = Stopwatch.StartNew();
    var completedUsers = 0;
    var skippedUsers = 0;
    var totals = new int[2];

    await Parallel.ForEachAsync(
        Enumerable.Range(0, options.Users),
        new ParallelOptions { MaxDegreeOfParallelism = options.SeedConcurrency, CancellationToken = cancellationToken },
        async (index, token) =>
        {
            var uid = Options.Uid(index);
            using var client = Options.AuthenticatedClient(options.BaseUrl, uid);
            await EnsureSessionAsync(client, token);
            await PutProfileAsync(client, uid, index, token);
            var versionId = await EnsureProgramAsync(client, uid, token);
            var existing = await ReadListAsync(client, "/api/workouts", token);
            var toCreate = Math.Max(0, options.WorkoutsPerUser - existing.Count);
            for (var workoutIndex = existing.Count; workoutIndex < options.WorkoutsPerUser; workoutIndex++)
            {
                await CreateWorkoutAsync(client, versionId, workoutIndex, options.SetsPerWorkout, token);
                Interlocked.Increment(ref totals[0]);
                Interlocked.Add(ref totals[1], options.SetsPerWorkout);
            }
            await EnsureSessionsAsync(client, versionId, options.SessionsPerUser, token);
            if (toCreate == 0)
            {
                Interlocked.Increment(ref skippedUsers);
            }
            var done = Interlocked.Increment(ref completedUsers);
            if (done % 10 == 0 || done == options.Users)
            {
                Console.WriteLine($"  seeded {done}/{options.Users} users ({skippedUsers} already complete)");
            }
        });

    started.Stop();
    Console.WriteLine($"Seed complete in {started.Elapsed.TotalSeconds:F1}s: {totals[0]} workouts, {totals[1]} sets created; " +
        $"{skippedUsers} users were already seeded.");
    return 0;
}

static async Task<int> RunAsync(Options options, CancellationToken cancellationToken)
{
    Directory.CreateDirectory(options.OutputDirectory);
    var uids = Enumerable.Range(0, options.Users).Select(Options.Uid).ToArray();
    var clients = uids.Select(uid => Options.AuthenticatedClient(options.BaseUrl, uid)).ToArray();
    var samples = new ConcurrentBag<Sample>();
    var errorCount = new long[1];

    try
    {
        Console.WriteLine($"Warm-up: {options.WarmupSeconds}s over {options.Users} users");
        await WarmUpAsync(clients, uids, cancellationToken);
        if (options.WarmupSeconds > 0)
        {
            await Task.Delay(TimeSpan.FromSeconds(options.WarmupSeconds), cancellationToken);
        }

        Console.WriteLine($"Measuring: {options.DurationSeconds}s, {options.Users} concurrent users, think time {options.ThinkTimeMs}ms");
        var workers = clients.Select((client, workerIndex) => Task.Run(async () =>
        {
            var cursor = workerIndex;
            var clock = Stopwatch.StartNew();
            while (clock.Elapsed < TimeSpan.FromSeconds(options.DurationSeconds) && !cancellationToken.IsCancellationRequested)
            {
                var endpoint = Endpoints.Mix[cursor++ % Endpoints.Mix.Count];
                var path = endpoint.Path
                    .Replace("{uid}", uids[workerIndex], StringComparison.Ordinal)
                    .Replace("{from}", DateTimeOffset.UtcNow.AddDays(-30).ToString("yyyy-MM-ddTHH:mm:ssZ", CultureInfo.InvariantCulture), StringComparison.Ordinal)
                    .Replace("{to}", DateTimeOffset.UtcNow.AddDays(30).ToString("yyyy-MM-ddTHH:mm:ssZ", CultureInfo.InvariantCulture), StringComparison.Ordinal);
                var watch = Stopwatch.StartNew();
                var status = 0;
                try
                {
                    using var response = await client.GetAsync(path, HttpCompletionOption.ResponseHeadersRead, cancellationToken);
                    status = (int)response.StatusCode;
                    await response.Content.ReadAsByteArrayAsync(cancellationToken);
                }
                catch (HttpRequestException)
                {
                    status = 0;
                }
                catch (TaskCanceledException) when (!cancellationToken.IsCancellationRequested)
                {
                    status = 0;
                }
                watch.Stop();
                samples.Add(new Sample(endpoint.Name, watch.Elapsed.TotalMilliseconds, status));
                if (status is < 200 or >= 300)
                {
                    Interlocked.Increment(ref errorCount[0]);
                }
                if (options.ThinkTimeMs > 0)
                {
                    await Task.Delay(options.ThinkTimeMs, cancellationToken);
                }
            }
        }, cancellationToken)).ToArray();

        await Task.WhenAll(workers);
    }
    finally
    {
        foreach (var client in clients)
        {
            client.Dispose();
        }
    }

    var all = samples.ToArray();
    if (all.Length == 0)
    {
        Console.Error.WriteLine("No samples were recorded.");
        return 1;
    }

    var overall = Stats.From(all.Select(sample => sample.Milliseconds));
    var perEndpoint = all
        .GroupBy(sample => sample.Endpoint, StringComparer.Ordinal)
        .OrderBy(group => group.Key, StringComparer.Ordinal)
        .Select(group => new EndpointStats(
            group.Key,
            group.Count(),
            group.Count(sample => sample.Status is < 200 or >= 300),
            Stats.From(group.Select(sample => sample.Milliseconds))))
        .ToArray();

    var total = all.Length;
    var errors = errorCount[0];
    var errorRate = (double)errors / total;
    var passed = overall.P95 <= options.TargetP95Ms && errorRate <= 0.005;
    var result = new LoadResult(
        DateTimeOffset.UtcNow,
        options.BaseUrl,
        options.Users,
        options.DurationSeconds,
        options.WarmupSeconds,
        options.ThinkTimeMs,
        options.TargetP95Ms,
        total,
        errors,
        Math.Round(errorRate, 6),
        Math.Round(total / (double)options.DurationSeconds, 2),
        overall,
        perEndpoint,
        passed,
        new HostInfo(
            Environment.MachineName,
            RuntimeInformation.OSDescription,
            RuntimeInformation.FrameworkDescription,
            Environment.ProcessorCount));

    var jsonPath = Path.Combine(options.OutputDirectory, "load-results.json");
    await File.WriteAllTextAsync(jsonPath, JsonSerializer.Serialize(result, JsonOptions.Value), cancellationToken);
    var markdownPath = Path.Combine(options.OutputDirectory, "load-report.md");
    await File.WriteAllTextAsync(markdownPath, result.ToMarkdown(), cancellationToken);

    Console.WriteLine($"Overall p95 {overall.P95:F0} ms, p50 {overall.P50:F0} ms, {total:N0} requests, " +
        $"{errors:N0} errors, {(passed ? "PASS" : "FAIL")} (target <= {options.TargetP95Ms} ms)");
    Console.WriteLine($"Wrote {jsonPath}");
    Console.WriteLine($"Wrote {markdownPath}");
    return passed ? 0 : 1;
}

static async Task WarmUpAsync(HttpClient[] clients, string[] uids, CancellationToken cancellationToken)
{
    await Parallel.ForEachAsync(Enumerable.Range(0, clients.Length), cancellationToken, async (index, token) =>
    {
        var client = clients[index];
        foreach (var endpoint in Endpoints.Mix.Take(6))
        {
            var path = endpoint.Path.Replace("{uid}", uids[index], StringComparison.Ordinal)
                .Replace("{from}", DateTimeOffset.UtcNow.AddDays(-30).ToString("yyyy-MM-ddTHH:mm:ssZ", CultureInfo.InvariantCulture), StringComparison.Ordinal)
                .Replace("{to}", DateTimeOffset.UtcNow.AddDays(30).ToString("yyyy-MM-ddTHH:mm:ssZ", CultureInfo.InvariantCulture), StringComparison.Ordinal);
            try
            {
                using var response = await client.GetAsync(path, HttpCompletionOption.ResponseHeadersRead, token);
                await response.Content.ReadAsByteArrayAsync(token);
            }
            catch (HttpRequestException)
            {
                // Warm-up failures are counted in the measurement window when they persist.
            }
        }
    });
}

static async Task EnsureSessionAsync(HttpClient client, CancellationToken cancellationToken)
{
    using var response = await client.PostAsync("/api/auth/session", null, cancellationToken);
    if (response.StatusCode != HttpStatusCode.OK)
    {
        throw new InvalidOperationException($"auth/session failed with {(int)response.StatusCode}.");
    }
}

static async Task PutProfileAsync(HttpClient client, string uid, int index, CancellationToken cancellationToken)
{
    var payload = new
    {
        displayName = $"Perf User {index:D3}",
        displayTimezone = "UTC",
        experienceLevel = "Intermediate"
    };
    using var response = await client.PutAsJsonAsync($"/api/users/{uid}/profile", payload, cancellationToken);
    if (response.StatusCode != HttpStatusCode.OK)
    {
        throw new InvalidOperationException($"profile update failed with {(int)response.StatusCode}.");
    }
}

static async Task<Guid> EnsureProgramAsync(HttpClient client, string uid, CancellationToken cancellationToken)
{
    var programs = await ReadListAsync(client, "/api/programs", cancellationToken);
    if (programs.Count > 0)
    {
        var current = programs
            .Select(item => item.TryGetProperty("currentVersionId", out var id) ? id.GetGuid() : Guid.Empty)
            .FirstOrDefault(id => id != Guid.Empty);
        if (current != Guid.Empty)
        {
            return current;
        }
    }

    using var response = await client.PostAsJsonAsync("/api/programs", new
    {
        name = $"Performance Program {uid[^3..]}",
        templateId = "full-body-foundation"
    }, cancellationToken);
    if (response.StatusCode != HttpStatusCode.Created)
    {
        throw new InvalidOperationException($"program create failed with {(int)response.StatusCode}.");
    }
    using var document = await JsonDocument.ParseAsync(await response.Content.ReadAsStreamAsync(cancellationToken), cancellationToken: cancellationToken);
    return document.RootElement.GetProperty("currentVersionId").GetGuid();
}

static async Task CreateWorkoutAsync(HttpClient client, Guid versionId, int index, int setsPerWorkout, CancellationToken cancellationToken)
{
    var performedAt = DateTimeOffset.UtcNow.AddDays(-(index + 1));
    var sets = new List<object>(setsPerWorkout);
    for (var set = 0; set < setsPerWorkout; set++)
    {
        sets.Add((index + set) % 2 == 0
            ? new { exerciseId = "barbell-bench-press", repetitions = 5 + set, loadKg = 70m + index % 20 }
            : new { exerciseId = "barbell-back-squat", repetitions = 8 + set, loadKg = 50m + index % 15 });
    }

    using var response = await client.PostAsJsonAsync("/api/workouts", new
    {
        operationId = Guid.NewGuid(),
        performedAtUtc = performedAt,
        programVersionId = versionId,
        sets
    }, cancellationToken);
    if (response.StatusCode != HttpStatusCode.Created)
    {
        throw new InvalidOperationException($"workout create failed with {(int)response.StatusCode}.");
    }
}

static async Task EnsureSessionsAsync(HttpClient client, Guid versionId, int sessions, CancellationToken cancellationToken)
{
    var from = DateTimeOffset.UtcNow.AddDays(-1).ToString("yyyy-MM-ddTHH:mm:ssZ", CultureInfo.InvariantCulture);
    var to = DateTimeOffset.UtcNow.AddDays(60).ToString("yyyy-MM-ddTHH:mm:ssZ", CultureInfo.InvariantCulture);
    var existing = await ReadListAsync(client, $"/api/scheduled-sessions?from={from}&to={to}", cancellationToken);
    for (var index = existing.Count; index < sessions; index++)
    {
        var localStart = DateTime.UtcNow.AddDays(index + 1).ToString("yyyy-MM-dd'T'HH:mm:ss", CultureInfo.InvariantCulture);
        using var response = await client.PostAsJsonAsync("/api/scheduled-sessions", new
        {
            localStart,
            programVersionId = versionId
        }, cancellationToken);
        if (response.StatusCode != HttpStatusCode.Created)
        {
            throw new InvalidOperationException($"session create failed with {(int)response.StatusCode}.");
        }
    }
}

static async Task<List<JsonElement>> ReadListAsync(HttpClient client, string path, CancellationToken cancellationToken)
{
    using var response = await client.GetAsync(path, cancellationToken);
    if (response.StatusCode != HttpStatusCode.OK)
    {
        throw new InvalidOperationException($"GET {path} failed with {(int)response.StatusCode}.");
    }
    return await response.Content.ReadFromJsonAsync<List<JsonElement>>(cancellationToken) ?? [];
}

internal sealed record Options
{
    public required string Mode { get; init; }
    public required string BaseUrl { get; init; }
    public int Users { get; init; } = 100;
    public int WorkoutsPerUser { get; init; } = 50;
    public int SetsPerWorkout { get; init; } = 2;
    public int SessionsPerUser { get; init; } = 2;
    public int SeedConcurrency { get; init; } = 8;
    public int DurationSeconds { get; init; } = 300;
    public int WarmupSeconds { get; init; } = 20;
    public int ThinkTimeMs { get; init; } = 200;
    public double TargetP95Ms { get; init; } = 1000;
    public required string OutputDirectory { get; init; }

    public static string Uid(int index) => $"perf-user-{index:D3}";

    public static HttpClient AuthenticatedClient(string baseUrl, string uid)
    {
        var handler = new SocketsHttpHandler
        {
            MaxConnectionsPerServer = 4,
            PooledConnectionLifetime = TimeSpan.FromMinutes(5)
        };
        var client = new HttpClient(handler)
        {
            BaseAddress = new Uri(baseUrl, UriKind.Absolute),
            Timeout = TimeSpan.FromSeconds(15)
        };
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", $"dev:{uid}");
        client.DefaultRequestHeaders.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
        return client;
    }

    public static Options Parse(string[] args)
    {
        if (args.Length == 0 || args[0] is not ("seed" or "run"))
        {
            return new Options { Mode = string.Empty, BaseUrl = string.Empty, OutputDirectory = "artifacts/wbs-11.7" };
        }

        var values = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        for (var index = 1; index < args.Length; index += 2)
        {
            if (!args[index].StartsWith("--", StringComparison.Ordinal) || index + 1 >= args.Length)
            {
                throw new ArgumentException($"Expected --name value, got '{args[index]}'.");
            }
            values[args[index][2..]] = args[index + 1];
        }

        var baseUrl = values.GetValueOrDefault("base-url", "http://127.0.0.1:8081").TrimEnd('/');
        return new Options
        {
            Mode = args[0],
            BaseUrl = baseUrl,
            Users = int.Parse(values.GetValueOrDefault("users", "100"), CultureInfo.InvariantCulture),
            WorkoutsPerUser = int.Parse(values.GetValueOrDefault("workouts-per-user", "50"), CultureInfo.InvariantCulture),
            SetsPerWorkout = int.Parse(values.GetValueOrDefault("sets-per-workout", "2"), CultureInfo.InvariantCulture),
            SessionsPerUser = int.Parse(values.GetValueOrDefault("sessions-per-user", "2"), CultureInfo.InvariantCulture),
            SeedConcurrency = int.Parse(values.GetValueOrDefault("seed-concurrency", "8"), CultureInfo.InvariantCulture),
            DurationSeconds = int.Parse(values.GetValueOrDefault("duration-seconds", "300"), CultureInfo.InvariantCulture),
            WarmupSeconds = int.Parse(values.GetValueOrDefault("warmup-seconds", "20"), CultureInfo.InvariantCulture),
            ThinkTimeMs = int.Parse(values.GetValueOrDefault("think-time-ms", "200"), CultureInfo.InvariantCulture),
            TargetP95Ms = double.Parse(values.GetValueOrDefault("target-p95-ms", "1000"), CultureInfo.InvariantCulture),
            OutputDirectory = values.GetValueOrDefault("output", Path.Combine("artifacts", "wbs-11.7"))
        };
    }

    public static void PrintUsage()
    {
        Console.Error.WriteLine("""
            Usage:
              load-client seed --base-url http://127.0.0.1:8081 [--users 100] [--workouts-per-user 50]
                               [--sets-per-workout 2] [--sessions-per-user 2] [--seed-concurrency 8]
              load-client run  --base-url http://127.0.0.1:8081 [--users 10] [--duration-seconds 300]
                               [--warmup-seconds 20] [--think-time-ms 200] [--target-p95-ms 1000]
                               [--output artifacts/wbs-11.7]
            """);
    }
}

internal static class Endpoints
{
    public static readonly IReadOnlyList<Endpoint> Mix =
    [
        new("progress", "/api/progress?weeks=8"),
        new("progress", "/api/progress?weeks=8"),
        new("home-summary", "/api/progress/home-summary"),
        new("home-summary", "/api/progress/home-summary"),
        new("current-week-muscles", "/api/progress/muscles/current-week"),
        new("workouts", "/api/workouts"),
        new("workouts", "/api/workouts"),
        new("workouts", "/api/workouts"),
        new("programs", "/api/programs"),
        new("scheduled-sessions", "/api/scheduled-sessions?from={from}&to={to}"),
        new("preferences", "/api/users/{uid}/preferences"),
        new("friends", "/api/friends"),
        new("shared-workouts", "/api/shared-workouts"),
        new("profile", "/api/users/{uid}/profile")
    ];
}

internal sealed record Endpoint(string Name, string Path);

internal sealed record Sample(string Endpoint, double Milliseconds, int Status);

internal sealed record HostInfo(string MachineName, string Os, string Framework, int ProcessorCount);

internal sealed record LoadResult(
    DateTimeOffset MeasuredAtUtc,
    string BaseUrl,
    int ConcurrentUsers,
    int DurationSeconds,
    int WarmupSeconds,
    int ThinkTimeMs,
    double TargetP95Ms,
    int TotalRequests,
    long ErrorRequests,
    double ErrorRate,
    double ThroughputPerSecond,
    Stats Overall,
    IReadOnlyList<EndpointStats> Endpoints,
    bool Passed,
    HostInfo Host)
{
    public string ToMarkdown()
    {
        var builder = new System.Text.StringBuilder();
        builder.AppendLine("# WBS-11.7 non-AI load measurement");
        builder.AppendLine();
        builder.AppendLine("| Field | Value |");
        builder.AppendLine("| --- | --- |");
        builder.AppendLine($"| Measured (UTC) | {MeasuredAtUtc:yyyy-MM-ddTHH:mm:ssZ} |");
        builder.AppendLine($"| Base URL | `{BaseUrl}` |");
        builder.AppendLine($"| Concurrent simulated users | {ConcurrentUsers} |");
        builder.AppendLine($"| Measurement window | {DurationSeconds} s (after {WarmupSeconds} s warm-up) |");
        builder.AppendLine($"| Think time | {ThinkTimeMs} ms |");
        builder.AppendLine($"| Requests | {TotalRequests:N0} |");
        builder.AppendLine($"| Errors | {ErrorRequests:N0} ({ErrorRate:P2}) |");
        builder.AppendLine($"| Throughput | {ThroughputPerSecond:N1} req/s |");
        builder.AppendLine($"| Target p95 | {TargetP95Ms:F0} ms |");
        builder.AppendLine($"| Observed p95 | {Overall.P95:F0} ms |");
        builder.AppendLine($"| Result | **{(Passed ? "PASS" : "FAIL")}** |");
        builder.AppendLine($"| Host | {Host.MachineName}, {Host.Os}, {Host.Framework}, {Host.ProcessorCount} logical CPUs |");
        builder.AppendLine();
        builder.AppendLine("AI and sign-in endpoints are excluded from the measurement, as required by NFR-04.");
        builder.AppendLine();
        builder.AppendLine("| Endpoint | Samples | Errors | p50 ms | p95 ms | p99 ms | max ms |");
        builder.AppendLine("| --- | ---: | ---: | ---: | ---: | ---: | ---: |");
        builder.AppendLine($"| **all** | {TotalRequests:N0} | {ErrorRequests:N0} | {Overall.P50:F0} | {Overall.P95:F0} | {Overall.P99:F0} | {Overall.Max:F0} |");
        foreach (var endpoint in Endpoints)
        {
            builder.AppendLine($"| `{endpoint.Name}` | {endpoint.Samples:N0} | {endpoint.Errors:N0} | {endpoint.Stats.P50:F0} | {endpoint.Stats.P95:F0} | {endpoint.Stats.P99:F0} | {endpoint.Stats.Max:F0} |");
        }
        return builder.ToString();
    }
}

internal sealed record EndpointStats(string Name, int Samples, int Errors, Stats Stats);

internal sealed record Stats(double Min, double Max, double Average, double P50, double P95, double P99)
{
    public static Stats From(IEnumerable<double> values)
    {
        var sorted = values.Where(double.IsFinite).OrderBy(value => value).ToArray();
        if (sorted.Length == 0)
        {
            return new Stats(0, 0, 0, 0, 0, 0);
        }
        return new Stats(
            Math.Round(sorted[0], 1),
            Math.Round(sorted[^1], 1),
            Math.Round(sorted.Average(), 1),
            Math.Round(Percentile(sorted, 0.50), 1),
            Math.Round(Percentile(sorted, 0.95), 1),
            Math.Round(Percentile(sorted, 0.99), 1));
    }

    private static double Percentile(double[] sorted, double percentile)
    {
        var rank = (int)Math.Ceiling(percentile * sorted.Length) - 1;
        return sorted[Math.Clamp(rank, 0, sorted.Length - 1)];
    }
}

internal static class JsonOptions
{
    public static readonly JsonSerializerOptions Value = new()
    {
        WriteIndented = true,
        DefaultIgnoreCondition = JsonIgnoreCondition.Never
    };
}
