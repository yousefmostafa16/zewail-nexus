using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using ZewailNexus.API.Data;

namespace ZewailNexus.API.Controllers;

[ApiController, Route("api/health")]
public sealed class HealthController(SqlStore db) : ControllerBase
{
    [HttpGet, AllowAnonymous]
    [ProducesResponseType(200)]
    public IActionResult Alive() => Ok(new { status = "Running", databaseConnected = "Use the authenticated database health endpoint to verify." });
    [HttpGet("database"), Authorize]
    [ProducesResponseType(200)]
    public async Task<IActionResult> Database(CancellationToken ct) => Ok(await db.ReadAsync(SqlQueries.DatabaseHealth, [], ct: ct));
}
