@echo off
rem Double-click to open the skin editor (Windows).
setlocal
set "GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe"
cd /d "%~dp0..\.."
start "" /wait "%GODOT%" --headless --path "%CD%" --import
start "" "%GODOT%" --path "%CD%" res://tools/skin_editor/skins.tscn
