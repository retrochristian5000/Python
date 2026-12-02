#!/bin/sh
# Exercise configure's actual ABI policy without running a target binary.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
sed -n '/^# Check the compiler ABI, not the hardware architecture\./,/^# Check for --enable-experimental-jit:/{ /^# Check for --enable-experimental-jit:/d; p; }' "$root/configure" > "$tmp/probe"
sed -n '/^if test "\$py_arm64e" = yes && test -n "\$jit_flags"; then$/,/^fi$/p' "$root/configure" > "$tmp/jit"
sed -n '/^# The existing trampoline does not implement the arm64e pointer ABI\./,/^fi$/p' "$root/configure" > "$tmp/perf"
test -s "$tmp/probe"
test -s "$tmp/jit"
test -s "$tmp/perf"
cd "$tmp"
: > confdefs.h
as_me=configure
LINENO=1
ac_ext=c
ac_objext=o
exec 5>/dev/null 6>/dev/null
ac_fn_c_try_compile()
{
    test "$mock_abi" = arm64e
}
as_fn_error()
{
    exit 1
}
host_os=darwin25
host_cpu=aarch64
mock_abi=arm64
. ./probe
test "$py_arm64e" = no
jit_flags=-D_Py_JIT
. ./jit
perf_trampoline=yes
PERF_TRAMPOLINE_OBJ=original.o
. ./perf
test "$perf_trampoline" = yes
test "$PERF_TRAMPOLINE_OBJ" = original.o
mock_abi=arm64e
. ./probe
test "$py_arm64e" = yes
if ( . ./jit ); then exit 1; fi
jit_flags=
. ./jit
. ./perf
test "$perf_trampoline" = no
test -z "$PERF_TRAMPOLINE_OBJ"
host_cpu=arm64e
. ./probe
mock_abi=arm64
if ( . ./probe ); then exit 1; fi
host_cpu=aarch64
host_os=linux-gnu
mock_abi=arm64e
. ./probe
test "$py_arm64e" = no
printf '%s\n' 'arm64e configure policy: passed' >&2
