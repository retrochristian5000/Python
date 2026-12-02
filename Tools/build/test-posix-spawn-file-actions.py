#!/usr/bin/env python3
"""Regression checks for reentrant posix_spawn file-action conversion."""
import os
import sys
import tempfile
import unittest


@unittest.skipUnless(hasattr(os, "posix_spawn"), "requires posix_spawn")
class FileActionSnapshotTests(unittest.TestCase):
    def check_spawn(self, spawn, mutation, iterable=False):
        with tempfile.TemporaryDirectory() as tmp:
            output = os.path.join(tmp, "output")
            actions = []

            class MutatingPath:
                def __fspath__(self):
                    mutation(actions)
                    return output

            actions.extend([
                (os.POSIX_SPAWN_OPEN, 1, MutatingPath(),
                 os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600),
                (os.POSIX_SPAWN_DUP2, 1, 2),
            ])
            argv = [sys.executable, "-c", "import os; os.write(2, b'snapshot')"]
            pid = spawn(sys.executable, argv, None,
                        file_actions=iter(actions) if iterable else actions)
            _, status = os.waitpid(pid, 0)
            self.assertEqual(os.waitstatus_to_exitcode(status), 0)
            with open(output, "rb") as stream:
                self.assertEqual(stream.read(), b"snapshot")

    def test_reentrant_list_clear(self):
        for spawn in (os.posix_spawn, getattr(os, "posix_spawnp", os.posix_spawn)):
            with self.subTest(spawn=spawn.__name__):
                self.check_spawn(spawn, list.clear)

    def test_reentrant_list_replacement(self):
        def replace(actions):
            actions[:] = [(999,)]
        self.check_spawn(os.posix_spawn, replace)

    def test_iterator_input(self):
        self.check_spawn(os.posix_spawn, list.clear, iterable=True)

    def test_index_conversion_mutates_list(self):
        with tempfile.TemporaryDirectory() as tmp:
            output = os.path.join(tmp, "output")
            actions = []

            class MutatingTag:
                def __index__(self):
                    actions.clear()
                    return os.POSIX_SPAWN_OPEN

            actions.extend([
                (MutatingTag(), 1, output,
                 os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600),
                (os.POSIX_SPAWN_DUP2, 1, 2),
            ])
            pid = os.posix_spawn(
                sys.executable, [sys.executable, "-c", "import os; os.write(2, b'tag')"],
                None, file_actions=actions)
            _, status = os.waitpid(pid, 0)
            self.assertEqual(os.waitstatus_to_exitcode(status), 0)
            with open(output, "rb") as stream:
                self.assertEqual(stream.read(), b"tag")

    def test_invalid_action(self):
        with self.assertRaises(TypeError):
            os.posix_spawn(sys.executable, [sys.executable], None,
                           file_actions=[(999,)])


if __name__ == "__main__":
    unittest.main()
