#!/bin/sh
set -eu
name=${0##*/}
name=${name%.test}
: "${CPYTHON_SOURCE_ROOT:?CPython source root is required}"
exec /bin/sh "$CPYTHON_SOURCE_ROOT/Tools/build/test-$name.sh"
