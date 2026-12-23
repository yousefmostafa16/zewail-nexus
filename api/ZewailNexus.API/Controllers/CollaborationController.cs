using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using ZewailNexus.API.DTOs;
using ZewailNexus.API.Repositories;

namespace ZewailNexus.API.Controllers;

[ApiController, Authorize(Roles = "Professor")]
public sealed class CollaborationController(ResearchRepository repository) : ApiControllerBase
{
    [HttpPost("api/projects/{id:int:min(1)}/teams")]
    [ProducesResponseType(201)]
    public async Task<IActionResult> CreateTeam(int id, TeamRequest request, CancellationToken ct) =>
        Created("/api/projects/" + id + "/workspace", new { id = await repository.CreateTeamAsync(Actor, id, request, ct) });
    [HttpPost("api/teams/{id:int:min(1)}/archive")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> ArchiveTeam(int id, CancellationToken ct) { await repository.ArchiveTeamAsync(Actor, id, ct); return NoContent(); }
    [HttpPost("api/teams/{id:int:min(1)}/memberships")]
    [ProducesResponseType(201)]
    public async Task<IActionResult> Rejoin(int id, MembershipRequest request, CancellationToken ct) =>
        Created("/api/teams/" + id + "/memberships", new { id = await repository.RejoinAsync(Actor, id, request, ct) });
    [HttpDelete("api/memberships/{id:int:min(1)}")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> EndMembership(int id, CancellationToken ct) { await repository.EndMembershipAsync(Actor, id, ct); return NoContent(); }
    [HttpPost("api/projects/{id:int:min(1)}/milestones")]
    [ProducesResponseType(201)]
    public async Task<IActionResult> CreateMilestone(int id, MilestoneRequest request, CancellationToken ct) =>
        Created("/api/projects/" + id + "/workspace", new { id = await repository.SaveMilestoneAsync(Actor, id, null, request, ct) });
    [HttpPut("api/milestones/{id:int:min(1)}")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> UpdateMilestone(int id, MilestoneRequest request, CancellationToken ct)
    { var m = await repository.MilestoneAsync(id, ct); await repository.SaveMilestoneAsync(Actor, m.Int("ProjectID"), id, request, ct); return NoContent(); }
    [HttpPost("api/milestones/{id:int:min(1)}/complete")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> CompleteMilestone(int id, CancellationToken ct) { await repository.CompleteMilestoneAsync(Actor, id, ct); return NoContent(); }
}
