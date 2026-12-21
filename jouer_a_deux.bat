@echo off
rem Essai du jeu en ligne sur un seul PC : deux fenetres du jeu, reliees par Internet.
rem Fenetre 1 : En ligne, Creer. Fenetre 2 : En ligne, Rejoindre, avec le code de la fenetre 1.
set "JEU=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe"
start "" "%JEU%" --path "%~dp0." --windowed --resolution 960x540 --position 0,60
start "" "%JEU%" --path "%~dp0." --windowed --resolution 960x540 --position 960,60
