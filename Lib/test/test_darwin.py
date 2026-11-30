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

    def test_no_arguments(self):
        with self.assertRaises(TypeError):
            _darwin.process_info(None)


if __name__ == "__main__":
    unittest.main()
