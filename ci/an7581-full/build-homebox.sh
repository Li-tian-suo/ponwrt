#!/usr/bin/env bash
set -euo pipefail
src_commit=d9c540e40cd6955620edddc12cca16ecd9bf4e32
src_sha=deff13b4c8507c1287a75fb2d33833d5aa2d8651697f82e3050e82b41870859f
rust=1.100.1
target=aarch64-unknown-linux-musl
patch_file="$(cd "$(dirname "$0")" && pwd)/homebox-128k.patch"
out="$(realpath -m "$1")"
mkdir -p "$out"
cd "$(mktemp -d)"
curl --fail --location --retry 3 --output source.tar.gz \
  "https://codeload.github.com/XGHeaven/homebox/tar.gz/$src_commit"
printf '%s  source.tar.gz\n' "$src_sha" | sha256sum -c -
tar -xzf source.tar.gz --strip-components=1
patch --batch --forward --fuzz=0 -p1 < "$patch_file"
(
  cd web
  corepack pnpm install --frozen-lockfile
  corepack pnpm test
  NODE_ENV=production corepack pnpm run build
)
rustup toolchain install "$rust" --profile minimal --target "$target"
export CC_aarch64_unknown_linux_musl=aarch64-linux-gnu-gcc
# The Rust sysroot provides musl libc. Do not emit glibc-specific
# fortified helper symbols when building C dependencies with GNU GCC.
export CFLAGS_aarch64_unknown_linux_musl='-U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0'
export AR_aarch64_unknown_linux_musl=aarch64-linux-gnu-ar
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_MUSL_LINKER=aarch64-linux-gnu-gcc
(
  cd server
  HOMEBOX_ENV=production cargo +"$rust" build --locked --release --target "$target"
)
install -m 0755 "server/target/$target/release/homebox" "$out/homebox"
readelf -h "$out/homebox" | grep 'AArch64'
headers=$(readelf -l "$out/homebox")
if grep -Eq 'Requesting program interpreter|[[:space:]]INTERP[[:space:]]' <<< "$headers"; then
  echo "HomeBox must be statically linked" >&2
  exit 1
fi
{
  printf 'homebox-upstream %s\nhomebox-source-archive %s\n' "$src_commit" "$src_sha"
  printf 'homebox-download-chunk 131072\n'
  printf 'homebox-toolchain '; rustc +"$rust" --version
  printf 'homebox-patch '; sha256sum "$patch_file" | awk '{print $1}'
  printf 'homebox-binary '; sha256sum "$out/homebox" | awk '{print $1}'
} > "$out/source-revision.txt"
(cd "$out" && sha256sum homebox source-revision.txt > sha256sums)
