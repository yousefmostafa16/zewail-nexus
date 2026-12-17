using System.ComponentModel.DataAnnotations;

namespace ZewailNexus.API.DTOs;

public sealed record LoginRequest([Required, EmailAddress, StringLength(254)] string Email,
    [Required, StringLength(128)] string Password);

public sealed record RegisterRequest(
    [Required, EmailAddress, StringLength(254)] string Email,
    [Required, StringLength(180)] string DisplayName,
    [Required, StringLength(128, MinimumLength = 12)] string Password,
    [Required, RegularExpression("^(Student|Professor)$")] string Role,
    [Required, StringLength(40)] string Number,
    [Range(1, int.MaxValue)] int DepartmentId,
    [Required, StringLength(160)] string DegreeProgram,
    [Range(1, int.MaxValue)] int StudyLevel = 1);

public sealed record ChangePasswordRequest([Required, StringLength(128)] string CurrentPassword,
    [Required, StringLength(128, MinimumLength = 12)] string NewPassword);

public sealed record ProfileRequest(
    [Required, StringLength(180)] string DisplayName,
    [StringLength(160)] string? DegreeProgram = null,
    [Range(1, int.MaxValue)] int? DepartmentId = null,
    [Range(1, int.MaxValue)] int? StudyLevel = null,
    [Range(typeof(decimal), "0", "4")] decimal? CGPA = null,
    [StringLength(10000)] string? Biography = null,
    string[]? Skills = null, string[]? ResearchInterests = null,
    [StringLength(160)] string? OfficeLocation = null,
    [StringLength(10000)] string? ResearchBiography = null);

public sealed record AdminUserRequest(
    [Required, StringLength(180)] string DisplayName,
    [Required, EmailAddress, StringLength(254)] string Email,
    [Required, RegularExpression("^(Student|Professor|Administrator)$")] string Role,
    [Required, RegularExpression("^(Active|Inactive|Restricted)$")] string AccountStatus,
    [StringLength(40)] string? AcademicNumber = null,
    [Range(1, int.MaxValue)] int? DepartmentId = null,
    [StringLength(160)] string? DegreeProgram = null);

public sealed record AdministratorRequest([Required, StringLength(180)] string DisplayName,
    [Required, EmailAddress, StringLength(254)] string Email,
    [Required, StringLength(128, MinimumLength = 12)] string Password);

public sealed record CatalogRequest([Required, StringLength(160)] string Name,
    [StringLength(32)] string? Code = null, [StringLength(10000)] string? Description = null);

public sealed record ProjectRequest(
    [Required, StringLength(240)] string Title,
    [Required, StringLength(20000)] string Description,
    [Range(1, int.MaxValue)] int DepartmentId,
    [Range(1, int.MaxValue)] int PositionCapacity,
    DateTime? ApplicationDeadline, DateOnly? StartDate, DateOnly? EndDate,
    [Required] int[] AreaIds);

public sealed record ProjectStatusRequest([Required, RegularExpression("^(Open|Closed|InProgress|Completed|Cancelled)$")] string Status);
public sealed record VisibilityRequest([Required, RegularExpression("^(Visible|Hidden)$")] string Visibility);
public sealed record RequirementRequest([Required, RegularExpression("^(Skill|Academic|Other)$")] string RequirementType,
    [Required, StringLength(10000)] string CriterionText, bool IsMandatory);
public sealed record ApplyRequest([Required, StringLength(10000)] string Motivation,
    [StringLength(2048), Url] string? SupportingDocumentUri = null);
public sealed record DecisionRequest([Required, RegularExpression("^(Accepted|Rejected)$")] string Status,
    [Required, StringLength(10000)] string DecisionNote, int? TeamId = null, bool EligibilityConfirmed = false);
public sealed record TeamRequest([Required, StringLength(160)] string TeamName);
public sealed record MembershipRequest([Range(1, int.MaxValue)] int StudentId,
    [Required, RegularExpression("^(Member|Leader)$")] string MembershipRole = "Member");
public sealed record MilestoneRequest([Required, StringLength(240)] string Title,
    [StringLength(10000)] string? Description, DateTime DueAt);
public sealed record TaskRequest([Required, StringLength(240)] string Title,
    [StringLength(10000)] string? Description,
    [Range(1, int.MaxValue)] int TeamId,
    [Range(1, int.MaxValue)] int MembershipId,
    [Range(1, int.MaxValue)] int? MilestoneId,
    DateTime DueAt,
    [Required, RegularExpression("^(Low|Normal|High)$")] string Priority = "Normal");
public sealed record TaskStatusRequest([Required, RegularExpression("^(Assigned|InProgress|Completed|Cancelled)$")] string Status);
public sealed record SubmissionRequest([Required, StringLength(2048), Url] string ContentUri,
    [StringLength(10000)] string? SubmissionNote = null);
public sealed record EvaluationRequest([Required, StringLength(10000)] string Feedback,
    [Required, RegularExpression("^(Approved|RevisionRequested|NotApproved)$")] string Outcome,
    [Range(typeof(decimal), "0", "100")] decimal? Score);

public sealed class PageRequest
{
    [Range(1, int.MaxValue)] public int Page { get; set; } = 1;
    [Range(1, 100)] public int PageSize { get; set; } = 40;
    public int Offset => checked((Page - 1) * PageSize);
}

public sealed class ProjectSearchRequest : PageRequestBase
{
    [StringLength(240)] public string? Search { get; set; }
    [StringLength(200)] public string? Criteria { get; set; }
    [Range(1, int.MaxValue)] public int? DepartmentId { get; set; }
    [Range(1, int.MaxValue)] public int? AreaId { get; set; }
    [RegularExpression("^(Draft|Open|Closed|InProgress|Completed|Cancelled)$")] public string? Status { get; set; }
}
public class PageRequestBase
{
    [Range(1, 100000)] public int Page { get; set; } = 1;
    [Range(1, 100)] public int PageSize { get; set; } = 40;
    public int Offset => checked((Page - 1) * PageSize);
}
