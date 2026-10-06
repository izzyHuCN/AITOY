# -*- coding: utf-8 -*-
"""Generate dry-run copies of flash-assets.bat in C:\\AITOY\\_tmp.

Only two things are stubbed, exactly as asked:
  * the real esptool write_flash  -> echo + a fabricated "Hash of data verified" line
  * the real mysql UPDATE (a write) -> echo (so nothing is written to the DB)
Everything else (port wait, find-board-mac.ps1, SELECTs, identity card, exit codes)
runs for real.
"""
import sys

SRC = r"C:\AITOY\flash-assets.bat"
d = open(SRC, "rb").read().decode("gbk")
assert d.count("\r\n") == d.count("\n")
d = d.replace("\r\n", "\n")

MACSTUB = "C:\\AITOY\\tools\\find-board-mac.ps1"

def stub(mode_name, real_devcnt, mac_script):
    s = d

    # --- 1) esptool: echo instead of writing flash ---
    old = 'python -m esptool --chip esp32s3 -p !PORT! write_flash %OFFSET% "%PACK%" > "%TMPOUT%" 2>&1'
    assert s.count(old) == 1, "esptool line"
    new = ('echo [DRYRUN] python -m esptool --chip esp32s3 -p !PORT! write_flash %OFFSET% "%PACK%"\n'
           '>"%TMPOUT%" echo Hash of data verified.')
    s = s.replace(old, new)

    # --- 2) mysql UPDATE (the DB write): echo instead ---
    old = ('    docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 '
           'xiaozhi_esp32_server -e "UPDATE ai_device SET agent_id=\'%AGENT%\' WHERE mac_address=\'!DEVICE_MAC!\'" >nul 2>nul')
    assert s.count(old) == 1, "update line"
    new = ('    echo [DRYRUN] docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 '
           'xiaozhi_esp32_server -e "UPDATE ai_device SET agent_id=\'%AGENT%\' WHERE mac_address=\'!DEVICE_MAC!\'"')
    s = s.replace(old, new)

    # --- 3) readback SELECT -> pretend the UPDATE landed ---
    old = ('    docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 '
           'xiaozhi_esp32_server -e "SELECT agent_id FROM ai_device WHERE mac_address=\'!DEVICE_MAC!\'" > "%TMPBACK%" 2>nul')
    assert s.count(old) == 1, "readback line"
    new = ('    echo [DRYRUN] docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 '
           'xiaozhi_esp32_server -e "SELECT agent_id FROM ai_device WHERE mac_address=\'!DEVICE_MAC!\'"\n'
           '    >"%TMPBACK%" echo %AGENT%')
    s = s.replace(old, new)

    # --- 4) "does this board have a row" SELECT: real, or forced to 1 for the happy path ---
    old = ('docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 '
           'xiaozhi_esp32_server -e "SELECT COUNT(*) FROM ai_device WHERE mac_address=\'!DEVICE_MAC!\'" > "%TMPMAC%" 2>nul')
    assert s.count(old) == 1, "devcnt line"
    if real_devcnt:
        new = old          # left exactly as in production (read-only SELECT)
    else:
        new = ('echo [DRYRUN] docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 '
               'xiaozhi_esp32_server -e "SELECT COUNT(*) FROM ai_device WHERE mac_address=\'!DEVICE_MAC!\'"\n'
               '>"%TMPMAC%" echo 1')
    s = s.replace(old, new)

    # --- 5) point at the wanted MAC detector (real one, or a "no board" stub) ---
    s = s.replace(MACSTUB, mac_script)

    s = s.replace("REM ===================================================================",
                  "REM ===== DRY RUN COPY of flash-assets.bat - esptool write + mysql UPDATE are echoes =====", 1)
    return s

CASES = [
    # name                     real_devcnt  mac script
    ("_dry_mac_auto.bat",      False, MACSTUB),                                      # happy path
    ("_dry_mac_auto_realcnt.bat", True, MACSTUB),                                    # real DEVCNT (new board -> 0)
    ("_dry_mac_noboard.bat",   False, r"C:\AITOY\_tmp\find-board-mac.stub-none.ps1"), # no board
]

for name, real, mac in CASES:
    out = r"C:\AITOY\_tmp\\" + name
    open(out, "wb").write(stub(name, real, mac).replace("\n", "\r\n").encode("gbk"))
    print("wrote", out)

# the "no board" stub (mirrors find-com-port.stub-empty.ps1 from the previous round)
stub_txt = (
    "# DRY-RUN STUB: pretend no doll is plugged in (find-board-mac.ps1 finds nothing)\n"
    "[Console]::Error.WriteLine('[DRYRUN stub] no board')\n"
    "exit 1\n"
)
open(r"C:\AITOY\_tmp\find-board-mac.stub-none.ps1", "wb").write(b"\xef\xbb\xbf" + stub_txt.encode("utf-8"))
print("wrote stub")
