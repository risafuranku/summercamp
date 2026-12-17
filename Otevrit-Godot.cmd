@echo off
cd /d "%~dp0"
set "GODOT=%~dp0.runtime\godot-4.8\Godot_v4.8-stable_mono_win64.exe"
if not exist "%GODOT%" set "GODOT=C:\Users\arnold\Downloads\Godot_v4.8-stable_mono_win64\Godot_v4.8-stable_mono_win64.exe"
start "" "%GODOT%" --editor --path "%~dp0godot"
