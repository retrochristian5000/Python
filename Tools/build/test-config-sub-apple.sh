#!/bin/sh
# Regression tests for Apple's vendorless simulator aliases.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
config="$root/config.sub"
check()
{
    actual=$(sh "$config" "$1")
    if [ "$actual" != "$2" ]; then
        printf '%s: expected %s, got %s\n' "$1" "$2" "$actual" >&2
        exit 1
    fi
    [ "$(sh "$config" "$actual")" = "$actual" ]
}
reject()
{
    if sh "$config" "$1" >/dev/null 2>&1; then
        printf 'unexpected accepted target: %s\n' "$1" >&2
        exit 1
    fi
}
check arm64-ios-simulator aarch64-apple-ios-simulator
check arm64-ios18.2-simulator aarch64-apple-ios18.2-simulator
check x86_64-tvos18-simulator x86_64-apple-tvos18-simulator
check arm64-watchos11-simulator aarch64-apple-watchos11-simulator
check arm64-apple-ios18.2-simulator aarch64-apple-ios18.2-simulator
check arm64-apple-ios18.2 aarch64-apple-ios18.2
check arm64-apple-darwin25 aarch64-apple-darwin25
check x86_64-pc-linux-gnu x86_64-pc-linux-gnu
check x86_64-w64-mingw32 x86_64-w64-mingw32
reject arm64-apple-simulator
reject arm64-apple-darwin25-simulator
check arm64e-apple-darwin25 arm64e-apple-darwin25
check arm64ec-pc-windows-msvc arm64ec-pc-windows-msvc
reject arm64e-unknown-linux-gnu
reject arm64e-pc-windows-msvc
printf '%s\n' 'config.sub Apple simulator aliases: passed'
