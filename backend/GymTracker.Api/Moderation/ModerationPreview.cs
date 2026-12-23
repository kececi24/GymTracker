using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;

namespace GymTracker.Api.Moderation;

internal static partial class ModerationPreview
{
    internal const int MaxCharacters = 240;

    // Best effort only: this removes common contact identifiers, not names or arbitrary sensitive prose.
    // It is opt-in for authorized staff, never persisted in moderation or audit tables, and plain text.
    [GeneratedRegex(@"(?:https?://|www\.)\S+|[\w.+-]+@[\w.-]+\.[\p{L}]{2,}|\+?\p{Nd}[\p{Nd}(). \-]{4,}\p{Nd}", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant | RegexOptions.NonBacktracking)]
    private static partial Regex ContactPattern();

    internal static object Redact(string source)
    {
        var visible = string.Concat(source.EnumerateRunes().Select(rune =>
            Rune.GetUnicodeCategory(rune) is UnicodeCategory.Control or UnicodeCategory.Format
                ? " " : rune.ToString()));
        var redacted = ContactPattern().Replace(visible, "[redacted]").Trim();
        var preview = redacted.EnumerateRunes().Take(MaxCharacters + 1).ToArray();
        return new
        {
            excerpt = string.Concat(preview.Take(MaxCharacters).Select(rune => rune.ToString())),
            truncated = preview.Length > MaxCharacters
        };
    }
}
