using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using ZewailNexus.API.DTOs;
using ZewailNexus.API.Repositories;

namespace ZewailNexus.API.Controllers;

[ApiController, Authorize, Route("api")]
public sealed class ReportsController(ResearchRepository repository) : ApiControllerBase
{
    [HttpGet("reports/summary")]
    [ProducesResponseType(200)]
    public async Task<IActionResult> Summary(CancellationToken ct) => Ok(await repository.SummaryAsync(Actor, ct));
    [HttpGet("reports/projects"), Authorize(Roles = "Professor,Administrator")]
    [ProducesResponseType(200)]
    public async Task<IActionResult> Projects(CancellationToken ct) => Ok(await repository.ProgressAsync(Actor, ct));
    [HttpGet("reports/evaluations"), Authorize(Roles = "Professor,Administrator")]
    [ProducesResponseType(200)]
    public async Task<IActionResult> Evaluations([FromQuery, Range(1, 100000)] int minimumEvaluations = 1, CancellationToken ct = default) => Ok(await repository.EvaluationsAsync(Actor, minimumEvaluations, ct));
    [HttpPut("admin/projects/{id:int:min(1)}/visibility"), Authorize(Roles = "Administrator")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> Visibility(int id, VisibilityRequest request, CancellationToken ct) { await repository.VisibilityAsync(id, request.Visibility, ct); return NoContent(); }
}
