"""Build and validate accepted firmware variants; never flash a board."""
import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "esp-spot/example/xiaozhi_wakeword_up"
MARKERS = (
    b"local arbitration revision=3: cloud first; touch/bgm latest request wins",
    b"touch fault guard enabled:",
    b"touch sensitivity: threshold=0.045 milli=45 (sens level 9)",
    b"touch filter: on (blank 300ms, debounce 3, cooldown 500ms, latest-request)",
    b"bgm touch sensitivity: threshold=0.080",
    b"Deep sleep disabled (CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0)",
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tags", default="")
    parser.add_argument("--langs", default="zh,en")
    parser.add_argument("--jobs", type=int, default=3)
    parser.add_argument("--compiler-jobs", type=int, default=3)
    parser.add_argument("--profiles-only", action="store_true")
    parser.add_argument("--out", default=str(ROOT / "_tmp/rollout-20261009/firmware"))
    args = parser.parse_args()
    rows = [line.split("|") for line in (ROOT / "tools/touch-profiles.txt").read_text(encoding="utf-8-sig").splitlines()
            if line.strip() and not line.startswith("#") and not line.startswith("product_tag")]
    known = {row[0].strip() for row in rows}
    tags = args.tags.split(",") if args.tags else sorted(known)
    langs = args.langs.split(",")
    if not set(tags) <= known or not set(langs) <= {"zh", "en"} or args.jobs < 1 or args.compiler_jobs < 1:
        raise ValueError("Unknown profile/language or invalid jobs")
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    env.update(IDF_PATH=str(ROOT / "esp-idf-5.5"), IDF_TOOLS_PATH=r"C:\Espressif",
               PROCESSOR_ARCHITECTURE="AMD64", IDF_PY_BUILD_JOBS=str(args.compiler_jobs), PYTHONIOENCODING="utf-8",
               IDF_SKIP_TOOLS_CHECK="1", IDF_SKIP_CHECK_SUBMODULES="1")
    # Normalize sibling build paths for safe cache sharing. Debug compilation dirs
    # can differ, but all siblings resolve the same source/header paths.
    env.update(CCACHE_BASEDIR=str(ROOT), CCACHE_NOHASHDIR="1")
    env["PATH"] = ";".join([
        r"C:\Espressif\tools\ccache\4.12.1\ccache-4.12.1-windows-x86_64",
        r"C:\Espressif\python_env\idf5.5_py3.11_env\Scripts",
        r"C:\Espressif\tools\xtensa-esp-elf\esp-14.2.0_20260121\xtensa-esp-elf\bin",
        r"C:\Espressif\tools\cmake\3.30.2\bin", r"C:\Espressif\tools\ninja\1.12.1",
        r"C:\Espressif\tools\idf-git\2.44.0\cmd", env["PATH"]])
    targets = []
    for lang in langs:
        for tag in tags:
            directory = PROJECT / (("build-en-" if lang == "en" else "build-") + tag)
            targets.append((lang + "-" + tag, directory,
                            ["cmd.exe", "/c", str(ROOT / "build-test-profile.bat"), tag, "buildonly", "buildonly", lang]))
    if not args.profiles_only:
        for lang, option, directory in [("zh", "cn", "build-console"), ("en", "en", "build-console-en")]:
            if lang in langs:
                targets.append(("generic-" + lang, PROJECT / directory,
                                ["cmd.exe", "/c", str(ROOT / "build-console.bat"), option]))
        if "zh" in langs:
            targets.append(("test-v1b", PROJECT / "build-test-v1b",
                            ["cmd.exe", "/c", str(ROOT / "build-test-sens.bat"), "v1b"]))

    def build(target):
        name, directory, command = target
        started = time.monotonic()
        with (out / (name + ".log")).open("wb") as log:
            result = subprocess.run(command, cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT)
        binary = directory / "xiaozhi.bin"
        data = binary.read_bytes() if binary.exists() else b""
        missing = [m.decode() for m in MARKERS if m not in data]
        row = {"target": name, "exit": result.returncode, "ok": result.returncode == 0 and bool(data) and not missing,
               "binary": str(binary), "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest() if data else None,
               "missing": missing, "seconds": round(time.monotonic() - started)}
        print(json.dumps(row, ensure_ascii=False), flush=True)
        return row

    results = []
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        for future in as_completed([pool.submit(build, target) for target in targets]):
            results.append(future.result())
            (out / "summary.json").write_text(json.dumps(sorted(results, key=lambda r: r["target"]), ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("DONE", sum(r["ok"] for r in results), "/", len(targets), flush=True)
    return 0 if len(results) == len(targets) and all(r["ok"] for r in results) else 1


if __name__ == "__main__":
    raise SystemExit(main())
