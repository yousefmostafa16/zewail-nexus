using System.Security.Claims;
using Microsoft.AspNetCore.Mvc;
using ZewailNexus.API.Models;

namespace ZewailNexus.API.Controllers;

public abstract class ApiControllerBase : ControllerBase
{
    protected Actor Actor => new(int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!), User.FindFirstValue(ClaimTypes.Role)!);
}
