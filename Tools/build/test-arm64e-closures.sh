#!/bin/sh
# Test the allocator's ARM64e policy with mocked weak libffi symbols.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
cp "$root/Modules/_ctypes/malloc_closure.c" "$tmp/allocator.c"
cat > "$tmp/Python.h" <<'HEADER'
#include <stddef.h>
#include <stdlib.h>
#define PyExc_NotImplementedError 1
void PyErr_SetString(int, const char *);
#define Py_FatalError(message) abort()
HEADER
cat > "$tmp/ffi.h" <<'HEADER'
#include <stddef.h>
typedef struct { void *data[8]; } ffi_closure;
extern void *(*ffi_closure_alloc)(size_t, void **);
extern void (*ffi_closure_free)(void *);
HEADER
: > "$tmp/ctypes.h"
: > "$tmp/pycore_mmap.h"
cat > "$tmp/test.c" <<'SOURCE'
#include <assert.h>
#include "Python.h"
#include "ffi.h"
void *Py_ffi_closure_alloc(size_t, void **);
void Py_ffi_closure_free(void *);
void *(*ffi_closure_alloc)(size_t, void **);
void (*ffi_closure_free)(void *);
static ffi_closure storage;
static int executable, allocs, frees, errors;
void PyErr_SetString(int type, const char *message)
{
    assert(type == PyExc_NotImplementedError && message);
    ++errors;
}
static void *allocate(size_t size, void **code)
{
    assert(size == sizeof(storage));
    ++allocs;
    *code = &executable;
    return &storage;
}
static void release(void *ptr)
{
    assert(ptr == &storage);
    ++frees;
}
static void reject(void)
{
    void *code = &executable;
    assert(Py_ffi_closure_alloc(sizeof(storage), &code) == NULL);
    assert(code == NULL);
}
int main(void)
{
    reject();
    ffi_closure_alloc = allocate;
    reject();
    ffi_closure_alloc = NULL;
    ffi_closure_free = release;
    reject();
    ffi_closure_alloc = allocate;
#ifdef HAVE_FFI_CLOSURE_ALLOC
    void *code = NULL;
    void *ptr = Py_ffi_closure_alloc(sizeof(storage), &code);
    assert(ptr == &storage && code == &executable);
    Py_ffi_closure_free(ptr);
    assert(allocs == 1 && frees == 1 && errors == 3);
#else
    reject();
    assert(allocs == 0 && frees == 0 && errors == 4);
#endif
    return 0;
}
SOURCE
for capability in absent present; do
    set --
    if [ "$capability" = present ]; then
        set -- -DHAVE_FFI_CLOSURE_ALLOC=1
    fi
    "${CC:-cc}" -Wall -Wextra -Werror -D__APPLE__ -D__arm64e__ \
        -DUSING_APPLE_OS_LIBFFI "$@" -I"$tmp" "$tmp/allocator.c" \
        "$tmp/test.c" -o "$tmp/test"
    "$tmp/test"
done
printf '%s\n' 'arm64e closure allocator policy: passed'
