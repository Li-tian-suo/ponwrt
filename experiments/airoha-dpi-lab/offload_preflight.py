#!/usr/bin/env python3
"""Offline fw4 template audit; never touches a running router."""
import argparse
import json
import re
from pathlib import Path

ROUTED_RULE = "meta l4proto { tcp, udp } flow offload @ft;"
BRIDGE_RULE = "meta l4proto { tcp, udp } flow offload @fb;"
GATED_RULE = "ct zone 0 ct mark & 0x80000000 == 0x80000000 " + ROUTED_RULE
# Match observed whole-width writes, not arbitrary mentions or packet marks.
WHOLE_WRITES = re.compile(
    r"\bct\s+mark\s+set\s+(?:meta\s+)?mark\b|"
    r"\bCONNMARK\s+--(?:save|restore)-mark\b"
)
MASK_OPTIONS = re.compile(r"--(?:mask|nfmask|ctmask)(?:\s|=)")


def mark_conflicts(sources):
    """Return confirmed whole-word conflict candidates; not a complete parser."""
    found = []
    for name, source in sources.items():
        for n, line in enumerate(source.splitlines(), 1):
            if line.lstrip().startswith("#"):
                continue
            if WHOLE_WRITES.search(line) and not MASK_OPTIONS.search(line):
                found.append({"source": name, "line": n, "text": line.strip()})
    return found


def offline_gate(template, *, conflicts, ownership_proven=False):
    """Return an isolated candidate only after explicit ownership evidence.

    Never infer absence of conflicts from an incomplete source listing.
    Does not authorize an active policy or firewall reload.
    """
    if conflicts or not ownership_proven:
        raise ValueError("DPI ct mark ownership not established")
    if template.count(ROUTED_RULE) != 1 or template.count(BRIDGE_RULE) != 1:
        raise ValueError("unexpected fw4 template; no replacement")
    if GATED_RULE in template:
        raise ValueError("already gated")
    return template.replace(ROUTED_RULE, GATED_RULE, 1)


def audit_ruleset(ruleset, remaining_offload_ids=None):
    """Conservative offline check of nft JSON plus captured CT offload IDs.

    A clear observed software-only state is not permission to enable DPI:
    sources must be complete, no concurrent external rule changes, and
    actual PPE state independently verified before any policy activation.
    """
    nft = ruleset.get("nftables")
    if not isinstance(nft, list) or not nft:
        raise ValueError("missing full nft JSON ruleset")
    flowtables, flow_actions = [], []
    for obj in nft:
        if not isinstance(obj, dict):
            raise ValueError("invalid nft JSON object")
        if "flowtable" in obj:
            flowtables.append(obj["flowtable"])
        if "rule" in obj:
            rule = obj["rule"]
            expr = rule.get("expr")
            if not isinstance(expr, list):
                raise ValueError("rule has no expression list")
            for entry in expr:
                if not isinstance(entry, dict):
                    raise ValueError("invalid rule expression")
                if "flow" in entry or "flow_offload" in entry or "flowtable" in entry:
                    flow_actions.append({"family": rule.get("family"),
                                         "table": rule.get("table"),
                                         "chain": rule.get("chain")})
    if remaining_offload_ids is not None and not isinstance(remaining_offload_ids, list):
        raise ValueError("invalid CT snapshot")
    return {"flowtables": flowtables, "flow_actions": flow_actions,
            "ct_offload_snapshot_present": remaining_offload_ids is not None,
            "remaining_offload_ids": remaining_offload_ids,
            "observed_clear": not flowtables and not flow_actions and remaining_offload_ids == [],
            "enable_authorized": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sources", nargs="+", type=Path)
    args = parser.parse_args()
    result = mark_conflicts({str(p): p.read_text(errors="replace") for p in args.sources})
    print(json.dumps({"conflicts": result, "mark_ownership_proven": False,
                      "enable_authorized": False}, indent=2))
    return 1 if result else 0


if __name__ == "__main__":
    raise SystemExit(main())
