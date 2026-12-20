#!/usr/bin/env python3
"""Offline analysis of timestamped NPU status snapshots; never accesses hardware."""
import argparse
from collections import Counter
import json
import math
import re
import sys

PC = re.compile(r'^core=([0-7]) BOOT_BASE=(0x[0-9a-fA-F]{1,8}) PC=(0x[0-9a-fA-F]{1,8})\s*$')


def analyze(lines):
    cores = [dict(samples=0, missing=0, changes=0, comparisons=0,
                  boot_changes=0, pc=Counter()) for _ in range(8)]
    previous = [None] * 8
    last_time = None
    first_time = None
    shortest, longest = math.inf, 0
    changes_456 = [0] * 4
    group = (4, 5, 6)
    frames = 0
    for number, line in enumerate(lines, 1):
        if not line.strip():
            continue
        frame = json.loads(line)
        t, status = frame['monotonic_s'], frame['status']
        if (isinstance(t, bool) or not isinstance(t, (int, float)) or
                not math.isfinite(t) or t < 0 or
                (last_time is not None and t <= last_time)):
            raise ValueError(f'line {number}: invalid or non-increasing timestamp')
        if not isinstance(status, str):
            raise ValueError(f'line {number}: status must be a string')
        if last_time is None:
            first_time = t
        else:
            shortest = min(shortest, t - last_time)
            longest = max(longest, t - last_time)
        last_time = t
        frames += 1
        found = {}
        for row in status.splitlines():
            m = PC.fullmatch(row)
            if not m:
                continue
            hart, boot, pc = int(m[1]), int(m[2], 16), int(m[3], 16)
            if hart in found:
                raise ValueError(f'line {number}: duplicate core {hart}')
            found[hart] = (boot, pc)
        if all(h in found and previous[h] is not None and
               previous[h][0] == found[h][0] for h in group):
            changes_456[sum(previous[h][1] != found[h][1] for h in group)] += 1
        for hart, c in enumerate(cores):
            current = found.get(hart)
            old = previous[hart]
            previous[hart] = current
            if current is None:
                c['missing'] += 1
                continue
            c['samples'] += 1
            c['pc'][current[1]] += 1
            if old is not None:
                if old[0] != current[0]:
                    c['boot_changes'] += 1
                else:
                    c['comparisons'] += 1
                    c['changes'] += old[1] != current[1]
    if not frames:
        raise ValueError('no snapshots')
    result = []
    for hart, c in enumerate(cores):
        n = c['comparisons']
        result.append(dict(core=hart, samples=c['samples'], missing=c['missing'],
                           boot_changes=c['boot_changes'], comparisons=n,
                           pc_change_fraction=c['changes'] / n if n else None,
                           distinct_pcs=len(c['pc']),
                           top_pcs=[dict(pc=f'0x{p:08x}', count=count)
                                    for p, count in c['pc'].most_common(8)],
                           busy_fraction=None))
    return dict(frames=frames, cores=result,
                interval_s=dict(min=shortest, max=longest,
                                mean=(last_time - first_time) / (frames - 1))
                if frames > 1 else None,
                cores_456=dict(intervals_by_changed_pc_count=changes_456,
                               skipped_intervals=frames - 1 - sum(changes_456)),
                warning='PC change fraction is not CPU utilization; boot changes and missing samples break comparisons.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('capture', help='JSONL: monotonic_s and status per snapshot')
    args = parser.parse_args()
    try:
        with open(args.capture, encoding='utf-8') as f:
            print(json.dumps(analyze(f), indent=2, allow_nan=False))
    except (OSError, ValueError, TypeError, KeyError) as exc:
        print(f'error: {exc}', file=sys.stderr)
        return 2
    return 0


if __name__ == '__main__':
    sys.exit(main())
