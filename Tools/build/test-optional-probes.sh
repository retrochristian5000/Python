#!/bin/sh
# Exercise the actual generated probe branches with mocked Autoconf helpers.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
sed -n '/for ac_header in execinfo.h link.h dlfcn.h/,/checking for libgcc frame registration functions/{ /checking for libgcc frame registration functions/d; p; }' "$root/configure" > "$tmp/headers"
sed -n '/^# Check for libffi with real complex double support\./,/^# Check for native half-float type/{ /^# Check for native half-float type/d; p; }' "$root/configure" > "$tmp/ffi"
cd "$tmp"
exec 5>/dev/null 6>/dev/null
as_me=configure
LINENO=1
as_sed_sh='s/[^a-zA-Z0-9_]/_/g'
as_sed_cpp='s/[^a-zA-Z0-9_]/_/g; y/abcdefghijklmnopqrstuvwxyz/ABCDEFGHIJKLMNOPQRSTUVWXYZ/'
ac_includes_default=
ac_fn_c_check_header_compile()
{
    case "$2" in
        execinfo.h) eval "$3=$execinfo" ;;
        link.h) eval "$3=$link" ;;
        dlfcn.h) eval "$3=$dlfcn" ;;
    esac
}
ac_fn_c_check_func()
{
    printf '%s\n' "$2" >> calls
    eval "$3=yes"
}
for headers in 'yes yes yes' 'no yes no' 'no no no'; do
    set -- $headers
    execinfo=$1 link=$2 dlfcn=$3
    : > calls
    : > confdefs.h
    unset ac_cv_require_ldl
    . ./headers
    if [ "$headers" = 'no no no' ]; then
        test ! -s calls
        test "${ac_cv_require_ldl-unset}" = unset
    else
        test "$(cat calls)" = "$(printf 'backtrace\ndladdr1')"
        test "$(grep -c '^#define HAVE_BACKTRACE 1$' confdefs.h)" = 1
        test "$(grep -c '^#define HAVE_DLADDR1 1$' confdefs.h)" = 1
        test "$ac_cv_require_ldl" = yes
    fi
done
# An unavailable provider must not use even an affirmative cached result.
ac_cv_ffi_complex_double_supported=yes
for have_libffi in missing no yes; do
    : > confdefs.h
    . ./ffi
    if [ "$have_libffi" = yes ]; then
        grep -Fxq '#define _Py_FFI_SUPPORT_C_COMPLEX 1' confdefs.h
    else
        test ! -s confdefs.h
    fi
done
unset ac_cv_ffi_complex_double_supported
have_libffi=missing
: > confdefs.h
. ./ffi
test "${ac_cv_ffi_complex_double_supported-unset}" = unset
test ! -s confdefs.h
printf '%s\n' 'optional configure probe policy: passed' >&2
