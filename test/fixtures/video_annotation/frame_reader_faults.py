#!/usr/bin/env python3
"""Faulting IPC peer for bounded decoding/cancellation contracts, not media."""
import struct
import sys
import time

mode = sys.argv[1]
request = int(sys.stdin.readline())
if mode == 'hang':
    time.sleep(30)
    sys.exit(0)
length = 0xffffffff if mode == 'oversized' else 100 * 100 * 4
magic = b'NOPE' if mode == 'malformed' else b'FRAM'
header = struct.pack('<4sIIqI', magic, 100, 100, request, length)
for byte in header:
    sys.stdout.buffer.write(bytes([byte]))
    sys.stdout.buffer.flush()
if mode == 'truncated':
    sys.stdout.buffer.write(b'\x00' * 7)
    sys.stdout.buffer.flush()
sys.exit(0)
