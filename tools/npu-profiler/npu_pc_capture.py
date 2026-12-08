#!/usr/bin/env python3
"""Read-only, bounded capture of an existing NPU debugfs status endpoint."""
import argparse
import json
import math
import re
import sys
import time

ROW = re.compile(r'^core=[0-7] BOOT_BASE=0x[0-9a-fA-F]{1,8} PC=0x[0-9a-fA-F]{1,8}$')
DEFAULT = '/sys/kernel/debug/airoha_npu_aux/status'


def capture(path, count, interval, out):
    if not 1 <= count <= 10000 or not math.isfinite(interval) or not .02 <= interval <= 60:
        raise ValueError('count must be 1..10000 and interval 0.02..60 seconds')
    for i in range(count):
        start = time.monotonic()
        with open(path, 'r', encoding='ascii') as f:
            status = f.read(65537)
        if len(status) > 65536:
            raise ValueError('status exceeds 64 KiB')
        end = time.monotonic()
        if not any(ROW.fullmatch(row) for row in status.splitlines()):
            raise ValueError('no recognized core rows in status endpoint')
        print(json.dumps({'monotonic_s': (start+end)/2, 'read_duration_s': end-start,
                          'status': status}), file=out, flush=True)
        if i+1 < count:
            time.sleep(max(0, interval-(time.monotonic()-start)))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--status', default=DEFAULT)
    p.add_argument('--count', type=int, default=100)
    p.add_argument('--interval', type=float, default=.1)
    a = p.parse_args()
    try:
        capture(a.status, a.count, a.interval, sys.stdout)
    except (OSError, ValueError) as exc:
        print(f'capture failed: {exc}', file=sys.stderr)
        return 2
    except KeyboardInterrupt:
        return 130
    return 0


if __name__ == '__main__':
    sys.exit(main())
