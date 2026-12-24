#!/usr/bin/env python3
"""Copy canonical current classifier + independent rate backend to a NEW directory.
No edits to the ordinary package, shared kernel, or live device.
"""
from pathlib import Path
import argparse
import shutil
p=Path(__file__).resolve().parent
a=argparse.ArgumentParser()
a.add_argument("dest",type=Path)
a.add_argument("--veth-enforce", action="store_true")
args=a.parse_args()
dest=args.dest.resolve()
dest.mkdir(parents=True,exist_ok=False)
for src in (p.parent/"src").iterdir():
    if src.is_file():
        shutil.copy2(src,dest/src.name)
for src in ("dpi_rate_lab.h","dpi_rate_lab_core.c","dpi_rate_lab_skb.c",
            "dpi_rate_shadow.h","dpi_rate_shadow.c"):
    shutil.copy2(p/src,dest/src)
with (dest/"Makefile").open("a") as f:
    f.write("\nairoha-dpi-y += dpi_rate_lab_core.o dpi_rate_lab_skb.o dpi_rate_shadow.o\n")
    f.write("ccflags-y += -DDPI_RATE_SHADOW\n")
    if args.veth_enforce:
        f.write("ccflags-y += -DDPI_RATE_VETH_TEST\n")
print(dest)
