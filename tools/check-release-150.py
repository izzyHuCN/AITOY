"""Validate every real menu preparation plan and its release assets, without hardware."""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
MARKERS = (
    b"local arbitration revision=3: cloud first; touch/bgm latest request wins",
    b"touch fault guard enabled:",
    b"touch sensitivity: threshold=0.045 milli=45 (sens level 9)",
    b"touch filter: on (blank 300ms, debounce 3, cooldown 500ms, latest-request)",
    b"bgm touch sensitivity: threshold=0.080",
    b"Deep sleep disabled (CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0)",
)


def decode(raw):
    try:
        return raw.decode("utf-8-sig")
    except UnicodeDecodeError:
        return raw.decode("cp936")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path, default=ROOT / "_tmp/rollout-20261009/release-150-report.json")
    parser.add_argument("--plans-only", action="store_true", help="Source-stage plan check; not a release pass")
    args = parser.parse_args()
    spec = importlib.util.spec_from_file_location("pack_check", ROOT / "doll-voice/verify-pack-contents.py")
    pack_check = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(pack_check)
    voices = json.loads((ROOT / "doll-voice/voices.json").read_text(encoding="utf-8"))
    profiles = {}
    for raw in (ROOT / "tools/touch-profiles.txt").read_text(encoding="utf-8-sig").splitlines():
        raw = raw.strip()
        if not raw or raw.startswith("#"):
            continue
        fields = [part.strip() for part in raw.split("|")]
        if len(fields) >= 8 and fields[0] != "product_tag":
            profiles.setdefault(fields[1], fields)
    rows, binary_cache = [], {}
    for role in [key for key in voices if not key.startswith("_")]:
        for lang in ("zh", "en", "es"):
            label = f"{role}-{lang}"
            row = {"slot": label, "errors": []}
            errors = row["errors"]
            try:
                command = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                           str(ROOT / "tools/loadtest/prep-group.ps1"), "-Role", role,
                           "-Lang", lang, "-Line", "console", "-PlanOnly"]
                result = subprocess.run(command, capture_output=True, cwd=ROOT, timeout=45)
                if result.returncode:
                    raise ValueError(f"PlanOnly failed ({result.returncode}): {decode(result.stderr)[-500:]}")
                plan = json.loads(decode(result.stdout))
                row["plan"] = plan
                checks = {"role": role, "lang": lang, "line": "console",
                          "firmware_lang": "zh" if lang == "zh" else "en",
                          "agent_code": f"ag_{role}_{lang}"}
                for key, want in checks.items():
                    if plan.get(key) != want:
                        errors.append(f"{key}: {plan.get(key)!r} != {want!r}")
                profile = profiles.get(role)
                want_profile = profile[0] if profile else None
                if plan.get("profile") != want_profile:
                    errors.append(f"profile: {plan.get('profile')!r} != first product profile {want_profile!r}")
                project = ROOT / "esp-spot/example/xiaozhi_wakeword_up"
                if want_profile:
                    build_name = ("build-" if lang == "zh" else "build-en-") + want_profile
                    sdk_name = ("sdkconfig.console-" if lang == "zh" else "sdkconfig.console-en-") + want_profile
                else:
                    build_name = "build-console" if lang == "zh" else "build-console-en"
                    sdk_name = "sdkconfig.console" if lang == "zh" else "sdkconfig.console-en"
                if Path(plan["bin"]).resolve() != (project / build_name / "xiaozhi.bin").resolve():
                    errors.append("firmware path does not match product profile/model language")
                if Path(plan["sdk"]).resolve() != (project / sdk_name).resolve():
                    errors.append("sdkconfig path does not match product profile/model language")
                want_mapping = dict(zip(("IO3", "IO9", "IO13", "IO14"),
                                        profile[4:8] if profile else ("nose", "hat", "belly", "neck")))
                if plan.get("mapping") != want_mapping:
                    errors.append(f"mapping: {plan.get('mapping')!r} != {want_mapping!r}")
                pack = Path(plan["pack"])
                expected_pack = ROOT / f"doll-voice/packs/{label}-assets.bin"
                if pack.resolve() != expected_pack.resolve():
                    errors.append("pack path does not match role/language")
                count, _, files = pack_check.read_pack(pack)
                if count != 21:
                    errors.append(f"pack file count {count} != 21")
                mn = json.loads(files["index.json"])["multinet_model"]
                want_mn = "cn" if lang == "zh" else "en"
                if mn.get("language") != want_mn or mn.get("threshold") != 0.14:
                    errors.append("pack model language or 0.14 wake threshold mismatch")
                wake = mn.get("commands", [{}])[0]
                cfg = voices[role][lang]
                if wake.get("command") != cfg["wake"] or wake.get("text") != cfg["wake_display"]:
                    errors.append("pack wake command/display differs from voices.json")
                row["pack_sha256"] = hashlib.sha256(pack.read_bytes()).hexdigest()
                sdk = Path(plan["sdk"])
                if not sdk.is_file():
                    errors.append("referenced sdkconfig missing")
                elif not args.plans_only:
                    config = sdk.read_text(encoding="utf-8-sig")
                    for key in ("CONFIG_CUSTOM_WAKE_WORD_THRESHOLD=14", "CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI=45",
                                "CONFIG_ESP_SPOT_BGM_HOLD_MS=1000", "CONFIG_ESP_SPOT_TOUCH_FILTER=y",
                                "CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0",
                                f"CONFIG_SR_MN_{'CN' if lang == 'zh' else 'EN'}_MULTINET7_QUANT=y"):
                        if key not in config.splitlines():
                            errors.append("sdk missing " + key)
                if not args.plans_only:
                    binary = Path(plan["bin"])
                    cache_key = str(binary.resolve())
                    if cache_key not in binary_cache:
                        data = binary.read_bytes()
                        binary_cache[cache_key] = {"sha256": hashlib.sha256(data).hexdigest(),
                            "bytes": len(data), "errors": ["bin missing " + m.decode() for m in MARKERS if m not in data]
                            + (["diagnostic firmware present"] if b"MICPROBE" in data or b"MIC_TEST:" in data else [])}
                        header = binary.parent / "config/sdkconfig.h"
                        compiled = header.read_text(encoding="utf-8-sig") if header.is_file() else ""
                        if not header.is_file():
                            binary_cache[cache_key]["errors"].append("compiled sdkconfig header missing")
                        for key in ("#define CONFIG_CUSTOM_WAKE_WORD_THRESHOLD 14",
                                    "#define CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI 45",
                                    "#define CONFIG_ESP_SPOT_BGM_HOLD_MS 1000",
                                    "#define CONFIG_ESP_SPOT_TOUCH_FILTER 1",
                                    "#define CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT 0",
                                    f"#define CONFIG_SR_MN_{'CN' if lang == 'zh' else 'EN'}_MULTINET7_QUANT 1"):
                            if key not in compiled.splitlines():
                                binary_cache[cache_key]["errors"].append("compiled header missing " + key)
                        if profile:
                            if b"bgm=hold1s" not in data:
                                binary_cache[cache_key]["errors"].append("profile bin missing bgm=hold1s")
                            counts = {"belly": 4, "hand": 2, "foot": 2, "head": 2,
                                      "nose": 2, "hat": 1, "neck": 1, "off": 0, "default": 0}
                            marker = "touch pads ready (profile): " + " ".join(
                                f"{pin}={function}({counts[function]})" for pin, function in want_mapping.items())
                            if marker.encode() not in data:
                                binary_cache[cache_key]["errors"].append("binary profile mapping differs from plan")
                    row["firmware"] = binary_cache[cache_key]
                    errors.extend(row["firmware"]["errors"])
            except Exception as exc:
                errors.append(str(exc))
            row["ok"] = not errors
            rows.append(row)
            if len(rows) % 15 == 0:
                print(f"Checked {len(rows)}/150 plans; failures={sum(not r['ok'] for r in rows)}", flush=True)
    failed = sum(not row["ok"] for row in rows)
    report = {"mode": "plans_only" if args.plans_only else "strict_release", "count": len(rows),
              "ok": len(rows) == 150 and not failed, "failed": failed,
              "unique_firmware_count": len(binary_cache), "plans": rows}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(f"{'PASS' if report['ok'] else 'FAIL'}: {len(rows)} plans, {failed} failures; report={args.report}")
    for row in rows:
        if row["errors"]:
            print(row["slot"] + ": " + "; ".join(row["errors"]))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
