# Automake build-policy test pilot

This optional maintainer harness uses Automake to generate a Makefile for
existing CPython build-policy regression scripts. It does not replace
the interpreter's Makefile.pre.in or Modules/makesetup, and neither the
main configure nor a normal CPython/QEMU bootstrap invokes it.

Requirements: GNU Autoconf 2.72 or later, Automake/aclocal 1.16 or later,
GNU Make, a POSIX shell, and the standard utilities used by the scripts.
No built CPython interpreter or C compiler is required by the selected
tests. The top-level CPython source tree is required.

From the CPython source root:

```sh
src=$(pwd -P)
(cd "$src/Tools/build/automake" && autoreconf -ivf -Werror)
build=$(mktemp -d)
cd "$build"
"$src/Tools/build/automake/configure"
make -j2 check
```

Use `test-suite.log` and the individual `.log` / `.trs` files to
inspect results. A failed test makes `make check` fail. Automake's exit
status 77 means skipped. Use `make clean` to remove test artifacts.
The seven registered tests remain usable independently in Tools/build.

The generated configure, Makefile.in, aclocal.m4 and helper scripts
are intentionally untracked; regenerate this separate maintainer package
after modifying its inputs. Do not run Automake against the root CPython
configure.ac. This pilot has no installable library or program and no
standalone distribution tarball because the tests use the parent source
tree. There is no new required bootstrap dependency or recursive
Automake invocation from the main CPython build.
