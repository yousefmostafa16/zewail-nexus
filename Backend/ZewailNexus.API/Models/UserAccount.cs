using System.Text.Json.Serialization;

namespace ZewailNexus.API.Models;

public sealed record UserAccount(int UserId, string UniversityEmail, string DisplayName,
    [property: JsonIgnore] string PasswordHash, string Role, string AccountStatus, DateTime CreatedAt);

public sealed class Row : Dictionary<string, object?>
{
    public Row() : base(StringComparer.OrdinalIgnoreCase) { }
    public int Int(string key) => Convert.ToInt32(this[key]);
    public string Text(string key) => Convert.ToString(this[key]) ?? "";
    public DateTime? Date(string key) => this[key] is null ? null : Convert.ToDateTime(this[key]);
}

public sealed record Actor(int UserId, string Role);
