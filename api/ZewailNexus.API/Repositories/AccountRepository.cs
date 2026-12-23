using Microsoft.AspNetCore.Identity;
using Microsoft.Data.SqlClient;
using ZewailNexus.API.Data;
using ZewailNexus.API.DTOs;
using ZewailNexus.API.Models;
using ZewailNexus.API.Services;

namespace ZewailNexus.API.Repositories;

public sealed class AccountRepository(SqlStore db, IPasswordHasher<UserAccount> hasher)
{
    public static string Email(string value) => value.Trim().ToLowerInvariant();
    private static UserAccount Map(Row row) => new(row.Int("UserID"), row.Text("UniversityEmail"),
        row.Text("DisplayName"), row.Text("PasswordHash"), row.Text("Role"), row.Text("AccountStatus"), row.Date("CreatedAt")!.Value);
    public async Task<UserAccount?> FindAsync(int userId, CancellationToken ct = default) =>
        (await db.ReadAsync(SqlQueries.UserById, [P.Int("@UserID", userId)], ct: ct)).Select(Map).FirstOrDefault();
    public async Task<UserAccount?> FindByEmailAsync(string email, CancellationToken ct = default) =>
        (await db.ReadAsync(SqlQueries.UserByEmail, [P.Text("@Email", Email(email), 254)], ct: ct)).Select(Map).FirstOrDefault();
    public string Hash(UserAccount account, string password) { BusinessRules.Password(password); return hasher.HashPassword(account, password); }
    public bool Verify(UserAccount account, string password) => hasher.VerifyHashedPassword(account, account.PasswordHash, password) != PasswordVerificationResult.Failed;

    private async Task<int> InsertAccountAsync(string email, string name, string password, string role, string status, DbSession session, CancellationToken ct)
    {
        var temporary = new UserAccount(0, Email(email), name.Trim(), "", role, status, DateTime.UtcNow);
        return Convert.ToInt32(await db.ScalarAsync(SqlQueries.CreateAccount,
            [P.Text("@Email", temporary.UniversityEmail, 254), P.Text("@DisplayName", temporary.DisplayName, 180),
             P.Text("@PasswordHash", Hash(temporary, password), 512), P.Text("@Role", role, 16), P.Text("@Status", status, 16)], session, ct));
    }

    private Task<int> StudentAsync(int id, string number, string program, int level, int department, DbSession session, CancellationToken ct) =>
        db.WriteAsync(SqlQueries.CreateStudentProfile, [P.Int("@UserID", id), P.Text("@Number", number.Trim(), 40), P.Text("@DegreeProgram", program.Trim(), 160),
            P.Int("@StudyLevel", level), P.Decimal("@CGPA", null, 5, 4), P.Text("@Biography", null, -1), P.Int("@DepartmentID", department)], session, ct);
    private Task<int> ProfessorAsync(int id, string number, int department, DbSession session, CancellationToken ct) =>
        db.WriteAsync(SqlQueries.CreateProfessorProfile, [P.Int("@UserID", id), P.Text("@Number", number.Trim(), 40), P.Text("@AcademicRank", "Pending verification", 100),
            P.Text("@OfficeLocation", null, 160), P.Text("@ResearchBiography", null, -1), P.Int("@DepartmentID", department)], session, ct);

    public async Task<int> RegisterAsync(RegisterRequest request, CancellationToken ct)
    {
        if (request.Role is not ("Student" or "Professor")) throw new ApiException(400, "Public registration allows Student or Professor only.");
        await using var session = await db.BeginAsync(ct);
        var id = await InsertAccountAsync(request.Email, request.DisplayName, request.Password, request.Role,
            request.Role == "Professor" ? "Inactive" : "Active", session, ct);
        if (request.Role == "Student") await StudentAsync(id, request.Number, request.DegreeProgram, request.StudyLevel, request.DepartmentId, session, ct);
        else await ProfessorAsync(id, request.Number, request.DepartmentId, session, ct);
        await session.CommitAsync(ct);
        return id;
    }

    public async Task ChangePasswordAsync(UserAccount account, ChangePasswordRequest request, CancellationToken ct)
    {
        if (!Verify(account, request.CurrentPassword)) throw new ApiException(400, "Current password is incorrect.");
        var affected = await db.WriteAsync(SqlQueries.PasswordCompareExchange,
            [P.Text("@NewHash", Hash(account, request.NewPassword), 512), P.Text("@OldHash", account.PasswordHash, 512), P.Int("@UserID", account.UserId)], ct: ct);
        if (affected != 1) throw ApiException.Conflict("The credentials changed; sign in and try again.");
    }

    public async Task<object> ProfileAsync(Actor actor, CancellationToken ct)
    {
        var account = await FindAsync(actor.UserId, ct) ?? throw ApiException.NotFound("Account");
        var args = new[] { P.Int("@UserID", actor.UserId) };
        var profile = actor.Role == "Student" ? await db.ReadAsync(SqlQueries.StudentProfile, args, ct: ct)
            : actor.Role == "Professor" ? await db.ReadAsync(SqlQueries.ProfessorProfile, args, ct: ct) : [];
        var skills = actor.Role == "Student" ? await db.ReadAsync(SqlQueries.Skills, [P.Int("@UserID", actor.UserId)], ct: ct) : [];
        var interests = actor.Role == "Student" ? await db.ReadAsync(SqlQueries.Interests, [P.Int("@UserID", actor.UserId)], ct: ct) : [];
        return new { account, profile = profile.FirstOrDefault(), skills, researchInterests = interests };
    }

