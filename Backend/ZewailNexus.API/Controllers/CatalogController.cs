using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using ZewailNexus.API.DTOs;
using ZewailNexus.API.Repositories;

namespace ZewailNexus.API.Controllers;

[ApiController, Authorize, Route("api/catalog")]
public sealed class CatalogController(CatalogRepository repository) : ApiControllerBase
{
    [HttpGet("departments"), AllowAnonymous]
    [ProducesResponseType(200)]
    public async Task<IActionResult> Departments([FromQuery, StringLength(160)] string? search, CancellationToken ct) => Ok(await repository.ListAsync(true, search, ct));
    [HttpGet("areas")]
    [ProducesResponseType(200)]
    public async Task<IActionResult> Areas([FromQuery, StringLength(160)] string? search, CancellationToken ct) => Ok(await repository.ListAsync(false, search, ct));
    [HttpPost("departments"), Authorize(Roles = "Administrator")]
    [ProducesResponseType(201)]
    public async Task<IActionResult> CreateDepartment(CatalogRequest request, CancellationToken ct) => Created("/api/catalog/departments", new { id = await repository.SaveAsync(true, null, request, ct) });
    [HttpPost("areas"), Authorize(Roles = "Administrator")]
    [ProducesResponseType(201)]
    public async Task<IActionResult> CreateArea(CatalogRequest request, CancellationToken ct) => Created("/api/catalog/areas", new { id = await repository.SaveAsync(false, null, request, ct) });
    [HttpPut("departments/{id:int:min(1)}"), Authorize(Roles = "Administrator")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> UpdateDepartment(int id, CatalogRequest request, CancellationToken ct) { await repository.SaveAsync(true, id, request, ct); return NoContent(); }
    [HttpPut("areas/{id:int:min(1)}"), Authorize(Roles = "Administrator")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> UpdateArea(int id, CatalogRequest request, CancellationToken ct) { await repository.SaveAsync(false, id, request, ct); return NoContent(); }
    [HttpDelete("departments/{id:int:min(1)}"), Authorize(Roles = "Administrator")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> DeleteDepartment(int id, CancellationToken ct) { await repository.DeleteAsync(true, id, ct); return NoContent(); }
    [HttpDelete("areas/{id:int:min(1)}"), Authorize(Roles = "Administrator")]
    [ProducesResponseType(204)]
    public async Task<IActionResult> DeleteArea(int id, CancellationToken ct) { await repository.DeleteAsync(false, id, ct); return NoContent(); }
}
