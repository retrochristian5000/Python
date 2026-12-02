#!/usr/bin/env python3
"""Fault-inject spawn attribute cleanup and environment ownership."""
import os
from pathlib import Path
import subprocess
import tempfile

source = (Path(__file__).resolve().parents[2] / "Modules/posixmodule.c").read_text()
start = source.index("static int\nparse_posix_spawn_flags(")
end = source.index("\nstatic int\nparse_file_actions(", start)
flags = source[start:end]
start = source.index("static PyObject *\npy_posix_spawn(")
end = source.index("\n/*[clinic input]", start)
spawn = source[start:end]
borrow_start = spawn.index("    // File-action converters and audit hooks")
borrow_end = spawn.index("    _Py_BEGIN_SUPPRESS_IPH", borrow_start)
borrow = spawn[borrow_start:borrow_end]
cleanup_start = spawn.index("    // Only parse_envlist()")
cleanup_end = spawn.index("    if (argvlist)", cleanup_start)
cleanup = spawn[cleanup_start:cleanup_end]
assert spawn.index("PySys_Audit(") < borrow_start
assert spawn.index("parse_file_actions(") < borrow_start
assert spawn.count("envlist = environ;") == 1
assert spawn.count("envlist = *_NSGetEnviron();") == 1

fixture = r'''
#include <assert.h>
#include <errno.h>
#include <stddef.h>
typedef int PyObject;
typedef int pid_t;
typedef int posix_spawnattr_t;
typedef char EXECV_CHAR;
static PyObject none;
#define Py_None (&none)
#define PyTuple_Check(o) (1)
#define POSIX_SPAWN_SETPGROUP 1
#define POSIX_SPAWN_RESETIDS 2
#define PyExc_NotImplementedError 1
static int inits, destroys, unavailable, reported, init_error, runtime;
#define HAVE_POSIX_SPAWN_SETSID_RUNTIME runtime
static int posix_spawnattr_init(posix_spawnattr_t *attr) {
    if (init_error) return init_error;
    *attr = 0; ++inits; return 0;
}
static int posix_spawnattr_destroy(posix_spawnattr_t *attr) {
    (void)attr; ++destroys; return 0;
}
static int posix_spawnattr_setpgroup(posix_spawnattr_t *attr, pid_t pgid) {
    (void)attr; (void)pgid; return 0;
}
static int posix_spawnattr_setflags(posix_spawnattr_t *attr, long f) {
    *attr = (int)f; return 0;
}
static pid_t PyLong_AsPid(PyObject *o) { return *o; }
static int PyErr_Occurred(void) { return 0; }
static void PyErr_SetString(int type, const char *msg) {
    (void)type; (void)msg; ++reported;
}
static void posix_error(void) { ++reported; }
static void argument_unavailable_error(const char *fn, const char *arg) {
    (void)fn; (void)arg; ++unavailable;
}
''' + flags + r'''
static char *old_env[] = { "OLD=1", NULL };
static char *new_env[] = { "NEW=1", NULL };
static char *owned[] = { "EXPLICIT=1", NULL };
static char **environ;
#ifdef USE_DARWIN_NS_GET_ENVIRON
static char ***_NSGetEnviron(void) { return &environ; }
#endif
static int frees;
static void free_string_array(char **p, long count) {
    assert(p == owned && count == 1); ++frees;
}
static void check_env(PyObject *env) {
    char **envlist = env == Py_None ? NULL : owned;
    long envc = env == Py_None ? 0 : 1;
    environ = old_env;
    /* Model a callback replacing the native environment before spawn. */
    environ = new_env;
''' + borrow + r'''
    assert(envlist == (env == Py_None ? new_env : owned));
    /* Cleanup must be based on ownership, not pointer equality. */
    environ = owned;
''' + cleanup + r'''
}
int main(void) {
    posix_spawnattr_t attr;
    runtime = 0;
    assert(parse_posix_spawn_flags(NULL, "spawn", NULL, 0, 1,
                                   NULL, NULL, NULL, &attr) == -1);
    assert(inits == 1 && destroys == 1 && unavailable == 1);
    runtime = 1;
#ifdef POSIX_SPAWN_SETSID
    assert(parse_posix_spawn_flags(NULL, "spawn", NULL, 0, 1,
                                   NULL, NULL, NULL, &attr) == 0);
    assert(attr == POSIX_SPAWN_SETSID);
    assert(posix_spawnattr_destroy(&attr) == 0);
#else
    assert(parse_posix_spawn_flags(NULL, "spawn", NULL, 0, 1,
                                   NULL, NULL, NULL, &attr) == -1);
    assert(unavailable == 2);
#endif
    assert(inits == 2 && destroys == 2);
    init_error = ENOMEM;
    assert(parse_posix_spawn_flags(NULL, "spawn", NULL, 0, 1,
                                   NULL, NULL, NULL, &attr) == -1);
    assert(inits == 2 && destroys == 2 && reported == 1);
    check_env(Py_None);
    assert(frees == 0);
    PyObject explicit_env = 1;
    check_env(&explicit_env);
    assert(frees == 1);
    return 0;
}
'''
with tempfile.TemporaryDirectory() as tmp:
    src = Path(tmp) / "fixture.c"
    exe = Path(tmp) / "fixture"
    src.write_text(fixture)
    for defines in ([], ["-DPOSIX_SPAWN_SETSID=4"],
                    ["-DUSE_DARWIN_NS_GET_ENVIRON"],
                    ["-DUSE_DARWIN_NS_GET_ENVIRON", "-DPOSIX_SPAWN_SETSID=4"]):
        subprocess.run([os.environ.get("CC", "cc"), "-std=c11", "-Wall",
                        "-Wextra", "-Werror", "-Wno-unused-parameter",
                        *defines, str(src), "-o", str(exe)], check=True)
        subprocess.run([str(exe)], check=True)
print("posix_spawn ownership: four fixture configurations passed")
