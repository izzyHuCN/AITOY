#!/bin/bash
# Fetch the ESP-IDF v5.5 submodules that a networking/audio build needs.
# The gitee mirror does not ship submodules and its relative URLs point at
# gitee paths that are not public, so rewrite them to GitHub (which is
# reachable through the user's ghfast proxy) and initialise them.
set -e
IDF55=/c/AITOY/esp-idf-5.5
cd "$IDF55"

WANTED="components/bootloader/subproject/components/micro-ecc/micro-ecc
components/spiffs/spiffs
components/json/cJSON
components/mbedtls/mbedtls
components/lwip/lwip
components/mqtt/esp-mqtt
components/protobuf-c/protobuf-c
components/esp_wifi/lib
components/esp_phy/lib
components/heap/tlsf
components/esp_coex/lib"

for path in $WANTED; do
    # read the relative URL from .gitmodules and turn ../../org/repo.git into a GitHub URL
    rel=$(awk -v p="$path" '
        $1 == "[submodule" { sub(/^\[submodule "/, ""); sub(/"\]$/, ""); cur=$0 }
        cur == p && $1 == "url" { print $3 }' .gitmodules)
    if [ -z "$rel" ]; then
        echo "!! no url found for $path"
        continue
    fi
    gh="https://github.com/${rel#../../}"
    echo "== $path -> $gh"
    git config "submodule.$path.url" "$gh"
    git submodule update --init --depth 1 "$path" 2>&1 | tail -2
done

echo "=== summary ==="
for path in $WANTED; do
    if [ -n "$(ls -A "$IDF55/$path" 2>/dev/null | head -1)" ]; then
        echo "OK   $path"
    else
        echo "EMPTY $path"
    fi
done
