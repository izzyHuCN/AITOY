@echo off
setlocal enabledelayedexpansion
set "F=C:\AITOY\_tmp\_eat_test.txt"
echo --- for /f tokens=1-4 on a UTF-8 file (console CP 936) ---
for /f "usebackq tokens=1-4 delims=|" %%a in ("%F%") do (
    echo a=[%%a] d=[%%d]
)
echo --- per-field count via tokens=1,* loop ---
for /f "usebackq tokens=1,* delims=|" %%a in ("%F%") do echo first=[%%a] rest=[%%b]
chcp
exit /b 0
