using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using ZewailNexus.API.DTOs;
using ZewailNexus.API.Repositories;

namespace ZewailNexus.API.Controllers;

[ApiController, Authorize]
public sealed class ApplicationsController(ResearchRepository repository) : ApiControllerBase
{
    [HttpGet("api/applications")]
    [ProducesResponseType(200)]
    public async Task<IActionResult> List([FromQuery, Range(1, int.MaxValue)] int? projectId,
        [FromQuery, RegularExpression("^(Pending|Accepted|Rejected|Withdrawn)$")] string? status,
        [FromQuery] PageRequestBase page, CancellationToken ct) => Ok(await repository.ApplicationsAsync(Actor, projectId, status, page, ct));
    [HttpPost("api/projects/{id:int:min(1)}/applications"), Authorize(Roles = "Student")]
    [ProducesResponseType(201)]
    public async Task<IActionResult> Apply(int id, ApplyRequest request, CancellationToken ct) =>
        Created("/api/applications", new { id = await repository.ApplyAsync(Actor, id, request, ct) });
    [HttpPost("api/applications/{id:int:min(1)}/withdraw"), Authorize(Roles = "Student")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> Withdraw(int id, CancellationToken ct) { await repository.WithdrawAsync(Actor, id, ct); return NoContent(); }
    [HttpPost("api/applications/{id:int:min(1)}/decision"), Authorize(Roles = "Professor")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> Decide(int id, DecisionRequest request, CancellationToken ct) { await repository.DecideAsync(Actor, id, request, ct); return NoContent(); }
}
