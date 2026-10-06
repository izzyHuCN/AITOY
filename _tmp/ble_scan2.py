# -*- coding: utf-8 -*-
"""看广播包原始内容（local_name 直接取自广播/扫描响应）。"""
import asyncio
from bleak import BleakScanner

async def main():
    print('扫描 12 秒…')
    devices = await BleakScanner.discover(timeout=12.0, return_adv=True)
    for addr, (dev, adv) in devices.items():
        mfd = adv.manufacturer_data or {}
        if 65535 in mfd and mfd[65535].hex().startswith('d0cf13316538'):
            print('>>> 兔子广播:')
            print('    adv.local_name =', repr(adv.local_name))
            print('    dev.name       =', repr(dev.name))
            print('    rssi           =', adv.rssi)
            print('    mfd            =', {k: v.hex() for k, v in mfd.items()})

asyncio.run(main())
