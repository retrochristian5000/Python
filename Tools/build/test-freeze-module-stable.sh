#!/bin/sh
# Exercise the checked-in frozen-header recipe without building Python.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
make_cmd=${MAKE:-make}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
cd "$tmp"
sed -n '/^define FREEZE_MODULE_STABLE$/,/^endef$/p' "$root/Makefile.pre.in" > Makefile
cat >> Makefile <<'EOF'
all: header
header: input
	$(call FREEZE_MODULE_STABLE,sh freeze.sh,module,input)
EOF
cat > freeze.sh <<'EOF'
set -eu
cat "$2" > "$3"
[ "${FAIL:-0}" = 0 ]
EOF
printf one > input
"$make_cmd" all
test "$(cat header)" = one
touch -t 200001010000 header
"$make_cmd" all
test header -ot input
printf two > input
"$make_cmd" all
test "$(cat header)" = two
printf three > input
if FAIL=1 "$make_cmd" -B all; then
    exit 1
fi
test "$(cat header)" = two
test -z "$(find . -name 'header.tmp.*' -print)"
printf '%s\n' 'frozen header recipe: passed'
