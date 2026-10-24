"""Update all expected asset packs, backing up and proving unchanged payloads."""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]


def load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def sha(data):
    return hashlib.sha256(data).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--backup", required=True, type=Path)
    parser.add_argument("--threshold", required=True, type=float)
    args = parser.parse_args()
    checker = load_module("pack_checker", ROOT / "doll-voice/verify-pack-contents.py")
    tuner = load_module("pack_tuner", ROOT / "tools/tune-pack-wake.py")
    if checker.expected_threshold() != args.threshold:
        raise ValueError("threshold must match the generator default")
    packs = ROOT / "doll-voice/packs"
    voices = json.loads((ROOT / "doll-voice/voices.json").read_text(encoding="utf-8"))
    names = sorted(f"{role}-{lang}-assets.bin" for role in voices
                   if not role.startswith("_") for lang in ("zh", "en", "es"))
    if set(names) != {p.name for p in packs.glob("*-assets.bin")}:
        raise ValueError("resource slots differ from voices.json")
    backup = args.backup.resolve()
    if backup == packs.resolve() or packs.resolve() in backup.parents:
        raise ValueError("backup must be outside the active packs directory")
    backup.mkdir(parents=True, exist_ok=True)
    rows = []
    # Save every original before any active pack is replaced.
    for name in names:
        dst = backup / name
        if dst.exists():
            raise FileExistsError(f"backup already exists: {dst}")
        shutil.copyfile(packs / name, dst)
    for name in names:
        old = (backup / name).read_bytes()
        new = tuner.tune(old, args.threshold)
        candidate = backup / (name + ".candidate")
        candidate.write_bytes(new)
        old_count, _, old_files = checker.read_pack(backup / name)
        new_count, _, new_files = checker.read_pack(candidate)
        if old_count != new_count or old_files.keys() != new_files.keys():
            raise ValueError(f"changed asset list: {name}")
        unchanged = [key for key in old_files if key != "index.json"]
        if any(old_files[key] != new_files[key] for key in unchanged):
            raise ValueError(f"changed audio or SR payload: {name}")
        old_index, new_index = (json.loads(files["index.json"]) for files in (old_files, new_files))
        before = old_index["multinet_model"]["threshold"]
        old_index["multinet_model"]["threshold"] = args.threshold
        if old_index != new_index:
            raise ValueError(f"index fields other than threshold changed: {name}")
        rows.append({"pack": name, "before_sha256": sha(old), "sha256": sha(new),
                     "bytes": len(new), "threshold_before": before,
                     "threshold": args.threshold, "unchanged_payload_count": len(unchanged),
                     "unchanged_payload_sha256": {key: sha(new_files[key]) for key in unchanged},
                     "index_other_fields_unchanged": True})
    # All candidates pass before replacing the first active pack.
    for name in names:
        candidate = backup / (name + ".candidate")
        shutil.copyfile(candidate, packs / name)
        candidate.unlink()
    manifest = backup.parent / "resource-pack-manifest.json"
    manifest.write_text(json.dumps({"count": len(rows), "threshold": args.threshold,
                                   "packs": rows}, ensure_ascii=False, indent=2) + "\n",
                        encoding="utf-8", newline="\n")
    print(f"Updated {len(rows)} packs; all 20 non-index payloads unchanged per pack")
    print(f"Manifest: {manifest}")


if __name__ == "__main__":
    main()
