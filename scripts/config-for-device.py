#!/usr/bin/env python3
"""Narrow a seed .config to a single device profile.

Usage: config-for-device.py <path-to-.config> <device-profile>

Rewrites CONFIG_TARGET_DEVICE_airoha_<subtarget>_DEVICE_<name> lines so
that exactly one device is selected.  Device symbols that the seed file
did not mention are appended explicitly, so an unlisted device can never
silently default to "on" (or "off") after `make defconfig`.
"""
import re
import sys

AN7581 = (
    "airoha_an7581-evb-multievb gemtek_w1700k-ubi gemtek_xg2010g nokia_valyrian "
    "fiberhome_hg5382a fiberhome_hg5585f-ct fiberhome_hg5585f-cu "
    "fiberhome_hg5585f-ct-usb-sfp fiberhome_hg5585f-cu-usb-sfp "
    "znxt_zn515xg-d znxt_zn504xg-d unionman_ung00a h3c_hm2004-du "
    "nokia_xg-040g-md-ubi nokia_xg-040g-md-ubi-usb-sfp quantum_q1000k-ubi "
    "nokia_xg-040g-tf-ubi fiberhome_an4475-g2"
).split()

AN7583 = (
    "airoha_an7583-evb-multievb nokia_xg-040g-mf nokia_xg-040g-mf-ubi "
    "fiberhome_hg5580a-ubi fiberhome_hg5380a-ubi"
).split()

LINE = re.compile(
    r"^(# )?(CONFIG_TARGET_DEVICE_airoha_(an7581|an7583)_DEVICE_([A-Za-z0-9_-]+))"
    r"(?:=y| is not set)$"
)


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit(f"usage: {sys.argv[0]} <path-to-.config> <device-profile>")
    path, dev = sys.argv[1], sys.argv[2]

    sub = None
    if dev in AN7581:
        sub = "an7581"
    elif dev in AN7583:
        sub = "an7583"
    else:
        sys.exit(f"unknown device profile: {dev}")

    with open(path, encoding="utf-8") as fh:
        lines = fh.read().splitlines()

    out, seen = [], set()
    for ln in lines:
        m = LINE.match(ln)
        if not m:
            out.append(ln)
            continue
        arch, name = m.group(3), m.group(4)
        keep = arch == sub and name == dev
        out.append(
            f"CONFIG_TARGET_DEVICE_airoha_{arch}_DEVICE_{name}=y"
            if keep
            else f"# CONFIG_TARGET_DEVICE_airoha_{arch}_DEVICE_{name} is not set"
        )
        seen.add((arch, name))

    for arch, devices in (("an7581", AN7581), ("an7583", AN7583)):
        for name in devices:
            if (arch, name) in seen:
                continue
            keep = arch == sub and name == dev
            out.append(
                f"CONFIG_TARGET_DEVICE_airoha_{arch}_DEVICE_{name}=y"
                if keep
                else f"# CONFIG_TARGET_DEVICE_airoha_{arch}_DEVICE_{name} is not set"
            )

    with open(path, "w", encoding="utf-8") as fh:
        fh.write("\n".join(out) + "\n")

    print(f"narrowed device selection to {dev} (subtarget {sub})")


if __name__ == "__main__":
    main()
