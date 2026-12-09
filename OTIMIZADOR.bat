@echo off
rem Abre o Orbis (se o Orbis.exe ainda nao existir, ele e criado pelo app\compilar.ps1)
if not exist "%~dp0Orbis.exe" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0app\compilar.ps1"
start "" "%~dp0Orbis.exe"