    public async Task UpdateProfileAsync(Actor actor, ProfileRequest request, CancellationToken ct)
    {
        var skills = BusinessRules.ValueSet(request.Skills);
        var interests = BusinessRules.ValueSet(request.ResearchInterests);
        await using var session = await db.BeginAsync(ct);
        var account = (await db.ReadAsync(SqlQueries.LockAccount, [P.Int("@UserID", actor.UserId)], session, ct)).Single();
        await db.WriteAsync(SqlQueries.AccountIdentity, [P.Int("@UserID", actor.UserId), P.Text("@DisplayName", request.DisplayName.Trim(), 180), P.Text("@Email", account.Text("UniversityEmail"), 254)], session, ct);
        if (actor.Role == "Student")
        {
            if (string.IsNullOrWhiteSpace(request.DegreeProgram) || request.StudyLevel is null || request.DepartmentId is null)
                throw new ApiException(400, "Student updates require degreeProgram, studyLevel and departmentId.");
            await db.WriteAsync(SqlQueries.UpdateStudentProfile,
                [P.Int("@UserID", actor.UserId), P.Text("@DegreeProgram", request.DegreeProgram.Trim(), 160), P.Int("@StudyLevel", request.StudyLevel),
                 P.Decimal("@CGPA", request.CGPA, 5, 4), P.Text("@Biography", request.Biography, -1), P.Int("@DepartmentID", request.DepartmentId)], session, ct);
            await db.WriteAsync(SqlQueries.DeleteSkills, [P.Int("@UserID", actor.UserId)], session, ct);
            await db.WriteAsync(SqlQueries.DeleteInterests, [P.Int("@UserID", actor.UserId)], session, ct);
            foreach (var skill in skills) await db.WriteAsync(SqlQueries.InsertSkill, [P.Int("@UserID", actor.UserId), P.Text("@Value", skill, 200)], session, ct);
            foreach (var interest in interests) await db.WriteAsync(SqlQueries.InsertInterest, [P.Int("@UserID", actor.UserId), P.Text("@Value", interest, 200)], session, ct);
        }
        else if (actor.Role == "Professor") await db.WriteAsync(SqlQueries.UpdateProfessorProfile,
            [P.Int("@UserID", actor.UserId), P.Text("@OfficeLocation", request.OfficeLocation, 160), P.Text("@ResearchBiography", request.ResearchBiography, -1)], session, ct);
        await session.CommitAsync(ct);
    }

    public Task<List<Row>> UsersAsync(string? search, string? role, string? status, PageRequestBase page, CancellationToken ct) =>
        db.ReadAsync(SqlQueries.Users, [P.Text("@Search", "%" + (search?.Trim() ?? "") + "%", 300), P.Text("@Role", role, 16), P.Text("@Status", status, 16), P.Int("@Offset", page.Offset), P.Int("@PageSize", page.PageSize)], ct: ct);

    public async Task UpdateUserAsync(Actor actor, int id, AdminUserRequest request, CancellationToken ct)
    {
        await using var session = await db.BeginAsync(ct);
        var user = (await db.ReadAsync(SqlQueries.LockAccount, [P.Int("@UserID", id)], session, ct)).FirstOrDefault() ?? throw ApiException.NotFound("Account");
        if (id == actor.UserId && (request.Role != "Administrator" || request.AccountStatus != "Active"))
            throw ApiException.Conflict("You cannot deactivate your own administrator session or remove its role.");
        if (user.Text("Role") == "Administrator" && user.Text("AccountStatus") == "Active" && (request.Role != "Administrator" || request.AccountStatus != "Active") &&
            Convert.ToInt32(await db.ScalarAsync(SqlQueries.ActiveAdministrators, [], session, ct)) <= 1)
            throw ApiException.Conflict("The final active administrator must be preserved.");
        if (request.Role != user.Text("Role"))
        {
            if (Convert.ToInt32(await db.ScalarAsync(SqlQueries.AcademicProfileCount, [P.Int("@UserID", id)], session, ct)) != 0)
                throw ApiException.Conflict("An academic profile prevents role reassignment. Preserve its identity and research history.");
            if (request.Role != "Administrator" && (string.IsNullOrWhiteSpace(request.AcademicNumber) || request.DepartmentId is null))
                throw new ApiException(400, "A new academic role requires academicNumber and departmentId.");
            await db.WriteAsync(SqlQueries.UpdateAccountAccess, [P.Int("@UserID", id), P.Text("@Role", request.Role, 16), P.Text("@Status", request.AccountStatus, 16)], session, ct);
            if (request.Role == "Student") await StudentAsync(id, request.AcademicNumber!, request.DegreeProgram ?? "Undeclared", 1, request.DepartmentId!.Value, session, ct);
            else if (request.Role == "Professor") await ProfessorAsync(id, request.AcademicNumber!, request.DepartmentId!.Value, session, ct);
        }
        else await db.WriteAsync(SqlQueries.UpdateAccountAccess, [P.Int("@UserID", id), P.Text("@Role", request.Role, 16), P.Text("@Status", request.AccountStatus, 16)], session, ct);
        await db.WriteAsync(SqlQueries.AccountIdentity, [P.Int("@UserID", id), P.Text("@DisplayName", request.DisplayName.Trim(), 180), P.Text("@Email", Email(request.Email), 254)], session, ct);
        await session.CommitAsync(ct);
    }

    public async Task<int> CreateAdministratorAsync(AdministratorRequest request, bool bootstrap, CancellationToken ct = default)
    {
        await using var session = await db.BeginAsync(ct);
        if (bootstrap && Convert.ToInt32(await db.ScalarAsync(SqlQueries.CountAdministrators, [], session, ct)) != 0)
            throw ApiException.Conflict("An administrator already exists. Create additional administrators through the authenticated API.");
        var id = await InsertAccountAsync(request.Email, request.DisplayName, request.Password, "Administrator", "Active", session, ct);
        await session.CommitAsync(ct);
        return id;
    }
}
