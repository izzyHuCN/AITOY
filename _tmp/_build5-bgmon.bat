@echo off
setlocal enabledelayedexpansion
cd /d C:\AITOY
for %%P in (cookie_r25 santa bear_teddy elf cookie_r25_bgm) do (
  echo.
  echo ########## BUILD %%P ##########
  call C:\AITOY\build-test-profile.bat %%P
  echo ########## EXIT %%P = !ERRORLEVEL! ##########
)
echo ########## ALL DONE ##########
