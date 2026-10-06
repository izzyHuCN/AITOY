@echo off
cd /d C:\AITOY\esp-spot\example\xiaozhi_wakeword_up
findstr /m /c:"touch pads ready (test mapping): nose=IO" build-test-v1b\xiaozhi.bin >nul
echo sc3_parens_errorlevel=%errorlevel%
findstr /m /c:"touch pads ready (test mapping)" build-test-v1b\xiaozhi.bin >nul
echo sc3b_errorlevel=%errorlevel%
findstr /m /c:"volume default=100 pin=1" build-test-v1b\xiaozhi.bin >nul
echo vol_errorlevel=%errorlevel%
findstr /m /c:"nosuchstring(1)" build-test-v1b\xiaozhi.bin >nul
echo neg_errorlevel=%errorlevel%
findstr /m /c:"motion desense: push_threshold_mg=180 push_min_hold_ms=45 push_gyro_gate_dps=58 shake_threshold_mg=1900 shake_min_peaks=3 shake_cooldown_ms=700 imu_push_cooldown_ms=1200" build-test-v1b\xiaozhi.bin >nul
echo desense_errorlevel=%errorlevel%
findstr /m /c:"touch sensitivity: threshold=0.05" build-test-v1b\xiaozhi.bin >nul
echo thresh_errorlevel=%errorlevel%
findstr /m /c:"sens level 9" build-test-v1b\xiaozhi.bin >nul
echo sens_errorlevel=%errorlevel%
findstr /v /b /c:"#" C:\AITOY\tools\touch-profiles.txt
echo profile_rows_errorlevel=%errorlevel%
exit /b 0
