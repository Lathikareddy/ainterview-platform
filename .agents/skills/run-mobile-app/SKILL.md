---
name: run-mobile-app
description: >-
  Run, build, or install the AInterview Flutter Android mobile app (`mobile_app/`)
  on a connected Android device or the `AInterview_Pixel_6` Android emulator.
  Use whenever the user asks to run, launch, start, or test the mobile app.
---

# Run AInterview Mobile App

## Prerequisites & Paths
- Project directory: `mobile_app/`
- Runner script: `run_mobile.ps1` (and `run_mobile.bat`) in the workspace root
- Flutter SDK: `C:\Users\lathi\flutter\bin\flutter.bat`
- Android SDK: `C:\Users\lathi\Android\Sdk` (`platform-tools\adb.exe`, `emulator\emulator.exe`)
- Default AVD: `AInterview_Pixel_6`

> Note: `flutter`, `adb`, and `emulator` live outside the workspace, so terminal tool calls running them require `BypassSandbox: true`.

## Standard Launch Procedure
1. Check if a device/emulator is already online:
   `C:\Users\lathi\Android\Sdk\platform-tools\adb.exe devices`
2. If no device is listed, start the emulator as a daemon (`IsDaemon: true` in agent tool calls, or `Start-Process` in a user terminal):
   `C:\Users\lathi\Android\Sdk\emulator\emulator.exe -avd AInterview_Pixel_6`
3. Wait until Android finishes booting (`sys.boot_completed` equals `1`):
   `C:\Users\lathi\Android\Sdk\platform-tools\adb.exe wait-for-device`
   `C:\Users\lathi\Android\Sdk\platform-tools\adb.exe shell getprop sys.boot_completed`
4. Run the mobile app:
   - Interactive dev mode (with hot reload):
     `.\run_mobile.ps1 -NoPause` (or `cd mobile_app; flutter run -d <deviceId>`)
   - Build + install + launch APK and return immediately:
     `.\run_mobile.ps1 -NoPause -InstallOnly`

## Common Flags for `run_mobile.ps1`
- `-PhoneOnly`: Wait for a physical USB Android phone instead of launching the emulator.
- `-EmulatorName <name>`: Specify a different AVD name (default: `AInterview_Pixel_6`).
- `-InstallOnly`: Build APK, install via `adb install -r`, and launch `com.ainterview.ainterview`.
- `-Release`: Build/run in release mode instead of debug mode.
- `-NoPause`: Skip the "Press Enter to exit" prompt at the end.
