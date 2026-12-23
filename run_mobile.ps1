<#
.SYNOPSIS
    AInterview Mobile App Runner
.DESCRIPTION
    Detects a connected Android device or running emulator. If none is found,
    automatically launches the local Android Virtual Device (default: AInterview_Pixel_6),
    waits for Android OS boot to complete, and runs the Flutter mobile app.
#>
param(
    [string]$DeviceId = "",
    [string]$EmulatorName = "AInterview_Pixel_6",
    [switch]$PhoneOnly,
    [switch]$Release,
    [switch]$InstallOnly,
    [switch]$NoPause
)

$ErrorActionPreference = "Continue"
$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$MobileDir = Join-Path $RootDir "mobile_app"
$PubspecPath = Join-Path $MobileDir "pubspec.yaml"

Write-Host "===================================================" -ForegroundColor Cyan
Write-Host "             AInterview Mobile Runner              " -ForegroundColor Cyan
Write-Host "===================================================" -ForegroundColor Cyan
Write-Host ""

if (!(Test-Path $PubspecPath)) {
    Write-Host "[ERROR] mobile_app\pubspec.yaml not found in $RootDir" -ForegroundColor Red
    if (!$NoPause) { Read-Host "`nPress Enter to exit" }
    exit 1
}

# Locate Flutter
$FlutterExe = "flutter"
if (!(Get-Command "flutter" -ErrorAction SilentlyContinue)) {
    if (Test-Path "C:\Users\lathi\flutter\bin\flutter.bat") {
        $FlutterExe = "C:\Users\lathi\flutter\bin\flutter.bat"
    } elseif (Test-Path "C:\flutter\bin\flutter.bat") {
        $FlutterExe = "C:\flutter\bin\flutter.bat"
    } else {
        Write-Host "[ERROR] Flutter SDK not found in PATH or C:\Users\lathi\flutter\bin" -ForegroundColor Red
        if (!$NoPause) { Read-Host "`nPress Enter to exit" }
        exit 1
    }
}

# Locate Android SDK tools (adb & emulator)
$SdkCandidates = @(
    "C:\Users\lathi\Android\Sdk",
    $env:ANDROID_HOME,
    $env:ANDROID_SDK_ROOT,
    "$env:LOCALAPPDATA\Android\Sdk"
) | Where-Object { $_ -and (Test-Path $_) }

$AndroidSdk = $SdkCandidates | Select-Object -First 1
$AdbPath = if ($AndroidSdk -and (Test-Path "$AndroidSdk\platform-tools\adb.exe")) {
    "$AndroidSdk\platform-tools\adb.exe"
} else {
    "adb"
}
$EmulatorExe = if ($AndroidSdk -and (Test-Path "$AndroidSdk\emulator\emulator.exe")) {
    "$AndroidSdk\emulator\emulator.exe"
} else {
    "emulator"
}

function Get-OnlineAndroidDevice {
    param([string]$Adb)
    $adbOut = & $Adb devices 2>$null
    $lines = $adbOut | Where-Object { $_ -match "^\S+\s+device$" }
    if ($lines) {
        return (($lines | Select-Object -First 1) -split "\s+")[0]
    }
    return ""
}

function Wait-ForBoot {
    param([string]$Adb, [string]$TargetId, [int]$TimeoutSeconds = 180)
    Write-Host "Waiting for $TargetId to finish booting Android..." -ForegroundColor Yellow
    & $Adb -s $TargetId wait-for-device 2>$null | Out-Null
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        $boot = ("$((& $Adb -s $TargetId shell getprop sys.boot_completed 2>$null))").Trim()
        if ($boot -eq "1") {
            Write-Host "[OK] $TargetId booted and ready." -ForegroundColor Green
            return $true
        }
        Start-Sleep -Seconds 3
    }
    Write-Host "[ERROR] Timed out waiting for $TargetId to boot." -ForegroundColor Red
    return $false
}

& $AdbPath start-server 2>$null | Out-Null

if ([string]::IsNullOrWhiteSpace($DeviceId)) {
    $DeviceId = Get-OnlineAndroidDevice -Adb $AdbPath
}

