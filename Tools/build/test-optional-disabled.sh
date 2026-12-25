#!/bin/sh
# An optional dependency that the builder turned off must not be probed, and
# its module must be reported as "disabled" rather than "missing".
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
trap 'exit 1' 1 2 3 15

fail()
{
    printf 'error: %s\n' "$*" >&2
    exit 1
}

configure_in()
{
    mkdir "$tmp/$1"
    cd "$tmp/$1"
    shift
    "$root/configure" "$@" > log 2>&1 || { tail -5 log >&2; fail "configure $*"; }
}

state()
{
    grep -Fxq "MODULE_$1_STATE=$2" Makefile ||
        fail "$1 is not $2: $(grep "^MODULE_$1_STATE=" Makefile)"
}

unprobed()
{
    if grep -E "^checking (for|whether) .*($1)" log | grep -Ev 'stdlib extension|--(with|enable)' >&2; then
        fail 'configure probed a dependency that was turned off'
    fi
}

configure_in off --without-uuid --without-libffi --without-libmpdec \
    --without-lzma --without-openssl --without-zlib --without-bzip2 \
    --without-readline --without-curses --without-tcltk --without-zstd \
    --without-sqlite3 --without-dbmliborder
for module in _UUID _CTYPES _CTYPES_TEST _DECIMAL _LZMA _SSL _HASHLIB ZLIB \
    _BZ2 READLINE _CURSES _CURSES_PANEL _TKINTER _ZSTD _SQLITE3 _DBM _GDBM; do
    state "$module" disabled
done
unprobed 'uuid|libffi|mpdec|lzma|[Oo]pen[Ss][Ss][Ll]|zlib|bzip2|bzlib|sqlite|panel|zstd|gdbm|ndbm|dbm_open|libdb|[ /]db\.h'

# Only the DBM backends in the list are looked for.
configure_in bdb --with-dbmliborder=bdb
state _GDBM disabled
unprobed 'gdbm|ndbm|dbm_open'
configure_in gdbm --with-dbmliborder=gdbm
unprobed ' ndbm|libdb|[ /]db\.h'

if "$root/configure" --with-lzma=bad > "$tmp/bad" 2>&1; then
    fail '--with-lzma=bad was accepted'
fi
grep -Fq 'must be auto or no' "$tmp/bad"
printf '%s\n' 'disabled optional dependencies: passed'
