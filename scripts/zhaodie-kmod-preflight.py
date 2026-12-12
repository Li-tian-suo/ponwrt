#!/usr/bin/env python3
"""Generate exact compile targets for every selected kmod from OpenWrt metadata."""
import re
from pathlib import Path

selected = set(re.findall(r"^CONFIG_PACKAGE_(kmod-[^=]+)=[ym]$", Path(".config").read_text(), re.M))
by_name = {}
source = None
for line in Path("tmp/.packageinfo").read_text().splitlines():
    if line.startswith("Source-Makefile:"):
        source = line.split(":", 1)[1].strip()
        if not source.startswith("package/"):
            source = "package/" + source
        if not re.fullmatch(r"package/[A-Za-z0-9_./+-]+/Makefile", source) or ".." in Path(source).parts:
            raise SystemExit(f"invalid source path: {source}")
    elif line.startswith("Package:"):
        name = line.split(":", 1)[1].strip()
        if name not in selected:
            continue
        if not source or not Path(source).is_file():
            raise SystemExit(f"missing source makefile for {name}: {source}")
        by_name.setdefault(name, set()).add(source)
missing = selected - by_name.keys()
ambiguous = {k: v for k, v in by_name.items() if len(v) != 1}
if missing or ambiguous:
    raise SystemExit(f"missing kmod metadata: {sorted(missing)}; ambiguous: {ambiguous}")
report = Path("build-report")
report.mkdir(exist_ok=True)
mapping = {k: next(iter(v)) for k, v in by_name.items()}
(report/"kmod-source-map.tsv").write_text("".join(f"{k}\t{v}\n" for k,v in sorted(mapping.items())))
targets = sorted({v.removesuffix("/Makefile") + "/compile" for v in mapping.values()})
first = "package/feeds/packages/libpfring/compile"
if first not in targets or "kmod-pf-ring" not in mapping:
    raise SystemExit("PF_RING unexpectedly absent from selected module targets")
(report/"kmod-compile-targets.txt").write_text("\n".join([first]+[t for t in targets if t != first])+"\n")
print(f"{len(selected)} selected kmods -> {len(targets)} source build targets")
