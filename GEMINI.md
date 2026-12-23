# Workspace Instructions — AInterview Platform

## Repository Layout
- `mobile_app/` — Flutter Android mobile application (`com.ainterview.ainterview`).
- `web_app/` — React + Vite + TypeScript web application.
- `run_mobile.ps1` / `run_mobile.bat` — Smart mobile runner script (auto-detects USB Android phone or launches the `AInterview_Pixel_6` emulator, waits for boot, and runs `mobile_app`).
- `run_web.ps1` / `run_web.bat` / root `package.json` — Runs `web_app` (supports `npm run dev` directly from the workspace root or inside `web_app/`).

## Running the Web App
When the user asks to run, start, or build the web app:
- From the workspace root: `npm run dev` (forwarded to `web_app/` via root `package.json`) or `.\run_web.ps1 -NoPause`.
- Or inside `web_app/`: `npm run dev` (starts Vite on `http://localhost:5173`).

## Running the Mobile App from Commands Here
When the user asks to run, start, open, or launch the mobile app:
1. Run `.\run_mobile.ps1 -NoPause` (or `.\run_mobile.ps1 -NoPause -InstallOnly` to build, install, and launch the app directly on the device without keeping an interactive `flutter run` session attached).
2. Because the Flutter SDK (`C:\Users\lathi\flutter\bin\flutter.bat`) and Android SDK (`C:\Users\lathi\Android\Sdk`) reside outside the workspace, commands invoking `flutter`, `adb`, `emulator`, or `run_mobile.ps1` must use `BypassSandbox: true`.
3. If launching the emulator or `flutter run` in the background from the agent, use `IsDaemon: true` so the emulator/app remains running after the command returns, or use `-InstallOnly` after ensuring the emulator daemon is running.
4. For more details and troubleshooting steps, read `.agents/skills/run-mobile-app/SKILL.md`.
