using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.Extensions.Caching.Memory;
using ZewailNexus.API.Models;
using ZewailNexus.API.Repositories;

namespace ZewailNexus.API.Services;

public sealed class SessionRegistry(IMemoryCache cache)
{
    public bool IsRevoked(string id) => cache.TryGetValue("revoked:" + id, out _);
    public void Revoke(string id) => cache.Set("revoked:" + id, true, TimeSpan.FromHours(2));
    public static string Fingerprint(string passwordHash) => Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(passwordHash)));
    public static ClaimsPrincipal Principal(UserAccount user)
    {
        var claims = new[]
        {
            new Claim(ClaimTypes.NameIdentifier, user.UserId.ToString()),
            new Claim(ClaimTypes.Name, user.DisplayName), new Claim(ClaimTypes.Role, user.Role),
            new Claim("session_id", Guid.NewGuid().ToString("N")),
            new Claim("credential_version", Fingerprint(user.PasswordHash))
        };
        return new ClaimsPrincipal(new ClaimsIdentity(claims, CookieAuthenticationDefaults.AuthenticationScheme));
    }
}

public sealed class DatabaseCookieEvents(AccountRepository accounts, SessionRegistry sessions) : CookieAuthenticationEvents
{
    public override async Task ValidatePrincipal(CookieValidatePrincipalContext context)
    {
        var id = context.Principal?.FindFirstValue(ClaimTypes.NameIdentifier);
        var session = context.Principal?.FindFirstValue("session_id");
        if (!int.TryParse(id, out var userId) || session is null || sessions.IsRevoked(session)) { context.RejectPrincipal(); return; }
        var user = await accounts.FindAsync(userId, context.HttpContext.RequestAborted);
        if (user is null || user.AccountStatus != "Active" || user.Role != context.Principal!.FindFirstValue(ClaimTypes.Role) ||
            SessionRegistry.Fingerprint(user.PasswordHash) != context.Principal!.FindFirstValue("credential_version"))
        {
            context.RejectPrincipal();
            await context.HttpContext.SignOutAsync();
        }
    }

    public override Task RedirectToLogin(RedirectContext<CookieAuthenticationOptions> context)
    { context.Response.StatusCode = 401; return Task.CompletedTask; }
    public override Task RedirectToAccessDenied(RedirectContext<CookieAuthenticationOptions> context)
    { context.Response.StatusCode = 403; return Task.CompletedTask; }
}
