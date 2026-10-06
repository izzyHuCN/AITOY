# -*- coding: utf-8 -*-
"""生成三档灵敏度 sdkconfig（只在本机 _tmp 下跑，产物写进工程目录）"""
import os
import re

XZ = r'C:\AITOY\esp-spot\example\xiaozhi_wakeword_up'
base_path = os.path.join(XZ, 'sdkconfig.console-test')
base = open(base_path, 'r', encoding='utf-8').read()

LEVELS = {
    2: dict(threshold_milli=35, charge_times=None, sample_period=None,
            smooth=None, baseline=None, scale=None,
            title='档2：只降阈值（单变量）'),
    3: dict(threshold_milli=15, charge_times=468, sample_period=8,
            smooth=600, baseline=40, scale=None,
            title='档3：阈值 0.015 + 时序/滤波加灵敏'),
    4: dict(threshold_milli=8, charge_times=468, sample_period=8,
            smooth=600, baseline=40, scale=None,
            title='档4：阈值 0.008 + 时序/滤波加灵敏'),
}

BANNER = (
    "\n#\n"
    "# ==========================================================================\n"
    "#  触摸灵敏度档位 {lvl} - {title}\n"
    "#  这份 sdkconfig = sdkconfig.console-test（中文唤醒+智控台+触摸测试映射）\n"
    "#                  + 下面这些只影响触摸的值。生产四份 sdkconfig 一个字没动。\n"
    "#  产物目录：build-test-s{lvl}/xiaozhi.bin（build-test-sens.bat {lvl} 编它）\n"
    "#  阈值单位 1/1000：{milli} = 0.{milli3} -> 变化率 {pct}% 就算摸到\n"
    "# ==========================================================================\n"
)


def render(lvl, cfg):
    out = base
    adds = ['CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI=%d' % cfg['threshold_milli'],
            'CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL=%d' % lvl]
    if cfg['charge_times'] is not None:
        adds.append('CONFIG_ESP_SPOT_TOUCH_CHARGE_TIMES=%d' % cfg['charge_times'])
    if cfg['sample_period'] is not None:
        adds.append('CONFIG_ESP_SPOT_TOUCH_SAMPLE_PERIOD_MS=%d' % cfg['sample_period'])

    anchor = 'CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING=y'
    assert anchor in out, 'anchor missing'
    out = out.replace(anchor, anchor + '\n' + '\n'.join(adds), 1)

    def setval(name, val):
        nonlocal out
        pat = re.compile(r'^(%s)=.*$' % re.escape(name), re.M)
        assert pat.search(out), name + ' not found'
        out = pat.sub('%s=%d' % (name, val), out, count=1)

    if cfg['smooth'] is not None:
        setval('CONFIG_TOUCH_BUTTON_SENSOR_SMOOTH_COEF_X1000', cfg['smooth'])
    if cfg['baseline'] is not None:
        setval('CONFIG_TOUCH_BUTTON_SENSOR_BASELINE_COEF_X1000', cfg['baseline'])
    if cfg['scale'] is not None:
        setval('CONFIG_TOUCH_BUTTON_SENSOR_SCALE_FACTOR', cfg['scale'])

    out += BANNER.format(lvl=lvl, title=cfg['title'], milli=cfg['threshold_milli'],
                         milli3='%03d' % cfg['threshold_milli'],
                         pct=('%g' % (cfg['threshold_milli'] / 10.0)))
    return out


for lvl, cfg in LEVELS.items():
    dst = os.path.join(XZ, 'sdkconfig.console-test-s%d' % lvl)
    with open(dst, 'w', encoding='utf-8', newline='\n') as f:
        f.write(render(lvl, cfg))
    print('wrote', dst, os.path.getsize(dst), 'bytes')
