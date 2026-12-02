"""Tests for the WHP macOS Foundation extension."""
import sys
import unittest
from test.support import import_helper

if sys.platform != "darwin":
    raise unittest.SkipTest("macOS only")

_darwin = import_helper.import_module("_darwin")


class DarwinProcessInfoTests(unittest.TestCase):
    def test_process_info(self):
        version, counts, memory = _darwin.process_info()
        self.assertEqual(len(version), 3)
        self.assertGreater(version[0], 0)
        self.assertTrue(all(isinstance(x, int) and x >= 0 for x in version))
        self.assertEqual(len(counts), 2)
        self.assertTrue(all(isinstance(x, int) and x > 0 for x in counts))
        self.assertIsInstance(memory, int)
        self.assertGreater(memory, 0)

    def test_repeated_calls(self):
        first = _darwin.process_info()
        second = _darwin.process_info()
        self.assertEqual(first[0], second[0])
        self.assertEqual(first[2], second[2])

    def test_memory_info(self):
        for _ in range(100):
            resident, footprint = _darwin.memory_info()
            self.assertIsInstance(resident, int)
            self.assertIsInstance(footprint, int)
            self.assertGreater(resident, 0)
            self.assertGreater(footprint, 0)

    def test_vm_info(self):
        required = {
            "resident_bytes", "resident_peak_bytes",
            "physical_footprint_bytes", "virtual_bytes",
            "internal_bytes", "external_bytes", "compressed_bytes",
            "reusable_bytes", "page_size_bytes", "region_count",
            "physical_footprint_peak_bytes",
        }
        for _ in range(10):
            info = _darwin.vm_info()
            self.assertEqual(info.keys(), required)
            for key, value in info.items():
                if key == "physical_footprint_peak_bytes" and value is None:
                    continue
                self.assertIsInstance(value, int, key)
                self.assertGreaterEqual(value, 0, key)
            for key in ("resident_bytes", "physical_footprint_bytes",
                        "virtual_bytes", "page_size_bytes", "region_count"):
                self.assertGreater(info[key], 0, key)
            page_size = info["page_size_bytes"]
            self.assertEqual(page_size & (page_size - 1), 0)
            # Do not assume RSS and footprint have a fixed ordering:
            # compressed memory and shared mappings affect them differently.

    def test_vm_info_no_arguments(self):
        with self.assertRaises(TypeError):
            _darwin.vm_info(None)

    def test_memory_info_no_arguments(self):
        with self.assertRaises(TypeError):
            _darwin.memory_info(None)

    def test_no_arguments(self):
        with self.assertRaises(TypeError):
            _darwin.process_info(None)


if __name__ == "__main__":
    unittest.main()
