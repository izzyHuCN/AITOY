@echo off
REM 135-variant acceptance runner (file name keeps "21" on purpose) - see doll-test-21.ps1.
REM   doll-test-21.bat              menu
REM   doll-test-21.bat santa zh     run one variant
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0doll-test-21.ps1" %*
