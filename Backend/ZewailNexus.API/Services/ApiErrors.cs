using Microsoft.AspNetCore.Diagnostics;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;

namespace ZewailNexus.API.Services;

public sealed class ApiErrors(ILogger<ApiErrors> logger) : IExceptionHandler
{
    public async ValueTask<bool> TryHandleAsync(HttpContext context, Exception exception, CancellationToken ct)
    {
        var (status, detail) = exception switch
        {
            ApiException error => (error.Status, error.Message),
            SqlException { Number: 2601 or 2627 } => (409, "A record with this unique identity already exists."),
            SqlException { Number: 547 } => (409, "The request conflicts with a database constraint or referenced academic history."),
            SqlException { Number: 1205 } => (409, "A concurrent change interrupted the transaction. Retry the complete operation."),
            SqlException => (503, "The database operation could not be completed. Check database availability and configuration."),
            OperationCanceledException => (408, "The request was cancelled or timed out."),
            _ => (500, "An unexpected error occurred. Use the trace identifier when requesting support.")
        };
        logger.LogWarning("Request failed with status {Status}; exception type {Type}; trace {TraceId}", status, exception.GetType().Name, context.TraceIdentifier);
        context.Response.StatusCode = status;
        await context.Response.WriteAsJsonAsync(new ProblemDetails
        {
            Status = status, Title = status == 503 ? "Database unavailable" : "Request could not be completed",
            Detail = detail, Instance = context.Request.Path,
            Extensions = { ["traceId"] = context.TraceIdentifier }
        }, ct);
        return true;
    }
}
