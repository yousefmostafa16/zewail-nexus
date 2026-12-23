using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using ZewailNexus.API.DTOs;
using ZewailNexus.API.Repositories;
using ZewailNexus.API.Services;

namespace ZewailNexus.API.Controllers;

[ApiController, Authorize]
public sealed class TasksController(ResearchRepository repository) : ApiControllerBase
{
    [HttpGet("api/tasks")]
    [ProducesResponseType(200)]
    public async Task<IActionResult> List([FromQuery, Range(1, int.MaxValue)] int? projectId,
        [FromQuery] PageRequestBase page, CancellationToken ct) => Ok(await repository.TasksAsync(Actor, projectId, null, page, ct));
    [HttpGet("api/tasks/{id:int:min(1)}")]
    [ProducesResponseType(200)]
    public async Task<IActionResult> Details(int id, CancellationToken ct) => Ok((await repository.TasksAsync(Actor, null, id, new PageRequestBase(), ct)).FirstOrDefault() ?? throw ApiException.NotFound("Task"));
    [HttpPost("api/projects/{id:int:min(1)}/tasks"), Authorize(Roles = "Professor")]
    [ProducesResponseType(201)]
    public async Task<IActionResult> Create(int id, TaskRequest request, CancellationToken ct) =>
        Created("/api/tasks", new { id = await repository.SaveTaskAsync(Actor, id, null, request, ct) });
    [HttpPut("api/tasks/{id:int:min(1)}"), Authorize(Roles = "Professor")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> Update(int id, TaskRequest request, CancellationToken ct)
    { var task = await repository.LocateTaskAsync(id, ct); await repository.SaveTaskAsync(Actor, task.Int("ProjectID"), id, request, ct); return NoContent(); }
    [HttpPost("api/tasks/{id:int:min(1)}/status"), Authorize(Roles = "Professor")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> Status(int id, TaskStatusRequest request, CancellationToken ct) { await repository.TaskStatusAsync(Actor, id, request.Status, ct); return NoContent(); }
    [HttpGet("api/tasks/{id:int:min(1)}/submissions")]
    [ProducesResponseType(200)]
    public async Task<IActionResult> Submissions(int id, CancellationToken ct) => Ok(await repository.SubmissionsAsync(Actor, id, ct));
    [HttpPost("api/tasks/{id:int:min(1)}/submissions"), Authorize(Roles = "Student")]
    [ProducesResponseType(201)]
    public async Task<IActionResult> Submit(int id, SubmissionRequest request, CancellationToken ct) =>
        Created("/api/tasks/" + id + "/submissions", new { id = await repository.SubmitAsync(Actor, id, request, ct) });
    [HttpPost("api/submissions/{id:int:min(1)}/evaluation"), Authorize(Roles = "Professor")]
    [ProducesResponseType(201)]
    public async Task<IActionResult> Evaluate(int id, EvaluationRequest request, CancellationToken ct) =>
        Created("/api/submissions/" + id + "/evaluation", new { id = await repository.EvaluateAsync(Actor, id, request, ct) });
}
