using System.ComponentModel.DataAnnotations;
using System.Data;
using System.Text.Json;
using Microsoft.AspNetCore.Identity;
using ZewailNexus.API.Data;
using ZewailNexus.API.DTOs;
using ZewailNexus.API.Models;
using ZewailNexus.API.Services;

var results = new List<object>();
var failures = 0;
void Check(string name, Action action)
{
    try { action(); Console.WriteLine("PASS: " + name); results.Add(new { name, status = "PASS", mode = "Executed C# test" }); }
    catch (Exception e) { failures++; Console.WriteLine("FAIL: " + name + " - " + e.Message); results.Add(new { name, status = "FAIL", mode = "Executed C# test" }); }
}
void Require(bool value) { if (!value) throw new Exception("Assertion failed."); }
void Reject(Action action) { try { action(); } catch (ApiException) { return; } throw new Exception("The invalid operation was accepted."); }

Check("Draft may open", () => BusinessRules.CheckTransition("Draft", "Open"));
Check("Closed recruitment may reopen", () => BusinessRules.CheckTransition("Closed", "Open"));
Check("In-progress project may complete", () => BusinessRules.CheckTransition("InProgress", "Completed"));
Check("Terminal project cannot reopen", () => Reject(() => BusinessRules.CheckTransition("Completed", "Open")));
Check("Open project cannot jump directly to Completed", () => Reject(() => BusinessRules.CheckTransition("Open", "Completed")));
Check("Capacity must cover occupancy", () => Reject(() => BusinessRules.Capacity(2, 3)));
Check("Valid capacity is accepted", () => BusinessRules.Capacity(4, 3));
Check("Password length is validated", () => Reject(() => BusinessRules.Password("short")));
Check("Skill values are trimmed and deduplicated", () => Require(BusinessRules.ValueSet([" Python ", "python", "C++"]).Length == 2));
Check("Empty profile set is permitted", () => Require(BusinessRules.ValueSet(null).Length == 0));
Check("Overlong skill values are rejected", () => Reject(() => BusinessRules.ValueSet([new string('a', 201)])));
Check("Non-HTTP artifact schemes are rejected", () => Reject(() => BusinessRules.HttpUri("javascript:alert(1)")));
Check("HTTPS artifact URLs are accepted", () => Require(BusinessRules.HttpUri("https://example.org/report") == "https://example.org/report"));
Check("Default timestamps are rejected", () => Reject(() => BusinessRules.Utc(default)));
Check("Terminal projects reject mutable research work", () => Reject(() => BusinessRules.Writable("Cancelled")));
Check("Integer parameters retain integer type", () => { var p = P.Int("@ID", 7); Require(p.SqlDbType == SqlDbType.Int && (int)p.Value == 7); });
Check("Null parameters become SQL NULL", () => Require(P.Text("@Optional", null).Value == DBNull.Value));
Check("SQL-injection text stays a bound parameter value", () =>
{
    const string input = "x'; DROP TABLE dbo.ResearchProject;--";
    var parameter = P.Text("@Search", input, 500);
    Require((string)parameter.Value == input && !SqlQueries.Projects.Contains(input));
});
Check("CGPA DTO rejects out-of-domain values", () =>
{
    var request = new ProfileRequest("Synthetic student", "DSAI", 1, 2, 4.5m);
    var parameter = typeof(ProfileRequest).GetConstructors()[0].GetParameters().Single(p => p.Name == "CGPA");
    var range = parameter.GetCustomAttributes(typeof(RangeAttribute), true).Cast<RangeAttribute>().Single();
    Require(!range.IsValid(request.CGPA));
});
Check("Password hashes are salted and verifiable", () =>
{
    var user = new UserAccount(1, "synthetic@example.edu", "Synthetic student", "", "Student", "Active", DateTime.UtcNow);
    var hasher = new PasswordHasher<UserAccount>();
    var a = hasher.HashPassword(user, "Synthetic-Test-Only-Password");
    var b = hasher.HashPassword(user, "Synthetic-Test-Only-Password");
    Require(a != b && hasher.VerifyHashedPassword(user, a, "Synthetic-Test-Only-Password") != PasswordVerificationResult.Failed);
    Require(hasher.VerifyHashedPassword(user, a, "Wrong-Password") == PasswordVerificationResult.Failed);
});
if (args.Length == 2 && args[0] == "--output") await File.WriteAllTextAsync(args[1], JsonSerializer.Serialize(results, new JsonSerializerOptions { WriteIndented = true }));
Console.WriteLine($"Executed {results.Count} tests; failures={failures}.");
return failures == 0 ? 0 : 1;
