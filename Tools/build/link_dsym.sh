#!/bin/sh
# Link debug symbols only after the image has been built and validated.
set -eu
tool=$1
shift
[ -x "$tool" ] || { printf 'error: dsymutil is not executable: %s\n' "$tool" >&2; exit 1; }
for image do
    bundle=$image.dSYM
    stamp=$bundle/.whp-link-stamp
    dwarf=$bundle/Contents/Resources/DWARF/${image##*/}
    plist=$bundle/Contents/Info.plist
    if [ -f "$image" ] && [ -s "$dwarf" ] && [ -s "$plist" ] && [ -f "$stamp" ] &&
       [ "$stamp" -nt "$image" ] && [ "$stamp" -nt "$tool" ] &&
       [ "$stamp" -nt Makefile ] && [ "$stamp" -nt "$0" ]; then
        continue
    fi
    rm -f "$stamp"
    printf '%s %s\n' "$tool" "$image"
    "$tool" "$image"
    if [ ! -s "$dwarf" ] || [ ! -s "$plist" ]; then
        printf 'error: incomplete dSYM bundle for %s\n' "$image" >&2
        exit 1
    fi
    touch "$stamp"
done
