"""Regression tests for extension checks and generated metadata."""
import os
from pathlib import Path
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

from test.test_tools import imports_under_tool, skip_if_missing

skip_if_missing("build")
with imports_under_tool("build"):
    import check_extension_modules as extensions


class ExtensionBuildTests(unittest.TestCase):
    def test_combined_check_and_report(self):
        with patch.object(extensions, "ModuleChecker") as factory:
            checker = factory.return_value
            with patch.object(sys, "argv", [
                "check_extension_modules", "--generate-missing-stdlib-info",
                "--report",
            ]):
                extensions.main()
            checker.check.assert_called_once_with()
            checker.generate_missing_stdlib_info.assert_called_once_with(None)
            checker.summary.assert_called_once_with(verbose=False)
            checker.check_strict_build.assert_called_once_with()

    def test_unchanged_metadata_keeps_timestamp(self):
        with tempfile.TemporaryDirectory() as directory:
            builddir = Path(directory)
            checker = SimpleNamespace(builddir=builddir, modules=[])
            generate = extensions.ModuleChecker.generate_missing_stdlib_info
            generate(checker)
            output = builddir / "_missing_stdlib_info.py"
            os.utime(output, (1000000000, 1000000000))
            before = output.stat().st_mtime_ns
            generate(checker)
            self.assertEqual(output.stat().st_mtime_ns, before)
            output.write_text("stale", encoding="utf-8")
            generate(checker)
            self.assertIn("_MISSING_STDLIB_MODULE_MESSAGES", output.read_text(encoding="utf-8"))
