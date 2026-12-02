#!/bin/sh
# Test the actual generator and Makefile dependency block without a C build.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
cd "$tmp"
mkdir Modules
printf '%s\n' '/* MARKER 1 */' '/* MARKER 2 */' > Modules/config.c.in
printf '%s\n' 'example example.c' > Modules/Setup
: > Modules/Setup.local
: > Modules/Setup.bootstrap
: > Modules/Setup.stdlib
cat > Makefile.pre <<'EOF'
srcdir=.
MAKESETUP=./makesetup
all: Modules/config.c
# Definitions added by makesetup
EOF
sed -n '/^# Makefile is remade by GNU Make/,/^\.PHONY: regen-test-frozenmain/{ /^\.PHONY: regen-test-frozenmain/d; p; }' \
    "$root/Makefile.pre.in" >> Makefile.pre
cp "$root/Modules/makesetup" ./makesetup
chmod +x ./makesetup
sh ./makesetup -c Modules/config.c.in -s Modules Modules/Setup
mv config.c Modules/config.c
grep -Fq 'PyInit_example' Modules/config.c
cp Makefile Makefile.before
# A missing input must fail without replacing either existing output.
printf 'sentinel\n' > config.c
if sh ./makesetup -c Modules/config.c.in -s Modules Modules/Setup missing-Setup; then exit 1; fi
cmp Makefile Makefile.before
[ "$(cat config.c)" = sentinel ]
# A failure in the second requested output must not publish the first.
if sh ./makesetup -c Modules/config.c.in -m missing-template -s Modules Modules/Setup; then exit 1; fi
cmp Makefile Makefile.before
[ "$(cat config.c)" = sentinel ]
# Leading -n must be consumed instead of hanging in the option parser.
sh ./makesetup -c - -m - -n Modules/Setup
rm config.c
# A missing config.c must be recoverable without rewriting Makefile.
rm Modules/config.c
make_cmd=${MAKE:-make}
"$make_cmd" -j4 all
cmp Makefile Makefile.before
grep -Fq 'PyInit_example' Modules/config.c
# A change to Setup must regenerate both outputs, then be stable.
printf '%s\n' 'other other.c' > Modules/Setup
touch -t 200001010000 Makefile Modules/config.c
"$make_cmd" -j4 all
grep -Fq 'PyInit_other' Modules/config.c
if grep -Fq 'PyInit_example' Modules/config.c; then exit 1; fi
"$make_cmd" -q all
test -z "$(find . -maxdepth 1 -name '.makesetup.*' -print)"
printf '%s\n' 'makesetup dependency wiring: passed'
