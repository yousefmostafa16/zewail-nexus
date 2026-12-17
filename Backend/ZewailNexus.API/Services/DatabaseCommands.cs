using System.Text.RegularExpressions;
using Microsoft.Data.SqlClient;
using ZewailNexus.API.Data;

namespace ZewailNexus.API.Services;

public static partial class DatabaseCommands
{
    [GeneratedRegex(@"^\s*GO\s*$", RegexOptions.Multiline | RegexOptions.IgnoreCase)]
    private static partial Regex BatchSeparator();

    public static async Task ExecuteFileAsync(SqlConnectionFactory factory, string path, CancellationToken ct = default)
    {
        var sql = await File.ReadAllTextAsync(path, ct);
        var settings = new SqlConnectionStringBuilder(factory.ConnectionString) { InitialCatalog = "master" };
        await using var connection = new SqlConnection(settings.ConnectionString);
        await connection.OpenAsync(ct);
        foreach (var batch in BatchSeparator().Split(sql).Where(s => !string.IsNullOrWhiteSpace(s)))
        {
            using var command = new SqlCommand(batch, connection) { CommandTimeout = 180 };
            await using var reader = await command.ExecuteReaderAsync(ct);
            do
            {
                while (await reader.ReadAsync(ct))
                {
                    var fields = Enumerable.Range(0, reader.FieldCount).Select(i => reader.GetName(i) + "=" + (reader.IsDBNull(i) ? "NULL" : reader.GetValue(i)));
                    Console.WriteLine(string.Join("; ", fields));
                }
            } while (await reader.NextResultAsync(ct));
        }
        Console.WriteLine("SQL file completed successfully: " + Path.GetFileName(path));
    }
}
