#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")"

image=artifacts/remapper_nrf52840dongle
zephyr=build/nrf52840dongle/firmware-bluetooth/zephyr
grep -xi 'CONFIG_FLASH_LOAD_OFFSET=0x1000' "$zephyr/.config"
grep -xi 'CONFIG_FLASH_LOAD_SIZE=0xdb000' "$zephyr/.config"
grep -x 'CONFIG_SETTINGS_NVS=y' "$zephyr/.config"
grep -F 'zephyr,settings-partition = &storage_partition;' "$zephyr/zephyr.dts"
grep -A3 -E 'storage_partition: partition@dc000[[:space:]]*\{' "$zephyr/zephyr.dts" \
  | grep -E 'reg = <[[:space:]]*0xdc000[[:space:]]+0x4000[[:space:]]*>'
python3 -m pip install --target "$RUNNER_TEMP/intelhex" intelhex==2.3.0
PYTHONPATH="$RUNNER_TEMP/intelhex" python3 - "$image.hex" <<'PY'
import sys
from intelhex import IntelHex

image = IntelHex(sys.argv[1])
start, end = image.minaddr(), image.maxaddr()
print(f"Application HEX range (inclusive): {start:#x}–{end:#x}")
if start != 0x1000 or end >= 0xDC000:
    sys.exit("PCA10059 image overlaps a reserved flash region or has the wrong entry address")
PY
nordic_url=https://files.nordicsemi.com/artifactory/swtools/external/nrfutil
platform=x86_64-unknown-linux-gnu
export NRFUTIL_BOOTSTRAP_TARBALL_PATH="$RUNNER_TEMP/nrfutil-core.tar.gz"
curl -fsSL "$nordic_url/packages/nrfutil/nrfutil-$platform-9.0.0.tar.gz" \
  --output "$NRFUTIL_BOOTSTRAP_TARBALL_PATH"
curl -fsSL "$nordic_url/executables/$platform/nrfutil-$platform-1.4.2-8a9090a" \
  --output "$RUNNER_TEMP/nrfutil"
chmod +x "$RUNNER_TEMP/nrfutil"
export PATH="$RUNNER_TEMP:$PATH"
nrfutil --version
nrfutil install nrf5sdk-tools=1.1.0
mkdir -p "$RUNNER_TEMP/dongle"
cp "$image.hex" "$RUNNER_TEMP/dongle/"
package="$RUNNER_TEMP/dongle/${image##*/}.zip"
nrfutil nrf5sdk-tools pkg generate --hw-version 52 --sd-req 0x00 \
  --application-version 1 --application "$image.hex" "$package"
nrfutil nrf5sdk-tools pkg display "$package"
python3 - "$package" <<'PY'
import json
import sys
from zipfile import ZipFile

with ZipFile(sys.argv[1]) as archive:
    manifest = json.loads(archive.read("manifest.json"))["manifest"]
    if set(manifest) != {"application"}:
        sys.exit("PCA10059 DFU package must contain only an application")
PY
