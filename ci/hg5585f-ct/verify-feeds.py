#!/usr/bin/env python3
"""Check the historical feeds.conf before update, then attest every feed HEAD."""

import argparse
import hashlib
from pathlib import Path
import re
import subprocess

# Run 9's original full lock; run 11's feed URLs joined to the archived HEADs.
LOCKS = {
    "buyer": (11, "7f691845460254efcfc74c2fe6e0fca2b1828971b289dd1802a5253e6f7aec64"),
    "clanker": (7, "c2340b3cb7ca985e4aaa07aac459ab7ff70281699a9903ec6160987c6a8dd106"),
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", choices=LOCKS)
    parser.add_argument("--lock-only", action="store_true")
    args = parser.parse_args()
    count, expected = LOCKS[args.profile]
    data = Path("feeds.conf").read_bytes()
    if hashlib.sha256(data).hexdigest() != expected:
        raise SystemExit(f"{args.profile}: unexpected feeds.conf; no floating fallback")

    feeds = {}
    for line in data.decode("ascii").splitlines():
        match = re.fullmatch(r"src-git(?:-full)? (\w+) https://github\.com/[\w./-]+\^([a-f0-9]{40})", line)
        if not match or match[1] in feeds:
            raise SystemExit(f"Invalid or duplicate feed lock: {line}")
        feeds[match[1]] = match[2]
    if len(feeds) != count:
        raise SystemExit(f"{args.profile}: expected {count} feeds, got {len(feeds)}")
    if args.lock_only:
        return

    for name, sha in feeds.items():
        path = Path("feeds") / name
        if not (path / ".git").is_dir():
            raise SystemExit(f"{name}: missing feed checkout")
        head = subprocess.check_output(["git", "-C", path, "rev-parse", "HEAD"], text=True).strip()
        if head != sha:
            raise SystemExit(f"{name}: wanted {sha}, found {head}")
        print(name, head)


if __name__ == "__main__":
    main()
