using System.Security.Claims;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using ZewailNexus.API.DTOs;
using ZewailNexus.API.Repositories;
using ZewailNexus.API.Services;

namespace ZewailNexus.API.Controllers;

[ApiController, Route("api/auth"), Authorize]
public sealed class AuthController(AccountRepository accounts, SessionRegistry sessions) : ApiControllerBase
{
    [HttpPost("register"), AllowAnonymous, EnableRateLimiting("authentication")]
    [ProducesResponseType(201)]
    public async Task<IActionResult> Register(RegisterRequest request, CancellationToken ct)
    {
        var id = await accounts.RegisterAsync(request, ct);
        return Created("/api/me", new { id, status = request.Role == "Professor" ? "Inactive" : "Active", message = request.Role == "Professor" ? "Faculty account created; administrator verification is required." : "Student account created." });
    }

    [HttpPost("login"), AllowAnonymous, EnableRateLimiting("authentication")]
    [ProducesResponseType(200)]
    public async Task<IActionResult> Login(LoginRequest request, CancellationToken ct)
    {
        var user = await accounts.FindByEmailAsync(request.Email, ct);
        if (user is null || !accounts.Verify(user, request.Password)) throw new ApiException(401, "Email or password is incorrect.");
        if (user.AccountStatus != "Active") throw new ApiException(403, "The account is inactive or restricted; administrator activation is required.");
        await HttpContext.SignInAsync(CookieAuthenticationDefaults.AuthenticationScheme, SessionRegistry.Principal(user),
            new AuthenticationProperties { IsPersistent = false, ExpiresUtc = DateTimeOffset.UtcNow.AddHours(1) });
        return Ok(new { user.UserId, user.DisplayName, user.Role, expiresInSeconds = 3600 });
    }

    [HttpPost("logout")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> Logout()
    {
        sessions.Revoke(User.FindFirstValue("session_id")!);
        await HttpContext.SignOutAsync();
        return NoContent();
    }

    [HttpPost("password")]
    [ProducesResponseType(200)]
    public async Task<IActionResult> ChangePassword(ChangePasswordRequest request, CancellationToken ct)
    {
        var account = await accounts.FindAsync(Actor.UserId, ct) ?? throw ApiException.NotFound("Account");
        await accounts.ChangePasswordAsync(account, request, ct);
        sessions.Revoke(User.FindFirstValue("session_id")!);
        await HttpContext.SignOutAsync();
        return Ok(new { message = "Password updated. Sign in again; all previous credential versions are invalid." });
    }
}
