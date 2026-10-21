@echo off
title GST Calculator India - Admin Panel Server
cd /d "%~dp0"

echo ==========================================================
echo   GST Calculator India - Admin Panel Server
echo ==========================================================
echo.
echo  Starting local server at http://localhost:8080/login.html
echo  Default Username: admin
echo  Default Password: admin@gst2026
echo.
echo  Opening Admin Login in your default browser...
echo.

start http://localhost:8080/login.html

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0server.ps1"

pause
