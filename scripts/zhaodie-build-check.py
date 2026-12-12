#!/usr/bin/env python3
"""Fail closed on profile, package and artifact mismatches."""
from pathlib import Path
import os
import re
import subprocess
import sys

REPORT = Path("build-report")
OVERLAY = Path("configs/zhaodie-full.config")
DEVICE = "fiberhome_hg5585f-ct"
APPS = {"luci-app-store", "luci-app-passwall", "luci-app-openclash", "luci-app-diskman", "luci-theme-argon",
        "luci-i18n-diskman-zh-cn"}
FORBIDDEN = ("luci-app-quickstart", "luci-app-istoreenhance", "luci-app-passwall2",
             "luci-app-store-home", "luci-app-homepage")

def symbol(line):
    m = re.match(r"(?:# )?(CONFIG_[^ =]+)(?:=| is not set)", line)
    return m.group(1) if m else None

def configure():
    overlay = OVERLAY.read_text().splitlines()
    override = {symbol(s) for s in overlay if symbol(s)}
    out = []
    for line in Path("configs/an7581.config").read_text().splitlines():
        key = symbol(line)
        if key in override:
            continue
        if key and key.startswith(("CONFIG_TARGET_DEVICE_", "CONFIG_TARGET_airoha_an7581_DEVICE_")):
            continue
        if key and key.startswith("CONFIG_PACKAGE_") and line.startswith("# "):
            continue
        if key and key.startswith("CONFIG_PACKAGE_luci-app-passwall_"):
            continue
        out.append(line)
    Path(".config").write_text("\n".join(out + overlay) + "\n")

def required():
    return {s.split("=")[0] for s in OVERLAY.read_text().splitlines()
            if s.startswith("CONFIG_") and s.endswith("=y")}

def check_config():
    cfg = Path(".config").read_text()
    enabled = set(re.findall(r"^(CONFIG_[^=]+)=y$", cfg, re.M))
    devices = set(re.findall(r"^CONFIG_TARGET_DEVICE_airoha_an7581_DEVICE_(.+)=y$", cfg, re.M))
    if devices != {DEVICE}:
        raise SystemExit("unexpected devices: " + repr(devices))
    missing = required() - enabled
    selected = dict(re.findall(r"^CONFIG_PACKAGE_([^=]+)=([ym])$", cfg, re.M))
    forbidden = sorted(p for p in selected if p.startswith(FORBIDDEN))
    kmods = {p: v for p, v in selected.items() if p.startswith("kmod-")}
    REPORT.mkdir(exist_ok=True)
    (REPORT / "kmods-selected.txt").write_text("\n".join(f"{p}={v}" for p,v in sorted(kmods.items()))+"\n")
    (REPORT / "config-missing.txt").write_text("\n".join(sorted(missing))+"\n")
    print("selected kmods:", len(kmods), "in image:", sum(v=="y" for v in kmods.values()))
    if missing or forbidden or not kmods or "m" not in kmods.values():
        raise SystemExit(f"missing={sorted(missing)} forbidden={forbidden}; verify ALL_KMODS")
    print("CONFIG_PASS")

def image_manifest(image):
    """Generate the manifest from the per-device rootfs named in this FIT's ITS."""
    its_files = list(Path("build_dir").glob(
        "target-*/linux-airoha_an7581/tmp/" + image.name + ".its"))
    if len(its_files) != 1:
        raise SystemExit(f"{image}: expected one FIT source, got {its_files}")
    its = its_files[0]
    kdir = its.parent.parent.resolve()
    matches = re.findall(r'data\s*=\s*/incbin/\("([^"\n]+/root\.squashfs\+pkg=([0-9a-fA-F]+)\.pagesync)"\)\s*;',
                         its.read_text())
    if len(matches) != 1:
        raise SystemExit(f"{its}: expected one per-device squashfs rootfs, got {matches}")
    blob, root_id = matches[0]
    blob = Path(blob).resolve()
    if blob.parent != kdir or not blob.is_file() or not blob.stat().st_size:
        raise SystemExit(f"{its}: missing or unexpected rootfs blob {blob}")
    root = (kdir / ("target-dir-" + root_id)).resolve()
    if root.parent != kdir or not root.is_dir():
        raise SystemExit(f"{its}: missing or unexpected per-device root directory {root}")
    # Use the same host APK list flags as OpenWrt Image/Manifest, but query
    # the device root rather than TARGET_DIR_ORIG (the common rootfs).
    top = Path.cwd()
    host = top / "staging_dir/host/bin"
    output = subprocess.run(
        [str(host / "fakeroot"), str(host / "apk"), "--root", str(root),
         "--keys-dir", str(top), "--no-logfile", "--preserve-env", "list",
         "--quiet", "--manifest", "--no-network", "--repositories-file", "/dev/null"],
        env={**os.environ, "IPKG_INSTROOT": str(root)},
        check=True, text=True, stdout=subprocess.PIPE).stdout
    rows = sorted(line.strip() for line in output.splitlines() if line.strip())
    if not rows or any(len(line.split()) < 2 for line in rows):
        raise SystemExit(f"{root}: empty or malformed APK manifest")
    mf = image.with_suffix(".manifest")
    mf.write_text("\n".join(line.replace(" ", " - ", 1) for line in rows) + "\n")
    (REPORT / mf.name).write_text(mf.read_text())
    print(f"device manifest: {mf} (rootfs={root.name})")
    return mf


def check_output():
    check_config()
    target = Path("bin/targets/airoha/an7581")
    images = list(target.glob("*"+DEVICE+"*sysupgrade.itb"))
    if not images or not all(p.stat().st_size for p in images):
        raise SystemExit("CT sysupgrade image missing")
    if any(DEVICE not in p.name for p in target.glob("*sysupgrade.itb")):
        raise SystemExit("unexpected non-CT sysupgrade image")
    manifests = [image_manifest(image) for image in images]
    expected = APPS | {k.removeprefix("CONFIG_PACKAGE_") for k in required()
                       if k.startswith("CONFIG_PACKAGE_kmod-")}
    for mf in manifests:
        packages = {s.split()[0] for s in mf.read_text().splitlines() if s.strip()}
        missing = expected - packages
        forbidden = {p for p in packages if p.startswith(FORBIDDEN)}
        if missing or forbidden:
            raise SystemExit(f"{mf}: missing={sorted(missing)}, forbidden={sorted(forbidden)}")
    files = set(target.rglob("kmod-*.apk")) | set(target.rglob("kmod-*.ipk"))
    files |= set(Path("bin/packages").rglob("kmod-*.apk")) | set(Path("bin/packages").rglob("kmod-*.ipk"))
    selected = set(re.findall(r"^CONFIG_PACKAGE_(kmod-[^=]+)=[ym]$", Path(".config").read_text(), re.M))
    built = {k for k in selected if any(re.match(re.escape(k)+r"-[0-9]", p.name)
             or p.name.startswith(k+"_") or p.name in {k+".apk",k+".ipk"} for p in files)}
    missing = selected - built
    (REPORT/"kmods-built.txt").write_text("\n".join(str(p) for p in sorted(files))+"\n")
    (REPORT/"kmods-missing.txt").write_text("\n".join(sorted(missing))+"\n")
    if missing:
        raise SystemExit("missing kmod packages: "+repr(sorted(missing)))
    print("OUTPUT_PASS", len(built), "selected kmods")

if __name__ == "__main__":
    {"configure":configure, "check-config":check_config, "check-output":check_output}[sys.argv[1]]()
