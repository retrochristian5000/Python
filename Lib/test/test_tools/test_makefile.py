"""
Tests for `Makefile`.
"""

import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from test import support
import sysconfig

MAKEFILE = sysconfig.get_makefile_filename()

if not support.check_impl_detail(cpython=True):
    raise unittest.SkipTest('cpython only')
if not os.path.exists(MAKEFILE) or not os.path.isfile(MAKEFILE):
    raise unittest.SkipTest('Makefile could not be found')


class TestMakefile(unittest.TestCase):
    @unittest.skipUnless(os.name == "posix", "requires POSIX shell")
    def test_frozen_header_stability(self):
        make = shutil.which("gmake") or shutil.which("make")
        if not make:
            self.skipTest("GNU Make is unavailable")
        version = subprocess.run([make, "--version"], capture_output=True)
        if b"GNU Make" not in version.stdout:
            self.skipTest("requires GNU Make")

        # Exercise the actual generated Makefile recipe without a full build.
        template = Path(MAKEFILE).read_text(encoding="utf-8")
        start = template.index("define FREEZE_MODULE_STABLE\n")
        end = template.index("\nendef", start) + len("\nendef")
        macro = template[start:end]
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "Makefile").write_text(macro + """
all: consumer
frozen.h: input.txt generator.sh
	$(call FREEZE_MODULE_STABLE,sh generator.sh,test,input.txt)
consumer: frozen.h
	cp frozen.h consumer
	echo compiled >> compile.log
""", encoding="utf-8")
            source = root / "input.txt"
            generator = root / "generator.sh"
            header = root / "frozen.h"
            consumer = root / "consumer"
            log = root / "compile.log"
            generator.write_text('cat "$2" > "$3"\n', encoding="utf-8")
            source.write_text("initial\n", encoding="utf-8")
            # Clear any parent Make jobserver/overrides.
            env = os.environ.copy()
            for key in ("MAKEFLAGS", "MFLAGS", "GNUMAKEFLAGS", "MAKEOVERRIDES"):
                env.pop(key, None)

            def build(check=True):
                return subprocess.run([make, "-s", "all"], cwd=root, env=env,
                                      capture_output=True, check=check)

            build()
            self.assertEqual(log.read_text(), "compiled\n")
            # Guarantee an older header timestamp, even on coarse filesystems.
            os.utime(header, (1, 1))
            before = header.stat().st_mtime_ns
            build()
            self.assertEqual(header.stat().st_mtime_ns, before)
            self.assertEqual(log.read_text(), "compiled\n")

            source.write_text("changed\n", encoding="utf-8")
            os.utime(consumer, (1, 1))
            build()
            self.assertEqual(consumer.read_text(), "changed\n")
            self.assertEqual(log.read_text(), "compiled\ncompiled\n")

            generator.write_text('echo bad > "$3"; exit 1\n', encoding="utf-8")
            os.utime(header, (1, 1))
            self.assertNotEqual(build(check=False).returncode, 0)
            self.assertEqual(header.read_text(), "changed\n")
            self.assertEqual(list(root.glob("frozen.h.tmp.*")), [])

    def list_test_dirs(self):
        result = []
        found_testsubdirs = False
        with open(MAKEFILE, 'r', encoding='utf-8') as f:
            for line in f:
                if line.startswith('TESTSUBDIRS='):
                    found_testsubdirs = True
                    result.append(
                        line.removeprefix('TESTSUBDIRS=').replace(
                            '\\', '',
                        ).strip(),
                    )
                    continue
                if found_testsubdirs:
                    if '\t' not in line:
                        break
                    result.append(line.replace('\\', '').strip())
        return result

    @unittest.skipUnless(support.TEST_MODULES_ENABLED, "requires test modules")
    def test_makefile_test_folders(self):
        test_dirs = self.list_test_dirs()
        idle_test = 'idlelib/idle_test'
        self.assertIn(idle_test, test_dirs)

        used = set([idle_test])
        for dirpath, dirs, files in os.walk(support.TEST_HOME_DIR):
            dirname = os.path.basename(dirpath)
            # Skip temporary dirs:
            if dirname == '__pycache__' or dirname.startswith('.'):
                dirs.clear()  # do not process subfolders
                continue

            # Skip empty dirs (ignoring hidden files and __pycache__):
            files = [
                filename for filename in files
                if not filename.startswith('.')
            ]
            dirs = [
                dirname for dirname in dirs
                if not dirname.startswith('.') and dirname != "__pycache__"
            ]
            if not dirs and not files:
                continue

            relpath = os.path.relpath(dirpath, support.STDLIB_DIR)
            with self.subTest(relpath=relpath):
                self.assertIn(
                    relpath,
                    test_dirs,
                    msg=(
                        f"{relpath!r} is not included in the Makefile's list "
                        "of test directories to install"
                    )
                )
                used.add(relpath)

        # Don't check the wheel dir when Python is built --with-wheel-pkg-dir
        if sysconfig.get_config_var('WHEEL_PKG_DIR'):
            test_dirs.remove('test/wheeldata')
            used.discard('test/wheeldata')

        # Check that there are no extra entries:
        unique_test_dirs = set(test_dirs)
        self.assertSetEqual(unique_test_dirs, used)
        self.assertEqual(len(test_dirs), len(unique_test_dirs))
