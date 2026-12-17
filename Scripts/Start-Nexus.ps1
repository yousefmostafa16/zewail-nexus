[CmdletBinding()]
param([switch]$RebuildClient)
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
if ($RebuildClient -or !(Test-Path "$root/Backend/ZewailNexus.API/wwwroot/index.html")) {
    Push-Location "$root/Frontend"
    try {
        npm.cmd ci
        if ($LASTEXITCODE) { throw "npm ci failed" }
        npm.cmd run build
        if ($LASTEXITCODE) { throw "Client build failed" }
    } finally { Pop-Location }
}
Push-Location "$root/Backend"
try {
    dotnet restore ZewailNexus.sln --locked-mode
    if ($LASTEXITCODE) { throw "NuGet restore failed" }
    dotnet build ZewailNexus.sln --no-restore
    if ($LASTEXITCODE) { throw "Backend build failed" }
    dotnet run --project ZewailNexus.API --no-build --launch-profile http
    if ($LASTEXITCODE) { throw "Application stopped with an error" }
} finally { Pop-Location }

