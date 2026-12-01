"""Compare a built CPython with Fortran binary64 reference vectors."""
import math
import struct
import sys


def decode(bits):
    return struct.unpack('>d', bytes.fromhex(bits))[0]


def check(actual, expected, context):
    if math.isnan(expected) and math.isnan(actual):
        return
    if struct.pack('>d', actual) != struct.pack('>d', expected):
        raise AssertionError(f'{context}: {actual.hex()} != {expected.hex()}')


count = 0
for line in sys.stdin:
    op, *fields = line.split()
    if op == 'U':
        x, expected = map(decode, fields)
        check(math.ulp(x), expected, line.strip())
        count += 1
    elif op == 'N':
        steps = int(fields[0])
        x, y, expected = map(decode, fields[1:])
        if steps == 1:
            check(math.nextafter(x, y), expected, line.strip())
            count += 1
        # Repeated nextafter and the bulk API may choose different zero signs
        # when the destination is zero. Do not equate those contracts.
        if y != 0.0 or x == y:
            check(math.nextafter(x, y, steps=steps), expected, line.strip())
            count += 1
    else:
        raise ValueError(f'unknown reference operation: {op}')
if count != 1184:
    raise SystemExit('incomplete or unexpected reference vectors')
print(f'{count} binary64 comparisons passed')
