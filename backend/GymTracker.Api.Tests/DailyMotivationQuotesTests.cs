using GymTracker.Api.Data;
using Xunit;

namespace GymTracker.Api.Tests;

public sealed class DailyMotivationQuotesTests
{
    [Fact]
    public void FirstFiftyDaysFollowTheCatalogThenLaterCyclesShuffle()
    {
        var start = new DateOnly(2026, 1, 1);
        Assert.Equal(50, DailyMotivationQuotes.All.Count);

        for (var day = 0; day < 50; day++)
            Assert.Equal(DailyMotivationQuotes.All[day],
                DailyMotivationQuotes.ForDay(start.AddDays(day), start));

        var nextCycle = Enumerable.Range(0, 50)
            .Select(day => DailyMotivationQuotes.ForDay(start.AddDays(50 + day), start))
            .ToList();
        Assert.Equal(50, nextCycle.Distinct().Count());
        Assert.False(DailyMotivationQuotes.All.SequenceEqual(nextCycle));
        Assert.Equal(nextCycle[0], DailyMotivationQuotes.ForDay(start.AddDays(50), start));
    }
}
