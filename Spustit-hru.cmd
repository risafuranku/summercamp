@echo off
cd /d "%~dp0"
set "GODOT=%~dp0.runtime\godot-4.8\Godot_v4.8-stable_mono_win64.exe"
if not exist "%GODOT%" set "GODOT=C:\Users\arnold\Downloads\Godot_v4.8-stable_mono_win64\Godot_v4.8-stable_mono_win64.exe"
if not exist ".runtime" mkdir ".runtime"
start "" "%GODOT%" --path "%~dp0godot" --log-file "%~dp0.runtime\game.log"
