<#
.SYNOPSIS
    AInterview Web App Runner
.DESCRIPTION
    Runs the React + Vite web application from web_app/, installing dependencies
    automatically if node_modules is missing.
#>
param(
    [switch]$Build,
    [switch]$Preview,
    [switch]$NoPause
)

$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$WebDir = Join-Path $RootDir "web_app"
$PkgPath = Join-Path $WebDir "package.json"

Write-Host "===================================================" -ForegroundColor Cyan
Write-Host "              AInterview Web Runner                " -ForegroundColor Cyan
Write-Host "===================================================" -ForegroundColor Cyan
Write-Host ""

if (!(Test-Path $PkgPath)) {
    Write-Host "[ERROR] web_app\package.json not found in $RootDir" -ForegroundColor Red
    if (!$NoPause) { Read-Host "`nPress Enter to exit" }
    exit 1
}

$exitCode = 0
Push-Location $WebDir
try {
    if (!(Test-Path "node_modules")) {
        Write-Host "Installing web dependencies..." -ForegroundColor Yellow
        npm install --legacy-peer-deps
        $exitCode = $LASTEXITCODE
        if ($exitCode -ne 0) {
            throw "npm install failed with exit code $exitCode"
        }
    }

    if ($Build) {
        Write-Host "Building web app..." -ForegroundColor Yellow
        npm run build
    } elseif ($Preview) {
        Write-Host "Starting Vite preview server..." -ForegroundColor Yellow
        npm run preview
    } else {
        Write-Host "Starting Vite dev server (http://localhost:5173)..." -ForegroundColor Yellow
        npm run dev
    }
    $exitCode = $LASTEXITCODE
} finally {
    Pop-Location
}

Write-Host ""
Write-Host "Web app session ended (exit code: $exitCode)." -ForegroundColor Gray
if (!$NoPause) { Read-Host "`nPress Enter to exit" }
exit $exitCode
