using ZewailNexus.API.Data;
using ZewailNexus.API.DTOs;
using ZewailNexus.API.Models;
using ZewailNexus.API.Services;

namespace ZewailNexus.API.Repositories;

public sealed class CatalogRepository(SqlStore db)
{
    public Task<List<Row>> ListAsync(bool department, string? search, CancellationToken ct) =>
        db.ReadAsync(department ? SqlQueries.Departments : SqlQueries.Areas,
            [P.Text("@Search", "%" + (search?.Trim() ?? "") + "%", 300)], ct: ct);

    public async Task<int> SaveAsync(bool department, int? id, CatalogRequest request, CancellationToken ct)
    {
        if (department && string.IsNullOrWhiteSpace(request.Code)) throw new ApiException(400, "A department code is required.");
        var args = new[] { P.Text("@Name", request.Name.Trim(), 160), P.Text("@Code", request.Code?.Trim(), 32), P.Text("@Description", request.Description, -1), P.Int("@ID", id) };
        if (id is null) return Convert.ToInt32(await db.ScalarAsync(department ? SqlQueries.CreateDepartment : SqlQueries.CreateArea, args, ct: ct));
        if (await db.WriteAsync(department ? SqlQueries.UpdateDepartment : SqlQueries.UpdateArea, args, ct: ct) != 1) throw ApiException.NotFound("Catalog record");
        return id.Value;
    }

    public async Task DeleteAsync(bool department, int id, CancellationToken ct)
    {
        if (await db.WriteAsync(department ? SqlQueries.DeleteDepartment : SqlQueries.DeleteArea, [P.Int("@ID", id)], ct: ct) != 1)
            throw ApiException.NotFound("Catalog record");
    }
}
