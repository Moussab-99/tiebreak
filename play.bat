@echo off
rem Starts Drop Shot. Downloads Godot 4.8 into tools\godot the first time.
setlocal
cd /d "%~dp0"
set "FILE=Godot_v4.8-stable_win64.exe"
set "URL=https://github.com/godotengine/godot/releases/download/4.8-stable"
set "GODOT=tools\godot\%FILE%"
if exist "%GODOT%" goto ready
echo Getting Godot 4.8 (67 MB, only this once)...
if not exist tools\godot mkdir tools\godot
curl -fL -o "tools\godot\godot.zip" "%URL%/%FILE%.zip" || goto failed
curl -fsSL -o "tools\godot\sums.txt" "%URL%/SHA512-SUMS.txt" || goto failed
powershell -NoProfile -Command "$h=(Get-FileHash 'tools\godot\godot.zip' -Algorithm SHA512).Hash.ToLower(); if (-not (Select-String -Path 'tools\godot\sums.txt' -SimpleMatch ($h + '  %FILE%.zip') -Quiet)) { exit 1 }" || goto failed
powershell -NoProfile -Command "Expand-Archive -Force 'tools\godot\godot.zip' 'tools\godot'" || goto failed
del "tools\godot\godot.zip" "tools\godot\sums.txt"
:ready
if not exist .godot\imported (
	echo Preparing the game, only this once...
	"%GODOT%" --headless --path . --import >nul 2>&1
)
start "" "%GODOT%" --path . %*
exit /b 0
:failed
echo The download did not work. Check your internet connection and try again.
del /q "tools\godot\godot.zip" 2>nul
pause
exit /b 1
