namespace GymTracker.Api.Data;

public static class DailyMotivationQuotes
{
    public static readonly IReadOnlyList<string> All =
    [
        "Small progress, repeated daily, becomes extraordinary strength.",
        "Show up today. The rest follows one step at a time.",
        "Every session is a chance to grow.",
        "Consistency builds what intensity starts.",
        "Your pace is still progress.",
        "A strong habit starts with one choice.",
        "Keep the promise you made to yourself.",
        "One good rep leads to the next.",
        "You are building more than muscle.",
        "Start where you are and keep moving.",
        "Progress is the sum of ordinary days.",
        "Make today count in your own way.",
        "Rest well, then return ready.",
        "The work you do today matters.",
        "Your future self will thank you for showing up.",
        "Strength grows through patient effort.",
        "One workout can change your day.",
        "Keep going, even when the steps feel small.",
        "A steady rhythm beats a perfect start.",
        "Choose effort over excuses today.",
        "Build confidence one session at a time.",
        "Each rep is practice for the person you are becoming.",
        "Good days begin with a decision to begin.",
        "Trust the work you put in.",
        "Today is another chance to get stronger.",
        "Little wins deserve to be noticed.",
        "Move with purpose and celebrate the effort.",
        "You can do hard things, one set at a time.",
        "Keep your focus on the next step.",
        "A lasting change grows from daily action.",
        "Your effort counts, even on quiet days.",
        "Progress begins when you begin.",
        "Let today's effort speak for itself.",
        "Strong routines make strong days.",
        "Stay patient with your progress.",
        "You have already taken the first step.",
        "Make room for effort and recovery.",
        "Momentum comes from showing up again.",
        "A little better is still better.",
        "Your journey is made one day at a time.",
        "Focus on what you can do today.",
        "Celebrate the work, not only the result.",
        "Keep building the habit that supports your goal.",
        "The next rep is a fresh start.",
        "Train with care. Grow with time.",
        "Your consistency is worth being proud of.",
        "A small action today can become a big change.",
        "Bring your best effort to this moment.",
        "You are allowed to grow at your own pace.",
        "Finish today knowing you showed up."
    ];

    public static string ForDay(DateOnly today, DateOnly? firstDay)
    {
        var elapsedDays = Math.Max(0, today.DayNumber - (firstDay ?? today).DayNumber);
        var index = elapsedDays % All.Count;
        var cycle = elapsedDays / All.Count;
        if (cycle == 0) return All[index];

        // Keep each later 50-day cycle stable for a user and shuffle it once.
        var order = Enumerable.Range(0, All.Count).ToArray();
        var random = new Random(unchecked(314159 + cycle * 7919));
        for (var i = order.Length - 1; i > 0; i--)
        {
            var j = random.Next(i + 1);
            (order[i], order[j]) = (order[j], order[i]);
        }
        return All[order[index]];
    }
}
