using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using ZewailNexus.API.DTOs;
using ZewailNexus.API.Repositories;

namespace ZewailNexus.API.Controllers;

[ApiController, Authorize, Route("api/projects")]
public sealed class ProjectsController(ResearchRepository repository) : ApiControllerBase
{
    [HttpGet]
    [ProducesResponseType(200)]
    public async Task<IActionResult> Search([FromQuery] ProjectSearchRequest query, CancellationToken ct) => Ok(await repository.ProjectsAsync(Actor, query, null, ct));
    [HttpGet("{id:int:min(1)}")]
    [ProducesResponseType(200)]
    public async Task<IActionResult> Details(int id, CancellationToken ct) => Ok(await repository.ProjectDetailsAsync(Actor, id, ct));
    [HttpPost, Authorize(Roles = "Professor")]
    [ProducesResponseType(201)]
    public async Task<IActionResult> Create(ProjectRequest request, CancellationToken ct)
    { var id = await repository.SaveProjectAsync(Actor, null, request, ct); return Created("/api/projects/" + id, new { id }); }
    [HttpPut("{id:int:min(1)}"), Authorize(Roles = "Professor")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> Update(int id, ProjectRequest request, CancellationToken ct)
    { await repository.SaveProjectAsync(Actor, id, request, ct); return NoContent(); }
    [HttpPost("{id:int:min(1)}/status"), Authorize(Roles = "Professor")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> Status(int id, ProjectStatusRequest request, CancellationToken ct)
    { await repository.ProjectStatusAsync(Actor, id, request.Status, ct); return NoContent(); }
    [HttpPost("{id:int:min(1)}/requirements"), Authorize(Roles = "Professor")]
    [ProducesResponseType(201)]
    public async Task<IActionResult> CreateRequirement(int id, RequirementRequest request, CancellationToken ct) =>
        Created("/api/projects/" + id, new { id = await repository.RequirementAsync(Actor, id, null, request, ct) });
    [HttpPut("{id:int:min(1)}/requirements/{requirementId:int:min(1)}"), Authorize(Roles = "Professor")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> UpdateRequirement(int id, int requirementId, RequirementRequest request, CancellationToken ct)
    { await repository.RequirementAsync(Actor, id, requirementId, request, ct); return NoContent(); }
    [HttpDelete("{id:int:min(1)}/requirements/{requirementId:int:min(1)}"), Authorize(Roles = "Professor")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> DeleteRequirement(int id, int requirementId, CancellationToken ct)
    { await repository.RequirementAsync(Actor, id, requirementId, null, ct); return NoContent(); }
    [HttpGet("{id:int:min(1)}/workspace")]
    [ProducesResponseType(200)]
    public async Task<IActionResult> Workspace(int id, CancellationToken ct) => Ok(await repository.WorkspaceAsync(Actor, id, ct));
}
