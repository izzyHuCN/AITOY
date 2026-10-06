# -*- coding: utf-8 -*-
"""看广播原始 AD 段（区分：名字段 0x08/0x09 与厂商段 0xFF）。"""
import time
from winrt.windows.devices.bluetooth.advertisement import (
    BluetoothLEAdvertisementWatcher, BluetoothLEScanningMode)

seen = set()
def on_recv(_s, args):
    adv = args.advertisement
    key = adv.local_name
    for sec in adv.data_sections:
        d = bytes(sec.data)
        if len(d) >= 1 and d[0] in (0x08, 0x09, 0xFF):
            tag = {0x08: 'ShortName', 0x09: 'CompleteName', 0xFF: 'Mfd'}[d[0]]
            line = f'{tag}: {d.hex()}'
            if line not in seen:
                seen.add(line)
                print(f'[{adv.local_name}] {line}')

w = BluetoothLEAdvertisementWatcher()
w.scanning_mode = BluetoothLEScanningMode.ACTIVE
w.add_received(on_recv)
w.start()
print('扫描 12 秒（ACTIVE，含扫描响应）…')
time.sleep(12)
w.stop()
if not seen:
    print('（没收到相关广播段）')
