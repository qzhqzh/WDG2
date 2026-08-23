@echo off
setlocal
pushd "%~dp0"
set "PROJECT_DIR=%CD%"
set "GODOT_EXE=%PROJECT_DIR%\.tools\godot-4.7.2\Godot_v4.7.2-stable_win64.exe"

if not exist "%GODOT_EXE%" (
  echo [WDG2] Godot 4.7.2 was not found:
  echo %GODOT_EXE%
  echo.
  echo Extract Godot_v4.7.2-stable_win64.exe.zip into .tools\godot-4.7.2 first.
  pause
  exit /b 1
)

"%GODOT_EXE%" --editor --path "%PROJECT_DIR%" %*
