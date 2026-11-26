@echo off
rem Double-click: opens the Project Updater window for this folder.
rem Add "cli" as argument to run without the window (log in the console).
rem Add "addons" to update only the add-ons (submodules), not the project itself
rem (also launched by the "Update add-ons" button of Godot, addons/tools_check).
if /i "%~1"=="cli" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\updater\updater.ps1" -Root "%~dp0." -NoWindow
  pause
) else if /i "%~1"=="addons" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\updater\updater.ps1" -Root "%~dp0." -AddonsOnly
  pause
) else (
  start "" powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0tools\updater\updater.ps1" -Root "%~dp0."
)
