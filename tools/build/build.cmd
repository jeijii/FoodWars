@echo off
rem Makes the finished game for Mac and Windows, in the builds folder. Double-click to run (Windows).
setlocal
set "GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe"
cd /d "%~dp0..\.."
if not exist "%APPDATA%\Godot\export_templates\4.8.stable" (
	echo Godot's export templates are missing.
	echo Open Godot, then Editor, Manage Export Templates, Download and Install. That is 1.35 GB, once.
	pause
	exit /b 1
)
if not exist builds\windows mkdir builds\windows
del /q builds\FoodWars-mac.zip builds\FoodWars-windows.zip builds\windows\FoodWars.* 2>nul
type nul > builds\.gdignore
start "" /wait "%GODOT%" --headless --path "%CD%" --import
start "" /wait "%GODOT%" --headless --path "%CD%" --export-release Mac builds/FoodWars-mac.zip
start "" /wait "%GODOT%" --headless --path "%CD%" --export-release Windows builds/windows/FoodWars.exe
if exist builds\windows\FoodWars.exe powershell -NoProfile -Command "Compress-Archive -Force builds/windows/* builds/FoodWars-windows.zip"
dir builds
pause
