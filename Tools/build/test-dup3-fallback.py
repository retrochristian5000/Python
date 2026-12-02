#!/usr/bin/env python3
"""Exercise the actual dup3 branch using deterministic syscall stubs."""
from pathlib import Path
import os
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
source = (root / 'Modules/posixmodule.c').read_text()
start = source.index('#ifdef HAVE_DUP3\n', source.index('os_dup2_impl('))
end = source.index('\n#endif\n\n    return res;', start)
branch = source[start:end]
fixture = r'''
#include <errno.h>
#include <fcntl.h>
#include <assert.h>
#define HAVE_DUP3 1
#define HAVE_DUP3_RUNTIME available
#define Py_BEGIN_ALLOW_THREADS
#define Py_END_ALLOW_THREADS
#define NULL ((void *)0)
static int available, dup3_error, dup2_error, inherit_error;
static int fast_calls, slow_calls, flag_calls, close_calls, reported;
static int dup3(int fd, int fd2, int flags) {
    (void)fd; assert(flags == O_CLOEXEC); ++fast_calls;
    if (dup3_error) { errno = dup3_error; return -1; }
    return fd2;
}
static int dup2(int fd, int fd2) {
    (void)fd; ++slow_calls;
    if (dup2_error) { errno = dup2_error; return -1; }
    return fd2;
}
static int _Py_set_inheritable(int fd, int inheritable, void *unused) {
    (void)fd; (void)unused; assert(!inheritable); ++flag_calls;
    if (inherit_error) { reported = inherit_error; return -1; }
    return 0;
}
static void close(int fd) { (void)fd; ++close_calls; }
static void posix_error(void) { reported = errno; }
static int duplicate(int fd, int fd2, int inheritable) {
    int res;
''' + branch + r'''
    return res;
}
static void reset(void) {
    available = 1; dup3_error = dup2_error = inherit_error = 0;
    fast_calls = slow_calls = flag_calls = close_calls = reported = 0;
}
int main(void) {
    reset(); assert(duplicate(3, 4, 0) == 4);
    assert(fast_calls == 1 && slow_calls == 0 && flag_calls == 0);
    reset(); dup3_error = ENOSYS; assert(duplicate(3, 4, 0) == 4);
    assert(fast_calls == 1 && slow_calls == 1 && flag_calls == 1);
    reset(); assert(duplicate(3, 4, 0) == 4);
    assert(fast_calls == 1 && slow_calls == 0);
    reset(); available = 0; assert(duplicate(3, 4, 0) == 4);
    assert(fast_calls == 0 && slow_calls == 1 && flag_calls == 1);
    reset(); assert(duplicate(3, 4, 1) == 4);
    assert(fast_calls == 0 && slow_calls == 1 && flag_calls == 0);
    int errors[] = {EBADF, EINVAL, EINTR, EPERM, EBUSY};
    for (unsigned i=0; i<sizeof(errors)/sizeof(errors[0]); ++i) {
        reset(); dup3_error = errors[i]; assert(duplicate(3, 4, 0) == -1);
        assert(reported == errors[i] && fast_calls == 1 && slow_calls == 0);
    }
    reset(); dup3_error = ENOSYS; dup2_error = EBADF;
    assert(duplicate(3, 4, 0) == -1 && reported == EBADF);
    assert(flag_calls == 0 && close_calls == 0);
    reset(); dup3_error = ENOSYS; inherit_error = EIO;
    assert(duplicate(3, 4, 0) == -1 && reported == EIO);
    assert(flag_calls == 1 && close_calls == 1);
    return 0;
}
'''
with tempfile.TemporaryDirectory() as tmp:
    c = Path(tmp) / 'fixture.c'
    exe = Path(tmp) / 'fixture'
    c.write_text(fixture)
    subprocess.run([os.environ.get('CC', 'cc'), '-std=c11', '-D_GNU_SOURCE',
                    '-Wall', '-Wextra', '-Werror', str(c), '-o', str(exe)], check=True)
    subprocess.run([str(exe)], check=True)
print('dup3 fallback policy: 12 scenarios passed')
