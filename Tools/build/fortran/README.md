# Optional Fortran IEEE arithmetic diagnostic

Compare a built CPython (3.12 or newer) with Fortran 2008 binary64 reference
vectors. From the CPython source root, with GNU Fortran and a native interpreter:

```sh
work=$(mktemp -d)
gfortran -std=f2008 -O0 -fno-unsafe-math-optimizations -frounding-math \
    -fsignaling-nans Tools/build/fortran/ieee_reference.f90 -o "$work/reference" &&
    "$work/reference" > "$work/vectors" &&
    ./python Tools/build/fortran/check_ieee_reference.py < "$work/vectors"
```

Replace ./python with the built interpreter's path as needed. A successful run
reports 1184 comparisons. Exit 77 from the generator indicates an unsuitable
floating-point model. A failed comparison prints the input vector.

The reference uses IEEE_NEXT_AFTER for one to four steps, and derives ULPs
using the binary exponent and precision. NaNs are compared by classification,
not payload; signed zeros are compared bitwise. Bulk steps towards zero are
excluded when the initial value is nonzero because their zero sign can differ
from repeated single steps.

This is a diagnostic, not a proof: the Fortran intrinsic and CPython's
single-step path can share the host libm. The exponent-based ULP calculation
and repeated stepping provide alternative checks of the C algorithms.
Fortran is not a configure, build, link, install, or runtime prerequisite.
No Python C ABI or guest ABI is changed.

References:
- D. Goldberg (1991), What Every Computer Scientist Should Know About
  Floating-Point Arithmetic: https://doi.org/10.1145/103162.103163
- GNU Fortran IEEE modules:
  https://gcc.gnu.org/onlinedocs/gcc-14.2.0/gfortran/IEEE-modules.html
- Python math API: https://docs.python.org/3/library/math.html

## Float rounding diagnostic

From the source root, with GNU Fortran and a built native CPython:

```sh
work=$(mktemp -d)
gfortran -std=f2008 -O0 -fcheck=all -fno-unsafe-math-optimizations \
    -frounding-math -fsignaling-nans Tools/build/fortran/rounding_reference.f90 \
    -o "$work/rounding" &&
    "$work/rounding" > "$work/rounding-vectors" &&
    ./python Tools/build/fortran/check_rounding_reference.py < "$work/rounding-vectors"
```

The expected total is 2276 reference vectors (1884 decimal and 392 integer)
and 20 API boundary checks. The oracle decomposes each binary64 input into
an exact integer numerator and power-of-two denominator, then uses integer
quotient/remainder arithmetic for ties-to-even. The vector range is bounded
to keep all intermediate integers representable in int64. The final decimal
result uses one correctly rounded division or exact integer conversion.
The diagnostic checks both sides of decimal halfway points, negative values,
signed zeros, and the integer precision boundary. Extreme ndigits,
subnormal inputs and nonfinite API cases are checked separately in Python.

The fallback double_round implementation in Objects/floatobject.c can
introduce false halfway cases when scaling in binary64 (for example,
rounding the binary64 representation of 0.15 to one decimal place).
The diagnostic tests the active interpreter implementation; it does not
force the fallback. No production arithmetic is changed by this diagnostic.

Python round contract: https://docs.python.org/3/library/functions.html#round
