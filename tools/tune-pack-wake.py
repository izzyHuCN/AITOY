"""Change only a trial asset pack's wake threshold, preserving other payloads."""
import argparse
import json
from pathlib import Path
import struct


def tune(data, threshold):
    if not 0 < threshold < 1:
        raise ValueError("threshold must be between 0 and 1")
    count, checksum, length = struct.unpack_from("<III", data)
    if length != len(data) - 12 or checksum != sum(data[12:]) & 0xffff:
        raise ValueError("invalid asset length or checksum")
    table_size = count * 44
    table = bytearray()
    body = bytearray()
    changed = False
    for n in range(count):
        row = data[12+n*44:12+(n+1)*44]
        name = row[:32].split(b"\0")[0].decode("utf-8")
        size, offset, width, height = struct.unpack_from("<IIHH", row, 32)
        start = 12 + table_size + offset
        if data[start:start+2] != b"ZZ":
            raise ValueError("invalid asset marker")
        payload = data[start+2:start+2+size]
        if len(payload) != size:
            raise ValueError("truncated asset")
        if name == "index.json":
            index = json.loads(payload)
            index["multinet_model"]["threshold"] = threshold
            payload = json.dumps(index, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
            changed = True
        table += row[:32] + struct.pack("<IIHH", len(payload), len(body), width, height)
        body += b"ZZ" + payload
    if not changed:
        raise ValueError("index.json missing")
    combined = table + body
    return struct.pack("<III", count, sum(combined) & 0xffff, len(combined)) + combined


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--threshold", required=True, type=float)
    args = parser.parse_args()
    src, dst = Path(args.input), Path(args.output)
    if src.resolve() == dst.resolve():
        raise ValueError("use a separate trial output; preserve the original pack")
    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_bytes(tune(src.read_bytes(), args.threshold))
    print("Trial wake threshold:", args.threshold)
