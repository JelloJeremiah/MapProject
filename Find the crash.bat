@echo off
rem Finds out why a graphics card freezes: writes a report, and can switch effects off one at a time.
rem For testing, a choice can be given: "Find the crash.bat" 2
setlocal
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
echo Find the crash
echo.
echo Start with 1. If it freezes, start this again and try 2.
echo If 2 does not freeze, try 3 to 7 to see which effect it is.
echo Play each one for as long as it usually takes to freeze.
echo.
echo   1  The game as in "Play safely", but with Vulkan and a full report
echo   2  All five effects below switched off
echo   3  No shadows
echo   4  No paint effect, outlines or glow
echo   5  No grass, trees or plants
echo   6  No particles, weather or leaves in the air
echo   7  No painted sky
echo   8  At most 60 frames per second
echo   9  Direct3D 12, exactly like "Play safely" (shorter report)
echo.
set "PICK=%~1"
if not defined PICK (
	choice /c 123456789 /n /m "Press a number: "
	call set "PICK=%%errorlevel%%"
)
set "DRIVER=vulkan --accurate-breadcrumbs"
set "LIMIT="
set "OFF="
if "%PICK%"=="2" set "OFF=without=all"
if "%PICK%"=="3" set "OFF=without=shadows"
if "%PICK%"=="4" set "OFF=without=paint"
if "%PICK%"=="5" set "OFF=without=plants"
if "%PICK%"=="6" set "OFF=without=particles"
if "%PICK%"=="7" set "OFF=without=sky"
if "%PICK%"=="8" set "LIMIT=--max-fps 60"
if "%PICK%"=="9" set "DRIVER=d3d12"
if not exist "crash_reports" mkdir "crash_reports"
for /f %%t in ('powershell -NoProfile -Command "Get-Date -Format yyyy-MM-dd_HH-mm-ss"') do set "STAMP=%%t"
set "REPORT=crash_reports\%STAMP%_choice_%PICK%.txt"
if not exist ".godot\imported" (
	echo Getting ready for the first time. This takes a minute.
	"%GAME%" --headless --path . --import >nul 2>&1
)
"%GAME%" --path . --rendering-driver %DRIVER% %LIMIT% --log-file "%REPORT%" %SAFE_EXTRA% -- low find_crash %OFF%
set "ENDED=%errorlevel%"
echo.
echo Asking Windows whether the graphics card stopped answering...
powershell -NoProfile -ExecutionPolicy Bypass -File "tools\crash_events.ps1" -Report "%REPORT%" -Since "%STAMP%" -Ended "%ENDED%"
echo.
echo The game has closed. The report is:
echo %CD%\%REPORT%
echo Please send that file, and say what you saw.
if "%~1"=="" pause
