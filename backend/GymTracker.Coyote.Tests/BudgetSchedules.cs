using GymTracker.Api.Ai;
using Microsoft.Coyote.Specifications;
using Microsoft.Coyote.SystematicTesting;

namespace GymTracker.Coyote.Tests;

public static class BudgetSchedules
{
    // Synthetic prices. Use the fixture's prices (not the tracker's totals) as the oracle.
    private const decimal TextCost = 0.25m;
    private const decimal ImageExtra = 0.25m;

    [Test]
    public static async Task GlobalAndProviderRequestLimits()
    {
        var tracker = new AiBudgetTracker();
        var (gemini, openAi) = Providers(globalRequests: 3, providerRequests: 2,
            globalBudget: 10m, providerBudget: 10m);

        // Either provider may win the last slot; neither may take all three.
        var attempts = new[]
        {
            Text(gemini), Text(openAi), Text(gemini), Text(openAi), Text(gemini), Text(openAi)
        };
        var accepted = await Race(tracker, attempts);
        var geminiCount = accepted.Count(a => a.Provider == gemini);
        var openAiCount = accepted.Count(a => a.Provider == openAi);
        Specification.Assert(accepted.Length == 3,
            $"Expected all three global slots to be filled, admitted {accepted.Length}.");
        Specification.Assert(geminiCount <= 2 && openAiCount <= 2,
            $"Provider request limit exceeded: Gemini {geminiCount}, OpenAI {openAiCount}.");
        AssertLedger(tracker, accepted);
    }

    [Test]
    public static async Task ImageChargesRespectSpendLimits()
    {
        var tracker = new AiBudgetTracker();
        var (gemini, openAi) = Providers(globalRequests: 20, providerRequests: 20,
            globalBudget: 0.75m, providerBudget: 0.50m);

        // Each provider offers enough plain requests to consume any remaining $0.25 slot.
        // An image costs $0.50 and can leave room for only one more text request.
        var attempts = new[]
        {
            new Attempt(gemini, true), new Attempt(openAi, true),
            Text(gemini), Text(openAi), Text(gemini), Text(openAi)
        };
        var accepted = await Race(tracker, attempts);
        var geminiSpend = accepted.Where(a => a.Provider == gemini).Sum(a => a.Charge);
        var openAiSpend = accepted.Where(a => a.Provider == openAi).Sum(a => a.Charge);
        Specification.Assert(geminiSpend <= 0.50m && openAiSpend <= 0.50m,
            $"Provider spend exceeded its cap: Gemini {geminiSpend}, OpenAI {openAiSpend}.");
        Specification.Assert(geminiSpend + openAiSpend == 0.75m,
            $"Expected the inclusive global cap to be filled exactly; admitted {geminiSpend + openAiSpend}.");
        AssertLedger(tracker, accepted);
    }

    [Test]
    public static async Task ResetAndReservationAreAtomic()
    {
        var tracker = new AiBudgetTracker();
        var (gemini, _) = Providers(globalRequests: 1, providerRequests: 1,
            globalBudget: 1m, providerBudget: 1m);
        Specification.Assert(tracker.TryReserveRequest(gemini, hasImage: true, out _),
            "Could not fill the single request slot for the old period.");

        var reset = Task.Run(tracker.Reset);
        var reserve = Task.Run(() => tracker.TryReserveRequest(gemini, hasImage: false, out _));
        var observe = Task.Run(tracker.GetUsage);
        await Task.WhenAll(reset, reserve, observe);
        var admitted = await reserve;
        var observed = await observe;

        // A reader may see the old period, an empty new period, or the successful new request.
        // It must not observe the spend from one period paired with the count from another.
        var old = (1, TextCost + ImageExtra);
        var empty = (0, 0m);
        var afterText = (1, TextCost);
        Specification.Assert(observed == old || observed == empty || (admitted && observed == afterText),
            $"Impossible snapshot {observed} (new request admitted: {admitted}).");
        Specification.Assert(tracker.GetUsage() == (admitted ? afterText : empty),
            "Settled usage does not match the reservation's position relative to reset.");

        // Test the provider's private ledger through the next public admission decision.
        var next = tracker.TryReserveRequest(gemini, hasImage: false, out _);
        Specification.Assert(next == !admitted, "Reset did not reopen exactly one provider slot.");
        Specification.Assert(tracker.GetUsage() == afterText,
            "Expected one text charge in the new period after the final attempt.");
    }

    private sealed record Attempt(AiProviderOptions Provider, bool HasImage)
    {
        internal decimal Charge => TextCost + (HasImage ? ImageExtra : 0m);
    }

    private static Attempt Text(AiProviderOptions provider) => new(provider, false);

    private static (AiProviderOptions Gemini, AiProviderOptions OpenAi) Providers(
        int globalRequests, int providerRequests, decimal globalBudget, decimal providerBudget)
    {
        var options = new AiProviderOptions { MaxRequestsPerPeriod = globalRequests, BudgetCapUsd = globalBudget };
        foreach (var backend in new[] { options.Gemini, options.OpenAI })
        {
            backend.MaxRequests = providerRequests;
            backend.BudgetCapUsd = providerBudget;
            backend.EstimatedCostPerRequestUsd = TextCost;
            backend.EstimatedCostPerImageUsd = ImageExtra;
        }

        // Resolve the real provider-specific caps and keys exactly as the adapters do.
        return (options.For(AiBackend.Gemini), options.For(AiBackend.OpenAI));
    }

    private static async Task<Attempt[]> Race(AiBudgetTracker tracker, Attempt[] attempts)
    {
        var tasks = attempts.Select(attempt => Task.Run(
            () => tracker.TryReserveRequest(attempt.Provider, attempt.HasImage, out _))).ToArray();
        // WhenAll returns results in input order, regardless of the schedule.
        var accepted = await Task.WhenAll(tasks);
        return attempts.Where((_, index) => accepted[index]).ToArray();
    }

    private static void AssertLedger(AiBudgetTracker tracker, Attempt[] accepted)
    {
        var expected = (accepted.Length, accepted.Sum(a => a.Charge));
        var actual = tracker.GetUsage();
        Specification.Assert(actual == expected,
            $"Ledger {actual} must count and charge exactly the accepted requests {expected}.");
    }
}
