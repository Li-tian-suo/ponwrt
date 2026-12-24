#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Offline proof for correlating DPI original tuple and conntrack counter deltas.
No router access, no firewall changes. Unknown/ambiguous connections are omitted.
Counters are original/reply direction, not necessarily WAN upload/download.
"""
from collections import Counter, defaultdict
from dataclasses import dataclass
import ipaddress
import re

def flow_key(family, proto, src, sport, dst, dport):
    src, dst = ipaddress.ip_address(src), ipaddress.ip_address(dst)
    if src.version != family or dst.version != family or proto not in (6, 17):
        raise ValueError("family/proto")
    sport, dport = int(sport), int(dport)
    if not (0 < sport < 65536 and 0 < dport < 65536):
        raise ValueError("port")
    return family, proto, str(src), sport, str(dst), dport

def parse_dpi(text):
    apps = defaultdict(set)
    for ln in text.splitlines():
        f = ln.split("\t")
        if len(f) != 17 or f[8] in ("", "-"):
            continue
        try:
            key = flow_key(int(f[0]), int(f[1]), f[2], f[3], f[4], f[5])
            conn_id = int(f[16])
            if not (0 <= conn_id <= 0xffffffff):
                continue
        except ValueError:
            continue
        apps[key].add((conn_id, f[8]))
    return {k: next(iter(v)) for k, v in apps.items() if len(v) == 1}

@dataclass(frozen=True)
class Ct:
    key: tuple
    identity: tuple
    bytes_orig: int
    bytes_reply: int

def parse_ct(text):
    result = []
    for ln in text.splitlines():
        # conntrack -L -o extended,id uses ordered ORIGINAL and REPLY tuples.
        parts = ln.split()
        if len(parts) < 4 or parts[0] not in ("ipv4", "ipv6"):
            continue
        try:
            family = int(parts[0][-1])
            proto = int(parts[3])
            values = defaultdict(list)
            for field, value in re.findall(r"\b(src|dst|sport|dport|bytes|zone|id)=([^\s]+)", ln):
                values[field].append(value)
            if any(len(values[k]) != 2 for k in ("src", "dst", "sport", "dport", "bytes")):
                continue
            if len(values["id"]) != 1 or len(values["zone"]) > 1:
                continue
            key = flow_key(family, proto, values["src"][0], values["sport"][0], values["dst"][0], values["dport"][0])
            reply = flow_key(family, proto, values["src"][1], values["sport"][1], values["dst"][1], values["dport"][1])
            zone = int(values["zone"][0]) if values["zone"] else 0
            ident = (zone, int(values["id"][0]), key, reply)
            a, b = map(int, values["bytes"])
            if a < 0 or b < 0:
                continue
            result.append(Ct(key, ident, a, b))
        except (ValueError, IndexError):
            continue
    return result

def delta(before_dpi, before_ct, after_dpi, after_ct):
    old_apps, new_apps = parse_dpi(before_dpi), parse_dpi(after_dpi)
    old, new = parse_ct(before_ct), parse_ct(after_ct)
    old_key_counts = Counter(c.key for c in old)
    new_key_counts = Counter(c.key for c in new)
    old_ident_counts = Counter(c.identity for c in old)
    new_ident_counts = Counter(c.identity for c in new)
    prev = {c.identity: c for c in old if old_ident_counts[c.identity] == 1}
    by_app = defaultdict(lambda: [0, 0])
    matched = 0
    skipped = Counter()
    for c in new:
        # Kernel classifier deliberately records only default-zone flows.
        # Do not attribute a uniquely matching non-default-zone conntrack.
        if c.identity[0] != 0:
            skipped["unsupported_zone"] += 1
            continue
        if old_key_counts[c.key] != 1 or new_key_counts[c.key] != 1 or new_ident_counts[c.identity] != 1:
            skipped["ambiguous_or_new"] += 1
            continue
        a = old_apps.get(c.key)
        b = new_apps.get(c.key)
        if not a or a != b:
            skipped["unclassified_or_changed"] += 1
            continue
        conn_id, app = a
        if conn_id != c.identity[1]:
            skipped["dpi_conntrack_id_mismatch"] += 1
            continue
        old_c = prev.get(c.identity)
        if not old_c:
            skipped["identity_changed"] += 1
            continue
        dx, dy = c.bytes_orig-old_c.bytes_orig, c.bytes_reply-old_c.bytes_reply
        if min(dx,dy) < 0:
            skipped["counter_reset"] += 1
            continue
        by_app[app][0] += dx
        by_app[app][1] += dy
        matched += 1
    return dict(by_app), matched, dict(skipped)
