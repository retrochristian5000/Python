#!/bin/sh
# Test debug-link reuse and failure recovery without requiring macOS.
set -eu
script=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/link_dsym.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
cd "$tmp"
# Use a private copy so fixture timestamps never change the source tree.
cp "$script" ./link_dsym.sh
cat > fake <<'FAKE'
#!/bin/sh
set -eu
printf '%s\n' "$1" >> calls
[ -f "$1" ]
[ "${FAIL:-0}" = 0 ]
mkdir -p "$1.dSYM/Contents/Resources/DWARF"
printf 'debug' > "$1.dSYM/Contents/Resources/DWARF/${1##*/}"
printf 'plist' > "$1.dSYM/Contents/Info.plist"
FAKE
chmod +x fake
: > Makefile
: > python
: > mod.so
touch -t 200001010000 Makefile python mod.so fake link_dsym.sh
sh ./link_dsym.sh "$PWD/fake" python mod.so
sh ./link_dsym.sh "$PWD/fake" python mod.so
[ "$(wc -l < calls)" -eq 2 ]
rm python.dSYM/Contents/Info.plist
sh ./link_dsym.sh "$PWD/fake" python mod.so
[ "$(wc -l < calls)" -eq 3 ]
rm python.dSYM/.whp-link-stamp
if FAIL=1 sh ./link_dsym.sh "$PWD/fake" python mod.so; then exit 1; fi
[ ! -e python.dSYM/.whp-link-stamp ]
[ "$(wc -l < calls)" -eq 4 ]
sh ./link_dsym.sh "$PWD/fake" python mod.so
[ "$(wc -l < calls)" -eq 5 ]
rm python
if sh ./link_dsym.sh "$PWD/fake" python mod.so; then exit 1; fi
[ ! -e python.dSYM/.whp-link-stamp ]
printf 'dSYM cache policy: passed\n'
