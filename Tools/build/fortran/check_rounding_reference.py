"""Compare CPython float rounding with Fortran exact-rational vectors."""
import math
import struct
import sys


def decode(bits):
    return struct.unpack('>d', bytes.fromhex(bits))[0]


def check_float(actual, expected, context):
    if type(actual) is not float or struct.pack('>d', actual) != struct.pack('>d', expected):
        raise AssertionError(f'{context}: {actual!r} != {expected!r}')


def raises(error, value):
    try:
        round(value)
    except error:
        return
    raise AssertionError(f'expected {error.__name__} for {value!r}')


count = 0
finished = False
for line in sys.stdin:
    if finished:
        raise ValueError('unexpected data after END')
    op, *fields = line.split()
    if op == 'D':
        x, places, expected = decode(fields[0]), int(fields[1]), decode(fields[2])
        check_float(round(x, places), expected, line.strip())
    elif op == 'I':
        x, expected = decode(fields[0]), int(fields[1])
        actual = round(x)
        if type(actual) is not int or actual != expected:
            raise AssertionError(f'{line.strip()}: {actual!r} != {expected}')
    elif op == 'END' and not fields:
        finished = True
        continue
    else:
        raise ValueError(f'unknown reference operation: {op}')
    count += 1
if not finished or count != 2276:
    raise SystemExit(f'incomplete or unexpected reference vectors: {count}')

# The rational oracle is deliberately bounded; check API extremes separately.
for x in (0.0, -0.0, 1.25, -1.25, math.ulp(0.0), -math.ulp(0.0), sys.float_info.max):
    check_float(round(x, 10**100), x, 'extreme positive ndigits')
    check_float(round(x, -10**100), math.copysign(0.0, x), 'extreme negative ndigits')
for x in (math.inf, -math.inf):
    check_float(round(x, 0), x, 'infinity with ndigits')
    raises(OverflowError, x)
if not math.isnan(round(math.nan, 0)):
    raise AssertionError('NaN with ndigits')
raises(ValueError, math.nan)
print(f'{count} exact-rational comparisons and 20 API boundary checks passed')
