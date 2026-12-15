@echo off
rem Double-click to re-authorize Lark for the bot in this folder (its own Lark app only)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0lark-auth.ps1"
pause
