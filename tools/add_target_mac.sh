#!/bin/bash
# add_target_mac.sh <mac>  — idempotent: append MAC to AITOY_TARGET_MACS and recreate the container
set -e
MAC="$1"
[ -z "$MAC" ] && { echo "usage: add_target_mac.sh <mac>"; exit 1; }
YML=/opt/xiaozhi/docker-compose.cloud.yml
CUR=$(sudo -n docker exec xiaozhi-esp32-server sh -c 'echo $AITOY_TARGET_MACS')
if echo "$CUR" | tr ',' '\n' | grep -qix "$MAC"; then
  echo "[skip] $MAC already in list"
else
  sudo -n python3 - "$MAC" <<'PY'
import re, sys, pathlib
mac = sys.argv[1]
p = pathlib.Path('/opt/xiaozhi/docker-compose.cloud.yml')
t = p.read_text()
m = re.search(r'(AITOY_TARGET_MACS:\s*[^#\n]*)', t)
if not m:
    sys.exit("AITOY_TARGET_MACS line not found")
line = m.group(1).rstrip()
new = line + ',' + mac
t = t[:m.start(1)] + new + t[m.end(1):]
p.write_text(t)
print("[ok] line ->", new[:120])
PY
  cd /opt/xiaozhi && sudo -n docker compose -f docker-compose.cloud.yml up -d --no-deps --force-recreate xiaozhi-esp32-server
fi
echo "=== now ==="
sudo -n docker exec xiaozhi-esp32-server sh -c 'echo $AITOY_TARGET_MACS'
sudo -n docker ps --filter name=xiaozhi-esp32-server --format '{{.Status}}'
