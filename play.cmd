@echo off
setlocal
set "GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe"
rem New textures and sounds have to be imported once after every update.
start "" /wait "%GODOT%" --headless --path "%~dp0." --import
start "" "%GODOT%" --path "%~dp0."
