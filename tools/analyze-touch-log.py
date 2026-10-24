"""Replay touch calibration logs without treating frozen samples as hardware failure."""
import argparse
import json
import re
from pathlib import Path


def analyze(text):
    channels = {}
    health = []
    timeout_channels = set()
    for line in text.splitlines():
        match = re.search(r"SCAN_HEALTH scans=(\d+) timeouts=(\d+)", line)
        if match:
            health.append(tuple(map(int, match.groups())))
            channel = re.search(r"timeout_channel=(\d+)", line)
            if int(match.group(2)) and channel:
                timeout_channels.add(int(channel.group(1)))
        match = re.search(
            r"\((\d+)\).*touch_cal:\s+(IO\d+)[-\w]*\s+(\d+)\s+(\d+)\s+([+-]?\d+(?:\.\d+)?)%",
            line,
        )
        if match:
            stamp, name, raw, base, delta = match.groups()
            channels.setdefault(name, []).append((int(stamp), int(raw), float(delta)))
    report = {
        "channels": {
            name: {
                "samples": len(rows),
                "duration_ms": rows[-1][0] - rows[0][0],
                "min": min(row[1] for row in rows),
                "max": max(row[1] for row in rows),
                "span": max(row[1] for row in rows) - min(row[1] for row in rows),
            }
            for name, rows in channels.items()
        },
        "scan_counters": health,
        "timeout_channels": sorted(timeout_channels),
    }
    if not channels:
        report.update(code="NO_SAMPLES", exit_code=6, conclusion="没有标定读数，不能判断触摸链路。")
    elif all(all(row[2] == -100.0 for row in rows) for rows in channels.values()):
        report.update(code="FSM_NO_VALID_DATA", exit_code=8,
                      conclusion="各通道始终为 -100%：状态机平滑值为零，采样链路尚未证实有效。不能据此判定硬件损坏或接线错误。")
    elif health and health[-1][0] == health[0][0]:
        report.update(code="SCAN_STALLED", exit_code=8,
                      conclusion="扫描完成计数没有增长，采样链路停滞；先检查驱动、中断和测量超时。")
    elif health and health[-1][1] > 0:
        report.update(code="MEASUREMENT_TIMEOUT", exit_code=8,
                      conclusion="检测到触摸测量超时（通道 " + ", ".join(map(str, sorted(timeout_channels))) +
                      "）；超时恢复让扫描继续，但不能把其他通道的冻结数据或故障通道采样当作正常验收。需单独排查该通路。")
    elif any(data["duration_ms"] < 5000 for data in report["channels"].values()):
        report.update(code="CAPTURE_TOO_SHORT", exit_code=7,
                      conclusion="有效读数不足五秒，不能当作完整触摸实验。")
    elif not health:
        report.update(code="SAMPLING_UNVERIFIED", exit_code=8,
                      conclusion="日志未提供扫描完成计数，无法确认读数是否实时更新。数值波动可能是噪声；固定数值也可能是采样停止，不能直接归因硬件。")
    else:
        report.update(code="SCANNING", exit_code=0,
                      conclusion="扫描完成计数在增长。仍需将按压时间、数值变化和触发事件对应起来，才能判断触摸效果。")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()
    report = analyze(args.log.read_text(encoding="utf-8-sig", errors="replace"))
    if args.json:
        print(json.dumps(report, ensure_ascii=True))
    else:
        print("  通道       样本       最小       最大       跨度    覆盖秒数")
        for name, row in report["channels"].items():
            print(f"  {name:8} {row['samples']:6} {row['min']:10} {row['max']:10} {row['span']:10} {row['duration_ms']/1000:9.1f}")
        print(f"  [{report['code']}] {report['conclusion']}")
    return report["exit_code"]


if __name__ == "__main__":
    raise SystemExit(main())
