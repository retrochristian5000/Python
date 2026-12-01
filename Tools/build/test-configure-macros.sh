#!/bin/sh
# Exercise configure.ac's probe macros without external macro packages.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
trap 'exit 1' 1 2 3 15
{
    printf '%s\n' 'AC_INIT([cpython-probe-scope], [1])'
    sed -n '/^dnl Helpers for saving and restoring environment variables:/,/^dnl PY_CHECK_FUNC(/p' "$root/configure.ac"
    cat <<'EOF'
CFLAGS=outer
CPPFLAGS=outer_cpp
LDFLAGS=outer_ld
LIBS=outer_libs
WITH_SAVE_ENV([
  CFLAGS=inner
  CPPFLAGS=inner_cpp
  LDFLAGS=inner_ld
  LIBS=inner_libs
  WITH_SAVE_ENV([
    CFLAGS=deep
    CPPFLAGS=deep_cpp
    LDFLAGS=deep_ld
    LIBS=deep_libs
    WITH_SAVE_ENV([
      CFLAGS=deeper
      CPPFLAGS=deeper_cpp
      LDFLAGS=deeper_ld
      LIBS=deeper_libs
    ])
    test "$CFLAGS/$CPPFLAGS/$LDFLAGS/$LIBS" = deep/deep_cpp/deep_ld/deep_libs ||
      AC_MSG_ERROR([third-level flag restore failed])
  ])
  test "$CFLAGS/$CPPFLAGS/$LDFLAGS/$LIBS" = inner/inner_cpp/inner_ld/inner_libs ||
    AC_MSG_ERROR([second-level flag restore failed])
  WITH_SAVE_ENV([CFLAGS=sibling])
  test "$CFLAGS" = inner || AC_MSG_ERROR([sibling scope failed])
])
test "$CFLAGS/$CPPFLAGS/$LDFLAGS/$LIBS" = outer/outer_cpp/outer_ld/outer_libs ||
  AC_MSG_ERROR([outer flag restore failed])
WITH_SAVE_ENV([LIBS=independent])
test "$LIBS" = outer_libs || AC_MSG_ERROR([independent scope failed])
AC_OUTPUT
EOF
} > "$tmp/configure.ac"
(
    cd "$tmp"
    "${AUTOCONF:-autoconf}" -Werror
    ./configure
)
printf '%s\n' 'CPython configure flag scopes: passed'
