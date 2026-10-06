# -*- coding: utf-8 -*-
"""用电脑蓝牙扫描，验证手机上 nRF 的广播是否真的在发。"""
import asyncio
from bleak import BleakScanner

async def main():
    print('扫描 12 秒…（保持 nRF 的广播开关开着）')
    devices = await BleakScanner.discover(timeout=12.0, return_adv=True)
    found = False
    for addr, (dev, adv) in devices.items():
        name = (dev.name or adv.local_name or '')
        mfd = adv.manufacturer_data or {}
        if 'AIToy' in name or '316538' in name or 65535 in mfd:
            found = True
            print('>>> 找到:', repr(name), addr, '| mfd:', {k: v.hex() for k, v in mfd.items()})
    if not found:
        print('未找到 AIToy。附近共', len(devices), '台 BLE 设备，示例：')
        for addr, (dev, adv) in list(devices.items())[:8]:
            print('  -', repr(dev.name), addr)

asyncio.run(main())
