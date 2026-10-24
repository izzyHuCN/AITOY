"""Safety regressions for OTA slot selection and refusing corrupt layouts."""
import importlib.util
from pathlib import Path
import struct
import unittest
import zlib

TOOLS = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("layout", TOOLS / "flash-app-safe-layout.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
PARTITION = (Path(__file__).parent / "fixtures/aitoy-16m-partitions.bin").read_bytes()


def record(seq, state=2):
    row = bytearray(b"\xff" * 4096)
    struct.pack_into("<I", row, 0, seq)
    struct.pack_into("<II", row, 24, state, zlib.crc32(struct.pack("<I", seq), 0xffffffff))
    return bytes(row)


class LayoutSafetyTest(unittest.TestCase):
    def test_active_slot_from_verified_sequence(self):
        cases = [(record(1) + b"\xff" * 4096, "ota_0", 0x20000),
                 (record(1) + record(2), "ota_1", 0x410000),
                 (record(3) + record(2), "ota_0", 0x20000)]
        for ota, name, address in cases:
            with self.subTest(name=name, address=address):
                result = module.inspect(PARTITION, ota, 2307088)
                self.assertEqual((result["active_partition"], result["offset"]), (name, address))

    def test_corrupt_crc_does_not_select_unverified_slot(self):
        damaged = bytearray(record(2)); damaged[28] ^= 1
        result = module.inspect(PARTITION, record(1) + damaged, 2307088)
        self.assertEqual(result["offset"], 0x20000)
        with self.assertRaises(ValueError):
            module.inspect(PARTITION, damaged + b"\xff" * 4096, 2307088)

    def test_pending_rollback_oversize_and_corrupt_table_rejected(self):
        with self.assertRaises(ValueError):
            module.inspect(PARTITION, record(1, state=1) + b"\xff" * 4096, 2307088)
        with self.assertRaises(ValueError):
            module.inspect(PARTITION, record(1) + b"\xff" * 4096, 0x3f0001)
        damaged = bytearray(PARTITION); damaged[12] ^= 1
        with self.assertRaises(ValueError):
            module.inspect(damaged, record(1) + b"\xff" * 4096, 2307088)


if __name__ == "__main__":
    unittest.main()
