using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using ZewailNexus.API.DTOs;
using ZewailNexus.API.Repositories;
using ZewailNexus.API.Services;

namespace ZewailNexus.API.Controllers;

[ApiController, Authorize]
public sealed class AccountsController(AccountRepository accounts) : ApiControllerBase
{
    [HttpGet("api/me")]
    [ProducesResponseType(200)]
    public async Task<IActionResult> Me(CancellationToken ct) => Ok(await accounts.ProfileAsync(Actor, ct));

    [HttpPut("api/me")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> UpdateProfile(ProfileRequest request, CancellationToken ct)
    { await accounts.UpdateProfileAsync(Actor, request, ct); return NoContent(); }

    [HttpGet("api/admin/users"), Authorize(Roles = "Administrator")]
    [ProducesResponseType(200)]
    public async Task<IActionResult> Users([FromQuery, StringLength(180)] string? search, [FromQuery] string? role,
        [FromQuery] string? status, [FromQuery] PageRequestBase page, CancellationToken ct) =>
        Ok(await accounts.UsersAsync(search, role, status, page, ct));

    [HttpPut("api/admin/users/{id:int:min(1)}"), Authorize(Roles = "Administrator")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> UpdateUser(int id, AdminUserRequest request, CancellationToken ct)
    { await accounts.UpdateUserAsync(Actor, id, request, ct); return NoContent(); }

    [HttpPost("api/admin/administrators"), Authorize(Roles = "Administrator")]
    [ProducesResponseType(201)]
    public async Task<IActionResult> CreateAdministrator(AdministratorRequest request, CancellationToken ct)
    {
        var id = await accounts.CreateAdministratorAsync(request, false, ct);
        return Created("/api/admin/users?search=" + Uri.EscapeDataString(request.Email), new { id });
    }
}
