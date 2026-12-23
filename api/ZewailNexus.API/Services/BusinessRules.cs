namespace ZewailNexus.API.Services;

public sealed class ApiException(int status, string message) : Exception(message)
{
    public int Status { get; } = status;
    public static ApiException NotFound(string resource) => new(404, resource + " was not found in your authorized scope.");
    public static ApiException Conflict(string message) => new(409, message);
    public static ApiException Forbidden() => new(403, "Your role or record ownership does not authorize this operation.");
}

public static class BusinessRules
{
    private static readonly Dictionary<string, string[]> Transitions = new()
    {
        ["Draft"] = ["Open", "Cancelled"],
        ["Open"] = ["Closed", "InProgress", "Cancelled"],
        ["Closed"] = ["Open", "InProgress", "Cancelled"],
        ["InProgress"] = ["Completed", "Cancelled"],
        ["Completed"] = [], ["Cancelled"] = []
    };

    public static void CheckTransition(string current, string next)
    {
        if (!Transitions.TryGetValue(current, out var allowed) || !allowed.Contains(next))
            throw ApiException.Conflict("This project lifecycle transition is not permitted.");
    }

    public static void Capacity(int capacity, int occupancy)
    {
        if (capacity < 1 || capacity < occupancy)
            throw ApiException.Conflict("Capacity cannot be below the current occupancy.");
    }

    public static void Password(string password)
    {
        if (password.Length is < 12 or > 128)
            throw new ApiException(400, "Use a password containing 12 to 128 characters.");
    }

    public static string[] ValueSet(string[]? values)
    {
        var result = (values ?? []).Select(x => x?.Trim() ?? "").ToArray();
        if (result.Length > 50 || result.Any(x => x.Length is < 1 or > 200))
            throw new ApiException(400, "Provide at most 50 nonempty values, each with at most 200 characters.");
        return result.Distinct(StringComparer.OrdinalIgnoreCase).ToArray();
    }

    public static string? HttpUri(string? value)
    {
        if (string.IsNullOrWhiteSpace(value)) return null;
        if (!Uri.TryCreate(value, UriKind.Absolute, out var uri) || uri.Scheme is not ("http" or "https"))
            throw new ApiException(400, "Artifact links must be absolute HTTP or HTTPS URLs.");
        return value.Trim();
    }

    public static DateTime Utc(DateTime value)
    {
        if (value == default) throw new ApiException(400, "A valid date and time are required.");
        return value.Kind == DateTimeKind.Local ? value.ToUniversalTime() : DateTime.SpecifyKind(value, DateTimeKind.Utc);
    }

    public static void Writable(string status)
    {
        if (status is "Completed" or "Cancelled")
            throw ApiException.Conflict("The project has ended; its research history is preserved.");
    }
}
