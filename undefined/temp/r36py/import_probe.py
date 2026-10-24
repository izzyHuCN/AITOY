import os, sys
mirror = sys.argv[1]
def rd(rel):
    try:
        with open(os.path.join(mirror, rel), encoding="utf-8") as fh: return fh.read()
    except OSError: return ""
s = rd("opt/xiaozhi-esp32-server/core/handle/sendAudioHandle.py")
r = rd("opt/xiaozhi-esp32-server/core/utils/audioRateController.py")
m = rd("opt/xiaozhi-esp32-server/patches/aitoy_music_route.py")
pol = "0.05" if "SUPERSEDE_POLL_INTERVAL = 0.05" in s else "NA"
has_cancel = "def cancel_pending" in r; has_pause = "_handle_pause" in m; has_resume = "RESUME_GONE_ZH" in m
if pol == "NA" or not (has_cancel and has_pause and has_resume):
    sys.stderr.write("ImportError: fake container modules lack expected markers\n"); sys.exit(1)
print("IMPORT_OK", pol, has_cancel, has_pause, has_resume)
