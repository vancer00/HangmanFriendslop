@echo off
cd /d "%~dp0"
if exist "build\HangmanFriendslop.exe" (
    start "" "build\HangmanFriendslop.exe"
) else (
    ".tools\godot4\Godot_v4.4.1-stable_win64.exe" --path "%~dp0"
)
