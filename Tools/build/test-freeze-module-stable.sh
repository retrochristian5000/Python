#!/bin/sh
# Exercise the checked-in frozen-header recipes without building Python.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
make_cmd=${MAKE:-make}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
mkdir -p "$tmp/build/Python/frozen_modules" "$tmp/source/Modules"
cd "$tmp/build"
sed -n '/^define FREEZE_MODULE_STABLE$/,/^endef$/p' "$root/Makefile.pre.in" > Makefile
printf 'srcdir := %s/source\nVPATH := $(srcdir)\n' "$tmp" >> Makefile
cat >> Makefile <<'EOF'
FREEZE_MODULE_BOOTSTRAP=sh freeze.sh
FREEZE_MODULE_BOOTSTRAP_DEPS=freeze.sh
.PHONY: all freeze-missing
all: object
object: Python/frozen_modules/getpath.h
	@echo compile >> calls
	@cp $< $@
EOF
sed -n '/^Python\/frozen_modules\/getpath.h: /,/^# BEGIN: freezing modules/{ /^# BEGIN: freezing modules/d; p; }' \
    "$root/Makefile.pre.in" >> Makefile
cat > freeze.sh <<'EOF'
set -eu
echo freeze >> calls
cat "$2" > "$3"
[ "${FAIL:-0}" = 0 ]
EOF
header=Python/frozen_modules/getpath.h
stamp=$header.stamp
printf one > "$tmp/source/Modules/getpath.py"
"$make_cmd" -j4 all
test "$(cat "$header")" = one
test "$(cat object)" = one
test "$(grep -c '^freeze$' calls)" = 1
test "$(grep -c '^compile$' calls)" = 1
"$make_cmd" -j4 all
# Simulate an unchanged relink of the generator without relying on sleeps.
touch -t 200001010000 "$stamp" "$header"
# Ensure the existing header really is older than the generator.
test "$header" -ot freeze.sh
"$make_cmd" -j4 all
test "$header" -ot freeze.sh
test "$(grep -c '^freeze$' calls)" = 2
test "$(grep -c '^compile$' calls)" = 1
"$make_cmd" -q "$stamp"
"$make_cmd" -j4 all
test "$(grep -c '^freeze$' calls)" = 2
# QEMU uses -W to force changed sources with restored old mtimes.
printf two > "$tmp/source/Modules/getpath.py"
touch -t 200001010000 "$tmp/source/Modules/getpath.py"
"$make_cmd" -j4 -W "$tmp/source/Modules/getpath.py" all
test "$(cat object)" = two
test "$(grep -c '^freeze$' calls)" = 3
test "$(grep -c '^compile$' calls)" = 2
"$make_cmd" -q "$stamp"
# Failure leaves the last valid header and invalidates the stamp.
printf three > "$tmp/source/Modules/getpath.py"
touch -t 200001010000 "$tmp/source/Modules/getpath.py"
if FAIL=1 "$make_cmd" -j4 -W "$tmp/source/Modules/getpath.py" all; then exit 1; fi
test "$(cat "$header")" = two
test ! -e "$stamp"
"$make_cmd" -j4 all
test "$(cat object)" = three
# Missing output with a current stamp must recover once.
rm "$header"
"$make_cmd" -j4 all
test "$(cat "$header")" = three
"$make_cmd" -q "$stamp"
# Missing stamp must revalidate the header without recompiling unchanged bytes.
rm "$stamp"
before=$(grep -c '^compile$' calls)
"$make_cmd" -j4 all
test "$(grep -c '^compile$' calls)" = "$before"
"$make_cmd" -q "$stamp"
test -z "$(find Python/frozen_modules -name '*.tmp.*' -print)"
printf '%s\n' 'frozen header regeneration policy: passed'
