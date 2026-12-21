@echo off
setlocal
REM Runs the offline Godot 4 regression suite on Windows.
if "%GODOT_BIN%"=="" set "GODOT_BIN=godot"
"%GODOT_BIN%" --headless --path "%~dp0.." res://tests/test_scene.tscn
exit /b %ERRORLEVEL%
