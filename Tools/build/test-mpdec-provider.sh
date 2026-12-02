#!/bin/sh
# Test the actual configure probe against synthetic installed providers.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
cd "$tmp"
# pkg.m4 is supplied by pkg-config/pkgconf, not by Autoconf itself.
pc_macro_dir=$("${ACLOCAL:-aclocal}" --print-ac-dir)
cp "$pc_macro_dir/pkg.m4" .
{
    printf '%s\n' 'AC_INIT([mpdec-fixture], [1])' 'AC_PROG_CC' 'm4_include([pkg.m4])'
    cat <<'M4'
AC_DEFUN([WITH_SAVE_ENV], [
save_CFLAGS=$CFLAGS
save_CPPFLAGS=$CPPFLAGS
save_LDFLAGS=$LDFLAGS
save_LIBS=$LIBS
$1
CFLAGS=$save_CFLAGS
CPPFLAGS=$save_CPPFLAGS
LDFLAGS=$save_LDFLAGS
LIBS=$save_LIBS
])
M4
    sed -n '/^# Discover libmpdec flags/,/^# End selected libmpdec probe\./p' "$root/configure.ac"
    printf '%s\n' 'AC_MSG_NOTICE([mpdec fixture: $have_mpdec; flags: $LIBMPDEC_CFLAGS; libs: $LIBMPDEC_LIBS])' 'AC_OUTPUT'
} > configure.ac
"${AUTOCONF:-autoconf}" -Werror
sed -n '/^# Verify libmpdec headers/,/^# End selected libmpdec probe\./p' configure | sed '/^[[:space:]]*$/d' > local.block
sed -n '/^# Verify libmpdec headers/,/^# End selected libmpdec probe\./p' "$root/configure" | sed '/^[[:space:]]*$/d' > checked-in.block
[ -s local.block ]
cmp local.block checked-in.block
mkdir include lib pc old no-version
cat > include/mpdecimal.h <<'HEADER'
#include <stddef.h>
#define MPD_VERSION_HEX 0x02050000
typedef struct { int unused; } mpd_t;
const char *mpd_version(void);
mpd_t *mpd_qnew(void);
void mpd_del(mpd_t *);
HEADER
sed 's/0x02050000/0x02040000/' include/mpdecimal.h > old/mpdecimal.h
sed '/^#define MPD_VERSION_HEX/d' include/mpdecimal.h > no-version/mpdecimal.h
cat > provider.c <<'SOURCE'
#include "mpdecimal.h"
#include <math.h>
static volatile double number = 4.0;
const char *mpd_version(void) { return "2.5.0"; }
mpd_t *mpd_qnew(void) { static mpd_t value; return sqrt(number) == 2.0 ? &value : NULL; }
#ifndef MISSING_DEL
void mpd_del(mpd_t *d) { (void)d; }
#endif
SOURCE
"${CC:-cc}" -Iinclude -O2 -c provider.c -o provider.o
"${AR:-ar}" crs lib/libmpdec.a provider.o
cp lib/libmpdec.a lib/custom.a
"${CC:-cc}" -Iinclude -O2 -DMISSING_DEL -c provider.c -o bad.o
"${AR:-ar}" crs lib/bad.a bad.o
check()
{
    expected=$1; shift
    env CC="${CC:-cc}" CFLAGS='-O2 -Werror' CPPFLAGS="-I$tmp/include" \
        LDFLAGS="-L$tmp/lib" LIBS= PKG_CONFIG= PKG_CONFIG_PATH= \
        PKG_CONFIG_LIBDIR="$tmp/pc" LIBMPDEC_CFLAGS= LIBMPDEC_LIBS= \
        "$@" ./configure > result 2>&1 || { cat result; exit 1; }
    grep -Fq "mpdec fixture: $expected;" result || { cat result; exit 1; }
}
# No pkg-config: default -lmpdec -lm must be present during the probe.
check yes ac_cv_header_mpdecimal_h=no ac_cv_lib_mpdec_mpd_version=no
# An absolute archive must not require another -lmpdec search.
check yes LDFLAGS= LIBMPDEC_LIBS="$tmp/lib/custom.a -lm"
grep -Fq "libs: $tmp/lib/custom.a -lm" result
# Explicit headers override competing global include paths.
check yes CFLAGS="-I$tmp/old -O2 -Werror" LIBMPDEC_CFLAGS="-I$tmp/include" LIBMPDEC_LIBS="$tmp/lib/custom.a -lm"
check no LIBMPDEC_CFLAGS="-I$tmp/old" LIBMPDEC_LIBS="$tmp/lib/custom.a -lm"
check no LIBMPDEC_CFLAGS="-I$tmp/no-version" LIBMPDEC_LIBS="$tmp/lib/custom.a -lm"
check no LIBMPDEC_CFLAGS="-I$tmp/include" LIBMPDEC_LIBS="$tmp/lib/bad.a -lm"
cat > pc/libmpdec.pc <<PC
Name: libmpdec
Description: fixture
Version: 2.5.0
Cflags: -I$tmp/include
Libs: $tmp/lib/custom.a -lm
PC
check yes PKG_CONFIG="$(command -v pkg-config)" LDFLAGS= CPPFLAGS=
grep -Fq "libs: $tmp/lib/custom.a -lm" result
# Metadata alone must not accept a library missing a required symbol.
sed 's/custom\.a/bad.a/' pc/libmpdec.pc > pc/new
mv pc/new pc/libmpdec.pc
check no PKG_CONFIG="$(command -v pkg-config)" LDFLAGS= CPPFLAGS=
printf '%s\n' 'libmpdec provider probe: passed'
