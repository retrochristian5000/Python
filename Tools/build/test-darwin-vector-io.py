#!/usr/bin/env python3
"""Compile and exercise the actual vector-I/O availability guards.

Run with host cc, or pass --darwin-clang to compile against mocked Apple
availability declarations without an SDK (no target execution).
"""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "Modules/posixmodule.c").read_text()

def extract_call(name):
    start = SOURCE.index("    if (HAVE_" + name.upper() + "_RUNTIME) {",
                         SOURCE.index("os_" + name + "_impl("))
    end = SOURCE.index("\n#endif", start)
    return SOURCE[start:end].rstrip()

def extract_exports():
    start = SOURCE.index("#if defined(HAVE_PREADV) && !defined(HAVE_PREADV2)",
                         SOURCE.index("posixmodule_exec(PyObject *m)"))
    end = SOURCE.index("\n#ifdef HAVE_STATX", start)
    return SOURCE[start:end]

def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--darwin-clang", action="store_true")
    args = parser.parse_args()
    common = """
#define Py_BEGIN_ALLOW_THREADS
#define Py_END_ALLOW_THREADS
#define _Py_BEGIN_SUPPRESS_IPH
#define _Py_END_SUPPRESS_IPH
#define EINTR 4
#define ENOSYS 78
#define NULL ((void *)0)
static int errno;
static int PyErr_CheckSignals(void) { return 0; }
typedef void PyObject;
static PyObject *PyModule_GetDict(PyObject *m) { return m; }
extern int PyDict_PopString(PyObject *, const char *, void *);
"""
    if args.darwin_clang:
        setup = "\n".join(
            line for line in SOURCE.splitlines()
            if line.startswith("#  define HAVE_PREADV_RUNTIME __builtin")
            or line.startswith("#  define HAVE_PWRITEV_RUNTIME __builtin")
        ) + """
extern long preadv(int, const void *, int, long)
    __attribute__((availability(macos,introduced=11.0)));
extern long pwritev(int, const void *, int, long)
    __attribute__((availability(macos,introduced=11.0)));
"""
    else:
        setup = """
static int read_available, write_available, calls, removed;
#define HAVE_PREADV_RUNTIME read_available
#define HAVE_PWRITEV_RUNTIME write_available
static long preadv(int fd, const void *iov, int cnt, long off) {
    (void)fd; (void)iov; (void)cnt; (void)off; ++calls; return 3;
}
static long pwritev(int fd, const void *iov, int cnt, long off) {
    (void)fd; (void)iov; (void)cnt; (void)off; ++calls; return 5;
}
int PyDict_PopString(PyObject *m, const char *key, void *out) {
    (void)m; (void)out; removed |= key[1] == 'r' ? 1 : 2; return 1;
}
"""
    code = common + setup
    for name, var in (("preadv", "n"), ("pwritev", "result")):
        code += (f"\nlong check_{name}(int fd, const void *iov, int cnt, long offset) {{\n"
                 f"    long {var}; int async_err = 0;\n"
                 + extract_call(name) + f"\n    return {var};\n}}\n")
    code += "\nint exports(PyObject *m) {\n" + extract_exports() + "\n    return 0;\n}\n"
    if not args.darwin_clang:
        code += """
int main(void) {
    int dummy;
    for (read_available=0; read_available<=1; ++read_available) {
        for (write_available=0; write_available<=1; ++write_available) {
            calls=removed=0;
            errno=0;
            if (check_preadv(0, NULL, 0, 0) != (read_available ? 3 : -1)) return 1;
            if (!read_available && errno != ENOSYS) return 2;
            errno=0;
            if (check_pwritev(0, NULL, 0, 0) != (write_available ? 5 : -1)) return 3;
            if (!write_available && errno != ENOSYS) return 4;
            if (calls != read_available + write_available) return 5;
            if (exports(&dummy) != 0) return 6;
            int expected=0;
#if defined(HAVE_PREADV) && !defined(HAVE_PREADV2)
            if (!read_available) expected |= 1;
#endif
#if defined(HAVE_PWRITEV) && !defined(HAVE_PWRITEV2)
            if (!write_available) expected |= 2;
#endif
            if (removed != expected) return 7;
        }
    }
    return 0;
}
"""
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / "fixture.c"
        exe = Path(tmp) / "fixture"
        src.write_text(code)
        if args.darwin_clang:
            for target in ("x86_64-apple-macos10.15", "arm64-apple-macos11",
                           "arm64e-apple-macos11"):
                subprocess.run(["clang", "-target", target, "-Wall", "-Wextra",
                                "-Werror", "-Wunguarded-availability",
                                "-Wunguarded-availability-new", "-DHAVE_PREADV",
                                "-DHAVE_PWRITEV", "-fsyntax-only", str(src)], check=True)
        else:
            for defines in (["HAVE_PREADV"], ["HAVE_PWRITEV"],
                            ["HAVE_PREADV", "HAVE_PWRITEV"],
                            ["HAVE_PREADV", "HAVE_PWRITEV", "HAVE_PREADV2", "HAVE_PWRITEV2"]):
                subprocess.run([os.environ.get("CC", "cc"), "-Wall", "-Wextra",
                                "-Werror", "-Wno-unused-parameter", "-Wno-unused-function",
                                *["-D" + define for define in defines],
                                str(src), "-o", str(exe)], check=True)
                subprocess.run([str(exe)], check=True)
    print("Darwin vector I/O availability: passed")

if __name__ == "__main__":
    run()
