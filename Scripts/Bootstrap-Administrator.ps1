[CmdletBinding()]
param()
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
Push-Location "$root/Backend/ZewailNexus.API"
try {
    $env:Bootstrap__DisplayName = Read-Host "Administrator display name"
    $env:Bootstrap__Email = Read-Host "Administrator email"
    $secret = Read-Host "Choose a private password (12–128 characters)" -AsSecureString
    $env:Bootstrap__Password = [System.Net.NetworkCredential]::new("", $secret).Password
    dotnet run --launch-profile http -- --bootstrap-admin
    if ($LASTEXITCODE) { throw "Bootstrap failed. Check database configuration and existing administrators." }
} finally {
    Remove-Item Env:Bootstrap__Password,Env:Bootstrap__Email,Env:Bootstrap__DisplayName -ErrorAction SilentlyContinue
    if ($secret) { $secret.Dispose() }
    Pop-Location
}