if ([string]::IsNullOrWhiteSpace($DeviceId)) {
    if ($PhoneOnly) {
        while ([string]::IsNullOrWhiteSpace($DeviceId)) {
            Write-Host "[!] No connected Android phone found." -ForegroundColor Red
            Write-Host "  1. Connect your Android phone via USB." -ForegroundColor White
            Write-Host "  2. Enable Developer Options -> USB Debugging." -ForegroundColor White
            Write-Host "  3. Accept 'Allow USB Debugging?' on your phone." -ForegroundColor White
            if ($NoPause) {
                Write-Host "[ERROR] -PhoneOnly and -NoPause set, but no device connected." -ForegroundColor Red
                exit 1
            }
            Read-Host "`nConnect your phone and press Enter to check again"
            $DeviceId = Get-OnlineAndroidDevice -Adb $AdbPath
        }
    } else {
        # Auto-launch Android emulator
        $avds = & $EmulatorExe -list-avds 2>$null | Where-Object { $_ -and $_.Trim() -ne "" }
        if (!$avds) {
            Write-Host "[ERROR] No Android device connected and no AVD emulator found." -ForegroundColor Red
            if (!$NoPause) { Read-Host "`nPress Enter to exit" }
            exit 1
        }
        $avdToLaunch = if ($avds -contains $EmulatorName) { $EmulatorName } else { $avds[0].Trim() }
        Write-Host "No physical phone detected. Launching Android emulator: $avdToLaunch" -ForegroundColor Yellow
        $emuWorkDir = if (Test-Path $EmulatorExe) { Split-Path $EmulatorExe } else { $RootDir }
        Start-Process -FilePath $EmulatorExe -ArgumentList "-avd", $avdToLaunch, "-no-snapshot-load" -WorkingDirectory $emuWorkDir | Out-Null

        # Wait for emulator device to appear in adb
        $waitDeadline = (Get-Date).AddSeconds(60)
        while ([string]::IsNullOrWhiteSpace($DeviceId) -and ((Get-Date) -lt $waitDeadline)) {
            Start-Sleep -Seconds 2
            $adbLines = & $AdbPath devices 2>$null | Where-Object { $_ -match "^emulator-\d+\s+(device|offline)$" }
            if ($adbLines) {
                $DeviceId = (($adbLines | Select-Object -First 1) -split "\s+")[0]
            }
        }
        if ([string]::IsNullOrWhiteSpace($DeviceId)) {
            $DeviceId = "emulator-5554"
        }
    }
}

if (!(Wait-ForBoot -Adb $AdbPath -TargetId $DeviceId)) {
    if (!$NoPause) { Read-Host "`nPress Enter to exit" }
    exit 1
}

Write-Host ""
Write-Host "[OK] Target Android device: $DeviceId" -ForegroundColor Green
Write-Host "Running Flutter app from mobile_app..." -ForegroundColor Yellow
Write-Host ""

$appExitCode = 0
Push-Location $MobileDir
try {
    if (!(Test-Path ".dart_tool\package_config.json")) {
        & $FlutterExe pub get
    }

    # Prevent OneDrive ReadOnly attributes from blocking Gradle native lib merges
    $nativeLibsDir = Join-Path $MobileDir "build\app\intermediates\merged_native_libs"
    if (Test-Path $nativeLibsDir) {
        attrib -R "$nativeLibsDir" /S /D 2>$null
    }

    if ($InstallOnly) {
        if ($Release) {
            & $FlutterExe build apk --release
            $appExitCode = $LASTEXITCODE
            $apk = "build\app\outputs\flutter-apk\app-release.apk"
        } else {
            & $FlutterExe build apk --debug
            $appExitCode = $LASTEXITCODE
            $apk = "build\app\outputs\flutter-apk\app-debug.apk"
        }
        if ($appExitCode -eq 0 -and (Test-Path $apk)) {
            & $AdbPath -s $DeviceId install -r $apk
            $appExitCode = $LASTEXITCODE
            if ($appExitCode -eq 0) {
                & $AdbPath -s $DeviceId shell monkey -p com.ainterview.ainterview -c android.intent.category.LAUNCHER 1
                $appExitCode = $LASTEXITCODE
            }
        }
    } else {
        if ($Release) {
            & $FlutterExe run --release -d $DeviceId
        } else {
            & $FlutterExe run -d $DeviceId
        }
        $appExitCode = $LASTEXITCODE
    }
} finally {
    Pop-Location
}

Write-Host ""
Write-Host "Mobile app session ended (exit code: $appExitCode)." -ForegroundColor Gray
if (!$NoPause) { Read-Host "`nPress Enter to exit" }
exit $appExitCode
