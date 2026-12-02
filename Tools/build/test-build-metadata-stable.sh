#!/bin/sh
# Exercise actual metadata and shared-module Makefile recipes, without a C build.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
make_cmd=${MAKE:-make}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
cd "$tmp"
mkdir -p source/Tools/build build/lib.first build/lib.second Modules
cat > Makefile <<'MAKE'
srcdir=source
BUILD_DETAILS=build-details.json
PYTHON_FOR_BUILD=sh
MKDIR_P=mkdir -p
LN=sh link.sh
SHAREDMODS=Modules/example.so
.PHONY: all sharedmods
all: $(BUILD_DETAILS) sharedmods
MAKE
sed -n '/^# The JSON lives in pybuilddir.txt/,/^# Build static library/{ /^# Build static library/d; p; }' \
    "$root/Makefile.pre.in" >> Makefile
sed -n '/^sharedmods: /,/^# dependency on BUILDPYTHON/{ /^# dependency on BUILDPYTHON/d; p; }' \
    "$root/Makefile.pre.in" >> Makefile
cat > source/Tools/build/generate-build-details.py <<'GEN'
set -eu
echo generate >> calls
cat payload > "$1"
[ "${FAIL:-0}" = 0 ]
GEN
cat > link.sh <<'LINK'
echo link >> calls
exec ln "$@"
LINK
printf 'one\n' > payload
printf 'build/lib.first\n' > pybuilddir.txt
: > Modules/example.so
json=build/lib.first/build-details.json
stamp=build-details.json.stamp
"$make_cmd" -j4 all
test "$(cat "$json")" = one
test "$(readlink build/lib.first/example.so)" = ../../Modules/example.so
test "$(grep -c '^generate$' calls)" = 1
test "$(grep -c '^link$' calls)" = 1
"$make_cmd" -j4 all
test "$(grep -c '^generate$' calls)" = 1
test "$(grep -c '^link$' calls)" = 1
# A newer input that produces identical data must not rewrite the JSON.
touch -t 200001010000 "$stamp" "$json"
"$make_cmd" -j4 all
test "$json" -ot "$stamp"
test "$(grep -c '^generate$' calls)" = 2
"$make_cmd" -j4 all
test "$(grep -c '^generate$' calls)" = 2
# Missing output and incorrect link recover even with a current stamp.
rm "$json" build/lib.first/example.so
ln -s ../../Modules/wrong.so build/lib.first/example.so
"$make_cmd" -j4 all
test "$(cat "$json")" = one
test "$(readlink build/lib.first/example.so)" = ../../Modules/example.so
test "$(grep -c '^generate$' calls)" = 3
test "$(grep -c '^link$' calls)" = 2
# Failure must preserve valid JSON and leave the stamp invalid.
printf 'two\n' > payload
if FAIL=1 "$make_cmd" -W source/Tools/build/generate-build-details.py all; then exit 1; fi
test "$(cat "$json")" = one
test ! -e "$stamp"
"$make_cmd" -j4 all
test "$(cat "$json")" = two
# A new build directory needs its own data and links.
printf 'build/lib.second\n' > pybuilddir.txt
"$make_cmd" -j4 all
test "$(cat build/lib.second/build-details.json)" = two
test "$(readlink build/lib.second/example.so)" = ../../Modules/example.so
test "$(grep -c '^generate$' calls)" = 6
test "$(grep -c '^link$' calls)" = 3
"$make_cmd" -j4 all
test "$(grep -c '^generate$' calls)" = 6
test "$(grep -c '^link$' calls)" = 3
test -z "$(find build -name '*.tmp.*' -print)"
printf '%s\n' 'build metadata and shared module regeneration: passed'
