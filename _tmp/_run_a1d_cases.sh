#!/bin/bash
set -u
cd /c/AITOY
run() {
  local name="$1" boot="$2" lv="$3"
  echo "################ CASE $name ################"
  powershell -NoProfile -ExecutionPolicy Bypass -File "C:/AITOY/tools/touch-test-verify.ps1" \
     -BootLog "C:/AITOY/_tmp/$boot" -ActionLog "C:/AITOY/_tmp/_a1d_empty.action.log" \
     -LevelFile "C:/AITOY/_tmp/$lv" -SkipDocker -DeviceId d0:cf:13:31:64:48 -OutDir "C:/AITOY/_tmp" \
     > "_tmp/_a1d_out_$name.txt" 2>&1
  echo "exit=$?"
  grep -a -A 2 "\[档位\]" "_tmp/_a1d_out_$name.txt"
  grep -a -A 3 "A1d " "_tmp/_a1d_out_$name.txt" | sed -n '1,8p'
}
run case1 _a1d_case1.boot.log _a1d_lv_custom.txt
run case2 _a1d_case2.boot.log _a1d_lv_custom.txt
run case3 _a1d_case3.boot.log _a1d_lv_custom.txt
run case4 _a1d_case4_v1.boot.log _a1d_lv_v1.txt
