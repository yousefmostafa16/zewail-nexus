using Microsoft.Data.SqlClient;

namespace ZewailNexus.API.Data;

public sealed class SqlConnectionFactory(IConfiguration configuration)
{
    public string ConnectionString => configuration.GetConnectionString("ZewailNexus")
        ?? throw new InvalidOperationException("Configure ConnectionStrings:ZewailNexus with User Secrets or an environment variable.");

    public async Task<SqlConnection> OpenAsync(CancellationToken cancellationToken = default)
    {
        var connection = new SqlConnection(ConnectionString);
        try { await connection.OpenAsync(cancellationToken); return connection; }
        catch { await connection.DisposeAsync(); throw; }
    }
}
