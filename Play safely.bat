@echo off
rem For graphics cards that crash: Direct3D 12 instead of Vulkan, Low quality, in a window.
cd /d "%~dp0"
set "GAME=Godot\Godot_v4.8-stable_win64_console.exe"
rem It also works when Godot was unzipped straight into this folder.
if not exist "%GAME%" if exist "Godot_v4.8-stable_win64_console.exe" set "GAME=.\Godot_v4.8-stable_win64_console.exe"
if not exist "%GAME%" (
	echo Godot was not found. Unzip Godot 4.8 so that this file exists:
	echo %CD%\%GAME%
	pause
	exit /b 1
)
if not exist ".godot\imported" (
	echo Getting ready for the first time. This takes a minute.
	"%GAME%" --headless --path . --import >nul 2>&1
)
"%GAME%" --path . --rendering-driver d3d12 --log-file safe_log.txt %SAFE_EXTRA% -- low
echo.
echo The game has closed. If it crashed, send the file safe_log.txt from this folder.
pause
