@echo off
rem Ouvre le projet ROBOT ARENA dans l editeur Godot
start "" "%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe" --editor --path "%~dp0."
