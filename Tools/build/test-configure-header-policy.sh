#!/bin/sh
# Exercise the actual checked-in configure header policy without a full build.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
sed -n '/^# Linux kernel UAPI headers are not usable/,/^ac_header_dirent=no/p' \
    "$root/configure" > "$tmp/headers.sh"
sed -n '/^# On Linux, netlink.h requires asm\/types.h/,/^# Check for clock_t in time.h./p' \
    "$root/configure" > "$tmp/sockets.sh"
cd "$tmp"
# Report every header as present, including any stray Linux headers.
ac_fn_c_check_header_compile()
{
    printf '%s\n' "$2" >> probes
    eval "$3=yes"
}
for host_os in darwin27 ios18 tvos18 watchos11 macos27 linux-gnu linux-android freebsd14; do
    : > probes
    : > confdefs.h
    ac_includes_default=
    LINENO=1
    ac_cv_header_linux_can_raw_h=yes
    ac_cv_header_linux_random_h=yes
    . ./headers.sh
    . ./sockets.sh
    for header in sys/socket.h sys/event.h sys/epoll.h sys/eventfd.h \
        sys/timerfd.h netlink/netlink.h netcan/can.h; do
        grep -Fxq "$header" probes
    done
    case "$host_os" in
        darwin*|ios*|tvos*|watchos*|macos*)
            if grep -Eq '^(linux/|asm/types\.h$)' probes ||
                grep -Eq '^#define HAVE_(LINUX_|ASM_TYPES_H)' confdefs.h; then
                exit 1
            fi
            ;;
        *)
            [ "$(grep -Ec '^(linux/|asm/types\.h$)' probes)" = 19 ]
            grep -Fxq '#define HAVE_LINUX_CAN_RAW_H 1' confdefs.h
            ;;
    esac
    printf 'header policy %s: passed\n' "$host_os"
done
