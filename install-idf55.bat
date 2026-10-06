@echo off
rem Install the ESP-IDF v5.5 toolchain (needed by ESP-ADF v2.x) next to the
rem existing v6.1 tools. Tools are versioned side by side under C:\Espressif.
set MSYSTEM=
set IDF_TOOLS_PATH=C:\Espressif
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
cd /d C:\AITOY\esp-idf-5.5\tools
echo === installing tools for esp32s3 ===
python idf_tools.py install --targets=esp32s3
echo === creating python environment ===
python idf_tools.py install-python-env
echo === done, exit code %errorlevel% ===
