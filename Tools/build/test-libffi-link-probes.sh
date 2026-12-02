#!/bin/sh
# Check the actual Autoconf probes against deliberately incomplete providers.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
cd "$tmp"
{
    printf '%s\n' 'AC_INIT([ffi-probes], [1])' 'AC_PROG_CC'
    sed -n '/^dnl PY_CHECK_LIBFFI_FUNC(/,/^dnl PY_CHECK_LIB(/{ /^dnl PY_CHECK_LIB(/d; p; }' "$root/configure.ac"
    cat <<'M4'
have_libffi=yes
ctypes_malloc_closure=${WHP_TEST_WRAPPER:-no}
py_arm64e=${WHP_TEST_ARM64E:-no}
M4
    sed -n '/^    # Check the selected libffi symbols, not only declarations\./,/^    # End selected libffi symbol checks\./p' "$root/configure.ac"
    printf '%s\n' 'AC_MSG_NOTICE([libffi fixture: $have_libffi/$py_libffi_core/$py_libffi_ffi_prep_cif_var/$py_libffi_ffi_prep_closure_loc/$py_libffi_ffi_closure_alloc])' 'AC_OUTPUT'
} > configure.ac
"${AUTOCONF:-autoconf}" -Werror
# Keep the checked-in generated block synchronized with its M4 inputs.
sed -n '/^    # Check the selected libffi symbols, not only declarations\./,/^    # End selected libffi symbol checks\./p' configure | sed '/^[[:space:]]*$/d' > local.block
sed -n '/^    # Check the selected libffi symbols, not only declarations\./,/^    # End selected libffi symbol checks\./p' "$root/configure" | sed '/^[[:space:]]*$/d' > checked-in.block
[ -s local.block ]
cmp local.block checked-in.block
cat > ffi.h <<'HEADER'
#include <stddef.h>
typedef int ffi_status;
typedef int ffi_abi;
typedef struct { int unused; } ffi_cif;
typedef struct { int unused; } ffi_closure;
typedef struct { int unused; } ffi_type;
extern ffi_type ffi_type_void;
ffi_status ffi_prep_cif(ffi_cif *, ffi_abi, unsigned int, ffi_type *, ffi_type **);
void ffi_call(ffi_cif *, void (*)(void), void *, void **);
ffi_status ffi_prep_cif_var(ffi_cif *, ffi_abi, unsigned int, unsigned int, ffi_type *, ffi_type **);
ffi_status ffi_prep_closure_loc(ffi_closure *, ffi_cif *, void (*)(ffi_cif *, void *, void **, void *), void *, void *);
void *ffi_closure_alloc(size_t, void **);
void ffi_closure_free(void *);
HEADER
cat > provider.c <<'SOURCE'
#include "ffi.h"
ffi_type ffi_type_void;
ffi_status ffi_prep_cif(ffi_cif *c, ffi_abi a, unsigned int n, ffi_type *r, ffi_type **t) { return 0; }
#ifndef MISSING_CORE
void ffi_call(ffi_cif *c, void (*f)(void), void *r, void **v) {}
#endif
#ifndef MISSING_VAR
ffi_status ffi_prep_cif_var(ffi_cif *c, ffi_abi a, unsigned int f, unsigned int n, ffi_type *r, ffi_type **t) { return 0; }
#endif
#ifndef MISSING_PREP
ffi_status ffi_prep_closure_loc(ffi_closure *c, ffi_cif *i, void (*f)(ffi_cif *, void *, void **, void *), void *u, void *p) { return 0; }
#endif
#ifndef MISSING_ALLOC
void *ffi_closure_alloc(size_t n, void **p) { return NULL; }
#endif
#ifndef MISSING_FREE
void ffi_closure_free(void *p) {}
#endif
SOURCE
check()
{
    missing=$1 wrapper=$2 arm64e=$3 expected=$4
    rm -f provider.a
    "${CC:-cc}" -c -O2 "-D$missing" provider.c -o provider.o
    "${AR:-ar}" crs provider.a provider.o
    WHP_TEST_WRAPPER=$wrapper WHP_TEST_ARM64E=$arm64e \
        CC="${CC:-cc}" CFLAGS='-O2 -Werror' CPPFLAGS="-I$tmp" \
        LIBS="$tmp/provider.a" ./configure > result 2>&1 || { cat result; exit 1; }
    grep -Fq "libffi fixture: $expected" result || { cat result; exit 1; }
}
check COMPLETE no no yes/yes/yes/yes/yes
check MISSING_CORE no no no/no/yes/yes/yes
check MISSING_VAR no no yes/yes/no/yes/yes
check MISSING_FREE no no no/yes/yes/yes/no
check MISSING_ALLOC no no no/yes/yes/yes/no
check MISSING_FREE yes no yes/yes/yes/yes/no
check MISSING_FREE yes yes no/yes/yes/yes/no
check MISSING_PREP yes yes no/yes/yes/no/yes
check COMPLETE yes yes yes/yes/yes/yes/yes
printf '%s\n' 'libffi link probes: passed'
