#!/usr/bin/env bash
set -euo pipefail

fit=$1
expected=$2
[[ "$expected" =~ ^[0-9a-f]{64}$ ]]
work=$(mktemp -d)
trap 'rm -f -- "$work/rootfs"; rmdir -- "$work"' EXIT
configs=$(fdtget -l "$fit" /configurations)
images=$(fdtget -l "$fit" /images)
test -n "$configs"
declare -A seen=()
for cfg in $configs; do
    load=$(fdtget -t s "$fit" "/configurations/$cfg" loadables)
    refs=()
    for ref in $load; do
        if [[ $(fdtget -t s "$fit" "/images/$ref" type) == filesystem ]]; then
            refs+=("$ref")
        fi
    done
    [[ ${#refs[@]} == 1 ]] || { echo "Expected one rootfs: $fit ($cfg)" >&2; exit 1; }
    ref=${refs[0]}
    [[ ! ${seen[$ref]+yes} ]] || continue
    seen[$ref]=1
    idx=$(awk -v ref="$ref" '$1==ref {print NR-1}' <<< "$images")
    test -n "$idx"
    rm -f -- "$work/rootfs"
    dumpimage -T flat_dt -p "$idx" -o "$work/rootfs" "$fit" >/dev/null
    got=$(unsquashfs -cat "$work/rootfs" usr/bin/homebox | sha256sum | awk '{print $1}')
    [[ "$got" == "$expected" ]] || {
        printf 'HomeBox mismatch in %s/%s: %s vs %s\n' "$fit" "$ref" "$got" "$expected" >&2
        exit 1
    }
    init=$(unsquashfs -cat "$work/rootfs" etc/init.d/homebox)
    grep -Fq 'procd_set_param command /usr/bin/homebox serve --host "$addr" --port 3300' <<< "$init"
    printf '%s\t%s\t%s\n' "$fit" "$ref" "$got"
done
