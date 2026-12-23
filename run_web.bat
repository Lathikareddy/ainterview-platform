@echo off
title AInterview Web Runner
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run_web.ps1" %*
