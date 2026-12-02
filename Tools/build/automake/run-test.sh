#!/bin/sh
set -eu
# These are independent regression processes, not recursive make recipes.
# Do not inherit the outer make's options, jobserver or preloaded makefiles.
unset MAKEFLAGS MFLAGS GNUMAKEFLAGS MAKEOVERRIDES MAKELEVEL MAKEFILES MAKE_COMMAND
name=${0##*/}
name=${name%.test}
: "${CPYTHON_SOURCE_ROOT:?CPython source root is required}"
exec /bin/sh "$CPYTHON_SOURCE_ROOT/Tools/build/test-$name.sh"
