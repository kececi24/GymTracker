using System.Globalization;
using GymTracker.Api.Data;
using GymTracker.Api.Endpoints;
using Xunit;

namespace GymTracker.Api.Tests;

public sealed class SchedulingTimeTests
{
    [Theory]
    [InlineData("Europe/Istanbul", "2028-01-08T18:00", "2028-01-08T15:00:00Z")]
    [InlineData("Europe/Istanbul", "2028-01-08T01:00", "2028-01-07T22:00:00Z")]
    [InlineData("Europe/Berlin", "2028-03-26T01:45", "2028-03-26T00:45:00Z")]
    [InlineData("Europe/Berlin", "2028-03-26T02:30", "2028-03-26T01:00:00Z")]
    [InlineData("Europe/Berlin", "2028-03-26T03:15", "2028-03-26T01:15:00Z")]
    [InlineData("Europe/Berlin", "2028-10-29T02:30", "2028-10-29T00:30:00Z")]
    public void StartUsesLocalCalendarAndDeterministicClockChangeRules(string zone, string localStart, string utcStart)
    {
        var (result, error) = SchedulingEndpoints.ResolveStart(localStart, zone,
            new DateTimeOffset(2028, 1, 1, 0, 0, 0, TimeSpan.Zero));

        Assert.Null(error);
        Assert.Equal(DateTimeOffset.Parse(utcStart, CultureInfo.InvariantCulture), result);
    }

    [Theory]
    [InlineData("UTC", "2028-01-08T18:00", "2028-01-08T18:00:00Z")]
    [InlineData("UTC", "2028-01-08T17:59", "2028-01-08T18:00:00Z")]
    [InlineData("Europe/Berlin", "2028-10-29T02:30", "2028-10-29T00:31:00Z")]
    public void PastOrCurrentTimesAreRejectedEvenIfAnOverlapHasALaterOccurrence(string zone, string input, string now)
    {
        var (start, error) = SchedulingEndpoints.ResolveStart(input, zone,
            DateTimeOffset.Parse(now, CultureInfo.InvariantCulture));

        Assert.Equal(default, start);
        Assert.Equal("Choose a start time in the future.", error?.Error);
    }

    [Theory]
    [InlineData(15, "2028-01-08T18:00:00", "2028-01-08T15:00:00")]
    [InlineData(22, "2028-01-09T01:00:00", "2028-01-08T22:00:00")]
    public void CurrentDisplayTimezoneReprojectsTheSameStoredInstant(int utcHour, string istanbul, string london)
    {
        var session = new ScheduledSession
        {
            Id = Guid.NewGuid(),
            OwnerUid = "timezone-test",
            StartAtUtc = new DateTimeOffset(2028, 1, 8, utcHour, 0, 0, TimeSpan.Zero),
            DisplayTimezone = "Europe/Istanbul"
        };
        var initial = SchedulingEndpoints.ToResponse(session, TimeZoneInfo.FindSystemTimeZoneById("Europe/Istanbul"));
        var changed = SchedulingEndpoints.ToResponse(session, TimeZoneInfo.FindSystemTimeZoneById("Europe/London"));

        Assert.Equal(istanbul, initial.LocalStart.ToString("yyyy-MM-dd'T'HH:mm:ss", CultureInfo.InvariantCulture));
        Assert.Equal(london, changed.LocalStart.ToString("yyyy-MM-dd'T'HH:mm:ss", CultureInfo.InvariantCulture));
        Assert.Equal(initial.StartAtUtc, changed.StartAtUtc);
        Assert.Equal("Europe/London", changed.DisplayTimezone);
    }
}
