#!/usr/bin/env bash
set -euo pipefail
PROJECT_ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
ARDUINO_CLI=${ARDUINO_CLI:-arduino-cli}
"$ARDUINO_CLI" compile \
  --fqbn 'esp32:esp32:esp32s3:USBMode=hwcdc,CDCOnBoot=default,FlashSize=4M,PartitionScheme=no_fs' \
  --output-dir "$PROJECT_ROOT/build" "$PROJECT_ROOT"
