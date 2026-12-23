using System.ComponentModel.DataAnnotations;
using System.Threading.RateLimiting;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.Data.SqlClient;
using ZewailNexus.API.Data;
using ZewailNexus.API.DTOs;
using ZewailNexus.API.Models;
using ZewailNexus.API.Repositories;
using ZewailNexus.API.Services;

var command = args.FirstOrDefault();
var utility = command is "--sql-file" or "--bootstrap-admin";
var builder = WebApplication.CreateBuilder(utility ? [] : args);
builder.WebHost.ConfigureKestrel(options => options.Limits.MaxRequestBodySize = 1024 * 1024);
builder.Services.AddControllers();
builder.Services.AddOpenApi();
builder.Services.AddProblemDetails();
builder.Services.AddExceptionHandler<ApiErrors>();
builder.Services.AddMemoryCache();
builder.Services.AddDataProtection().UseEphemeralDataProtectionProvider();
builder.Services.AddSingleton<SessionRegistry>();
builder.Services.AddScoped<SqlConnectionFactory>();
builder.Services.AddScoped<SqlStore>();
builder.Services.AddScoped<AccountRepository>();
builder.Services.AddScoped<CatalogRepository>();
builder.Services.AddScoped<ResearchRepository>();
builder.Services.AddScoped<DatabaseCookieEvents>();
builder.Services.Configure<PasswordHasherOptions>(options => options.IterationCount = 210000);
builder.Services.AddScoped<IPasswordHasher<UserAccount>, PasswordHasher<UserAccount>>();
builder.Services.AddAuthentication(CookieAuthenticationDefaults.AuthenticationScheme).AddCookie(options =>
{
    options.Cookie.Name = "ZewailNexus.Session";
    options.Cookie.HttpOnly = true;
    options.Cookie.SameSite = SameSiteMode.Strict;
    options.Cookie.SecurePolicy = builder.Environment.IsDevelopment() ? CookieSecurePolicy.SameAsRequest : CookieSecurePolicy.Always;
    options.ExpireTimeSpan = TimeSpan.FromHours(1);
    options.SlidingExpiration = false;
    options.EventsType = typeof(DatabaseCookieEvents);
});
builder.Services.AddAuthorization();
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    options.AddPolicy("authentication", context => RateLimitPartition.GetFixedWindowLimiter(
        context.Connection.RemoteIpAddress?.ToString() ?? "local",
        _ => new FixedWindowRateLimiterOptions { PermitLimit = 30, Window = TimeSpan.FromMinutes(1), QueueLimit = 0 }));
});
var app = builder.Build();
if (utility)
{
    using var scope = app.Services.CreateScope();
    try
    {
        if (command == "--sql-file")
        {
            if (args.Length != 2) throw new ApiException(400, "Usage: dotnet run -- --sql-file <SQL-file-path>");
            await DatabaseCommands.ExecuteFileAsync(scope.ServiceProvider.GetRequiredService<SqlConnectionFactory>(), args[1]);
        }
        else
        {
            var request = new AdministratorRequest(builder.Configuration["Bootstrap:DisplayName"] ?? "",
                builder.Configuration["Bootstrap:Email"] ?? "", builder.Configuration["Bootstrap:Password"] ?? "");
            Validator.ValidateObject(request, new ValidationContext(request), true);
            var id = await scope.ServiceProvider.GetRequiredService<AccountRepository>().CreateAdministratorAsync(request, true);
            Console.WriteLine("Initial administrator created with UserID=" + id + ". Clear Bootstrap:Password after this command.");
        }
    }
    catch (Exception error)
    {
        Console.Error.WriteLine(error is SqlException sql ? "SQL command failed. SQL Server error number=" + sql.Number + "; line=" + sql.LineNumber + "; " + sql.Message : "Command failed: " + error.Message);
        Environment.ExitCode = 1;
    }
    return;
}
app.UseExceptionHandler();
if (!app.Environment.IsDevelopment()) app.UseHttpsRedirection();
app.UseDefaultFiles();
app.UseStaticFiles();
app.Use(async (context, next) =>
{
    var request = context.Request;
    var browserWrite = request.Path.StartsWithSegments("/api") &&
        !(HttpMethods.IsGet(request.Method) || HttpMethods.IsHead(request.Method) || HttpMethods.IsOptions(request.Method)) &&
        (request.Headers.ContainsKey("Origin") || request.Headers.ContainsKey("Sec-Fetch-Site"));
    if (browserWrite && (request.Headers["X-Nexus-Request"] != "portal" ||
        request.Headers["Sec-Fetch-Site"] == "cross-site" ||
        (request.Headers.TryGetValue("Origin", out var origin) && origin != $"{request.Scheme}://{request.Host}")))
    {
        context.Response.StatusCode = StatusCodes.Status403Forbidden;
        await context.Response.WriteAsJsonAsync(new { detail = "The browser request could not be verified." });
        return;
    }
    await next();
});
app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();
if (app.Environment.IsDevelopment()) app.MapOpenApi();
app.MapControllers();
app.MapFallback("/api/{**path}", () => Results.NotFound());
app.MapFallbackToFile("index.html");
app.Run();

public partial class Program { }
