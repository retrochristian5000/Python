#!/usr/bin/env bash
# Test local regeneration without a full CPython checkout or Automake.
set -eu
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/source tree/Tools/build" "$work/blocked"
cp "$root/Tools/build/regen-configure.sh" "$work/source tree/Tools/build/"
cd "$work/source tree"
cat > configure.ac <<'EOF'
AC_INIT([fixture], [1])
AC_PREREQ([2.72])
AC_CONFIG_HEADERS([pyconfig.h])
LOCAL_TEST_MACRO
AC_OUTPUT
EOF
printf '%s\n' 'AC_DEFUN([LOCAL_TEST_MACRO], [AC_DEFINE([LOCAL_TEST], [1], [Fixture])])' > aclocal.m4
cp aclocal.m4 "$work/aclocal.before"
for tool in automake aclocal autoreconf; do
    printf '#!/bin/sh\nexit 99\n' > "$work/blocked/$tool"
    chmod +x "$work/blocked/$tool"
done
PATH="$work/blocked:$PATH" bash Tools/build/regen-configure.sh --local
sh -n configure
grep -q '^#undef LOCAL_TEST' pyconfig.h.in
cmp aclocal.m4 "$work/aclocal.before"
./configure
grep -q '^#define LOCAL_TEST 1' pyconfig.h
if AUTOCONF=/bin/false bash Tools/build/regen-configure.sh --local; then
    exit 1
fi
rm aclocal.m4
if bash Tools/build/regen-configure.sh --local; then
    exit 1
fi
printf '%s\n' 'local Autoconf regeneration: passed'
