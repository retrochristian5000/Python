#!/usr/bin/env bash

set -e -x

# The check_autoconf_regen job of .github/workflows/build.yml must kept in
# sync with this script. Use the same container image than the job so the job
# doesn't need to run autoreconf in a container.
IMAGE="ghcr.io/python/autoconf:2025.01.02.12581854023"
AUTORECONF="autoreconf -ivf -Werror"

WORK_DIR="/src"

abs_srcdir=$(cd -- "$(dirname -- "$0")/../.." && pwd)

# Reuse the checked-in macro snapshot for local configure.ac edits.
# Full regeneration is still required when macro dependencies change.
if [[ ${1:-} == --local ]]; then
    if [[ $# != 1 ]]; then
        echo 'usage: regen-configure.sh [--local]' >&2
        exit 2
    fi
    cd "$abs_srcdir"
    if [[ ! -r aclocal.m4 ]]; then
        echo 'missing aclocal.m4; use full regeneration' >&2
        exit 1
    fi
    autoconf_cmd=${AUTOCONF:-autoconf}
    autoheader_cmd=${AUTOHEADER:-autoheader}
    for tool in "$autoconf_cmd" "$autoheader_cmd"; do
        version=$("$tool" --version)
        if [[ ${version%%

if podman --version &>/dev/null; then
    RUNTIME="podman"
elif docker --version &>/dev/null; then
    RUNTIME="docker"
else
    echo "$@ needs either Podman or Docker container runtime." >&2
    exit 1
fi

PATH_OPT=""
if command -v selinuxenabled >/dev/null && selinuxenabled; then
    PATH_OPT=":Z"
fi

"$RUNTIME" run --rm -v "$abs_srcdir:$WORK_DIR$PATH_OPT" "$IMAGE"
\n'*} != *' (GNU Autoconf) 2.72' ]]; then
            echo "GNU Autoconf 2.72 required: $tool" >&2
            exit 1
        fi
    done
    "$autoconf_cmd" -f -Werror
    "$autoheader_cmd" -f -Werror
    exit 0
fi

if podman --version &>/dev/null; then
    RUNTIME="podman"
elif docker --version &>/dev/null; then
    RUNTIME="docker"
else
    echo "$@ needs either Podman or Docker container runtime." >&2
    exit 1
fi

PATH_OPT=""
if command -v selinuxenabled >/dev/null && selinuxenabled; then
    PATH_OPT=":Z"
fi

"$RUNTIME" run --rm -v "$abs_srcdir:$WORK_DIR$PATH_OPT" "$IMAGE"
