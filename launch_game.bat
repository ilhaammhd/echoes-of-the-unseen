@echo off
setlocal
REM Launches ECHOES OF THE UNSEEN on Windows.
REM Set GODOT_BIN if godot is not on your PATH.
if "%GODOT_BIN%"=="" set "GODOT_BIN=godot"

if "%1"=="--two-players" (
  echo Launching two local instances for single-PC Wi-Fi/loopback testing...
  start "" "%GODOT_BIN%" --path "%~dp0." --position 40,80
  start "" "%GODOT_BIN%" --path "%~dp0." --position 680,120
) else (
  echo Launching ECHOES OF THE UNSEEN...
  "%GODOT_BIN%" --path "%~dp0."
)
