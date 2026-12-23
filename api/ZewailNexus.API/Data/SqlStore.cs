using System.Data;
using Microsoft.Data.SqlClient;
using ZewailNexus.API.Models;

namespace ZewailNexus.API.Data;

public static class P
{
    public static SqlParameter Int(string name, int? value) => new(name, SqlDbType.Int) { Value = (object?)value ?? DBNull.Value };
    public static SqlParameter Text(string name, string? value, int size = 160) => new(name, SqlDbType.NVarChar, size) { Value = (object?)value ?? DBNull.Value };
    public static SqlParameter Bit(string name, bool value) => new(name, SqlDbType.Bit) { Value = value };
    public static SqlParameter Time(string name, DateTime? value) => new(name, SqlDbType.DateTime2) { Scale = 3, Value = (object?)value ?? DBNull.Value };
    public static SqlParameter Date(string name, DateOnly? value) => new(name, SqlDbType.Date) { Value = value is null ? DBNull.Value : value.Value.ToDateTime(TimeOnly.MinValue) };
    public static SqlParameter Decimal(string name, decimal? value, byte precision, byte scale) => new(name, SqlDbType.Decimal) { Precision = precision, Scale = scale, Value = (object?)value ?? DBNull.Value };
}

public sealed class DbSession(SqlConnection connection, SqlTransaction transaction) : IAsyncDisposable
{
    public SqlConnection Connection { get; } = connection;
    public SqlTransaction Transaction { get; } = transaction;
    public Task CommitAsync(CancellationToken ct = default) => Transaction.CommitAsync(ct);
    public async ValueTask DisposeAsync()
    {
        await Transaction.DisposeAsync();
        await Connection.DisposeAsync();
    }
}

public sealed class SqlStore(SqlConnectionFactory factory)
{
    public async Task<DbSession> BeginAsync(CancellationToken ct = default)
    {
        var connection = await factory.OpenAsync(ct);
        try
        {
            var transaction = (SqlTransaction)await connection.BeginTransactionAsync(IsolationLevel.Serializable, ct);
            return new DbSession(connection, transaction);
        }
        catch { await connection.DisposeAsync(); throw; }
    }

    private static SqlCommand Command(SqlConnection connection, string sql, SqlParameter[] parameters, DbSession? session)
    {
        var command = new SqlCommand(sql, connection, session?.Transaction) { CommandTimeout = 30 };
        command.Parameters.AddRange(parameters);
        return command;
    }

    public async Task<List<Row>> ReadAsync(string sql, SqlParameter[] parameters, DbSession? session = null, CancellationToken ct = default)
    {
        await using var owned = session is null ? await factory.OpenAsync(ct) : null;
        using var command = Command(session?.Connection ?? owned!, sql, parameters, session);
        await using var reader = await command.ExecuteReaderAsync(ct);
        var rows = new List<Row>();
        while (await reader.ReadAsync(ct))
        {
            var row = new Row();
            for (var i = 0; i < reader.FieldCount; i++) row[reader.GetName(i)] = await reader.IsDBNullAsync(i, ct) ? null : reader.GetValue(i);
            rows.Add(row);
        }
        return rows;
    }

    public async Task<object?> ScalarAsync(string sql, SqlParameter[] parameters, DbSession? session = null, CancellationToken ct = default)
    {
        await using var owned = session is null ? await factory.OpenAsync(ct) : null;
        using var command = Command(session?.Connection ?? owned!, sql, parameters, session);
        var value = await command.ExecuteScalarAsync(ct);
        return value is DBNull ? null : value;
    }

    public async Task<int> WriteAsync(string sql, SqlParameter[] parameters, DbSession? session = null, CancellationToken ct = default)
    {
        await using var owned = session is null ? await factory.OpenAsync(ct) : null;
        using var command = Command(session?.Connection ?? owned!, sql, parameters, session);
        return await command.ExecuteNonQueryAsync(ct);
    }
}
