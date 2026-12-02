#!/usr/bin/env python3
"""Exercise the vendored commit/decommit policy using deterministic syscall stubs."""

import os
from pathlib import Path
import shlex
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
source = (ROOT / "Objects/mimalloc/prim/unix/prim.c").read_text()
start = source.index("int _mi_prim_commit(")
end = source.index("int _mi_prim_reset(", start)
primitives = source[start:end]

program = r"""
#include <assert.h>
#include <stdbool.h>
#include <stddef.h>
#include <errno.h>
#undef __APPLE__
#if TEST_DARWIN
#define __APPLE__ 1
#endif
#define MADV_DONTNEED 4
#if TEST_DARWIN
#define MADV_FREE_REUSABLE 7
#if TEST_PAIR
#define MADV_FREE_REUSE 8
#endif
#endif
#define PROT_READ 1
#define PROT_WRITE 2
#define PROT_NONE 0
static int advice_calls, advice[4], protect_calls, protect_flags;
static int fail_reusable, fail_protect;
static int unix_madvise(void *ptr, size_t size, int flag) {
    (void)ptr; (void)size;
    assert(advice_calls < 4);
    advice[advice_calls++] = flag;
    if (fail_reusable && flag == 7) { errno = EINVAL; return -1; }
    return 0;
}
static int mprotect(void *ptr, size_t size, int flags) {
    (void)ptr; (void)size;
    protect_calls++;
    protect_flags = flags;
    if (fail_protect) { errno = EACCES; return -1; }
    return 0;
}
static void unix_mprotect_hint(int err) { (void)err; }
""" + primitives + r"""
int main(void) {
    char buffer[16];
    bool recommit = false, zero = true;
    assert(_mi_prim_decommit(buffer, sizeof(buffer), &recommit) == 0);
#if TEST_DARWIN && TEST_PAIR
    assert(advice_calls == 1 && advice[0] == MADV_FREE_REUSABLE);
    assert(recommit);
#else
    assert(advice_calls == 1 && advice[0] == MADV_DONTNEED);
    assert(recommit == (MI_DEBUG || MI_SECURE));
#endif
#if MI_DEBUG || MI_SECURE
    assert(protect_calls == 1 && protect_flags == PROT_NONE);
#else
    assert(protect_calls == 0);
#endif
    assert(_mi_prim_commit(buffer, sizeof(buffer), &zero) == 0);
    assert(!zero && protect_flags == (PROT_READ | PROT_WRITE));
#if TEST_DARWIN && TEST_PAIR
    assert(advice_calls == 2 && advice[1] == MADV_FREE_REUSE);
    advice_calls = 0;
    fail_reusable = 1;
    assert(_mi_prim_decommit(buffer, sizeof(buffer), &recommit) == 0);
    assert(advice_calls == 2 && advice[0] == MADV_FREE_REUSABLE);
    assert(advice[1] == MADV_DONTNEED && recommit);
#else
    assert(advice_calls == 1);
#endif
    advice_calls = 0;
    fail_protect = 1;
    assert(_mi_prim_commit(buffer, sizeof(buffer), &zero) == EACCES);
    assert(advice_calls == 0 && !zero);
    return 0;
}
"""

with tempfile.TemporaryDirectory(prefix="darwin-mimalloc-") as tmp:
    unit = Path(tmp) / "probe.c"
    binary = Path(tmp) / "probe"
    unit.write_text(program)
    cc = shlex.split(os.environ.get("CC", "cc"))
    for darwin, pair in ((0, 0), (1, 0), (1, 1)):
        for debug, secure in ((0, 0), (1, 0), (0, 1)):
            subprocess.run(
                [*cc, "-std=c11", "-Wall", "-Wextra", "-Werror",
                 f"-DTEST_DARWIN={darwin}", f"-DTEST_PAIR={pair}",
                 f"-DMI_DEBUG={debug}", f"-DMI_SECURE={secure}",
                 str(unit), "-o", str(binary)], check=True)
            subprocess.run([str(binary)], check=True)
print("mimalloc commit/decommit syscall policy: 9 cases passed")
