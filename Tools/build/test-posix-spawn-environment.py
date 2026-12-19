#!/usr/bin/env python3
"""Exercise environment snapshots with real process creation."""
import os
import sys
import unittest


class Mapping:
    def __init__(self, pairs):
        self.pairs = pairs

    def __getitem__(self, key):
        return dict(self.pairs)[key]

    def __len__(self):
        return 1

    def keys(self):
        return [key for key, value in self.pairs]

    def values(self):
        return [value for key, value in reversed(self.pairs)]

    def items(self):
        return self.pairs


@unittest.skipUnless(hasattr(os, "posix_spawn"), "requires posix_spawn")
class EnvironmentSnapshotTests(unittest.TestCase):
    def check_spawn(self, spawn, env):
        code = ("import os; "
                "assert os.environ['WHP_TEST_A'] == 'one'; "
                "assert os.environ['WHP_TEST_B'] == 'two'")
        argv = [sys.executable, "-I", "-S", "-c", code]
        pid = spawn(sys.executable, argv, env)
        _, status = os.waitpid(pid, 0)
        self.assertEqual(os.waitstatus_to_exitcode(status), 0)

    def test_pairs_not_independent_keys_and_values(self):
        for spawn in (os.posix_spawn, getattr(os, "posix_spawnp", os.posix_spawn)):
            self.check_spawn(spawn, Mapping([("WHP_TEST_A", "one"),
                                             ("WHP_TEST_B", "two")]))

    def test_reentrant_items_mutation(self):
        for spawn in (os.posix_spawn, getattr(os, "posix_spawnp", os.posix_spawn)):
            pairs = []

            class Path:
                def __fspath__(self):
                    pairs.clear()
                    return "one"

            pairs.extend([("WHP_TEST_A", Path()), ("WHP_TEST_B", "two")])
            self.check_spawn(spawn, Mapping(pairs))

    def test_malformed_items(self):
        for pair in (("B",), ("B", "two", "extra"), "not a pair"):
            with self.subTest(pair=pair), self.assertRaises(TypeError):
                os.posix_spawn(sys.executable, [sys.executable],
                               Mapping([("A", "one"), pair]))

    def test_conversion_error_after_valid_entry(self):
        for key, value, error in (("B", object(), TypeError),
                                  ("B=bad", "two", ValueError),
                                  ("B", "two\0bad", ValueError)):
            with self.subTest(key=key, value=value), self.assertRaises(error):
                os.posix_spawn(sys.executable, [sys.executable],
                               Mapping([("A", "one"), (key, value)]))

    def test_mapping_without_items(self):
        # keys() and values() alone remain a valid environment mapping.
        class KeysValues:
            def __getitem__(self, key):
                raise RuntimeError("must not be called")

            def __len__(self):
                return 2

            def keys(self):
                return ["WHP_TEST_A", "WHP_TEST_B"]

            def values(self):
                return ["one", "two"]

        for spawn in (os.posix_spawn, getattr(os, "posix_spawnp", os.posix_spawn)):
            self.check_spawn(spawn, KeysValues())

    def test_keys_and_values_length_mismatch(self):
        class Mismatch:
            def __getitem__(self, key):
                raise RuntimeError("must not be called")

            def __len__(self):
                return 2

            def keys(self):
                return ["A", "B"]

            def values(self):
                return ["one"]

        with self.assertRaisesRegex(TypeError, "differ in length"):
            os.posix_spawn(sys.executable, [sys.executable], Mismatch())

    def test_empty_mapping(self):
        pid = os.posix_spawn(sys.executable,
                             [sys.executable, "-I", "-S", "-c", "pass"], {})
        _, status = os.waitpid(pid, 0)
        self.assertEqual(os.waitstatus_to_exitcode(status), 0)


if __name__ == "__main__":
    unittest.main()
