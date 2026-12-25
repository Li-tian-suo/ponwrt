#!/usr/bin/env bash
# Optional XXmesh controller and agent, pinned for reproducible builds.
set -euo pipefail
controller="${XXMESH_CONTROLLER:-false}"
agent="${XXMESH_AGENT:-false}"
case "$controller" in true|false) ;; *) echo "Invalid XXMESH_CONTROLLER: $controller" >&2; exit 2;; esac
case "$agent" in true|false) ;; *) echo "Invalid XXMESH_AGENT: $agent" >&2; exit 2;; esac
controller_sha=28465e640a1cb16a3d420ba36717b3588cd6be2e
agent_sha=c28b8aa9c929a401bcf601a1bfad7a1b29044ba6
controller_packages=(zmeshd-ir zmeshd zmesh-ctl luci-app-zmesh)
agent_packages=(zmesh-agent)
selected_packages() {
  if [[ "$controller" == true ]]; then printf '%s\n' "${controller_packages[@]}"; fi
  if [[ "$agent" == true ]]; then printf '%s\n' "${agent_packages[@]}"; fi
  return 0
}
fetch_pinned() {
  local path="$1" repo="$2" sha="$3"
  [[ ! -e "$path" ]] || { echo "Package directory already exists: $path" >&2; exit 1; }
  git init -q "$path"
  git -C "$path" remote add origin "$repo"
  git -C "$path" fetch -q --depth 1 origin "$sha"
  git -C "$path" checkout -q --detach FETCH_HEAD
  [[ "$(git -C "$path" rev-parse HEAD)" == "$sha" ]]
}
case "${1:-}" in
  fetch)
    printf 'xxmesh_controller=%s\nxxmesh_agent=%s\n' "$controller" "$agent" > xxmesh-revisions.txt
    if [[ "$controller" == true ]]; then
      fetch_pinned package/xxmesh-controller https://github.com/xxxpush/xxmesh.git "$controller_sha"
      test -f package/xxmesh-controller/zmesh/Makefile
      test -f package/xxmesh-controller/luci-app-zmesh/Makefile
      printf 'xxmesh %s\n' "$controller_sha" >> xxmesh-revisions.txt
    fi
    if [[ "$agent" == true ]]; then
      fetch_pinned package/xxmesh-agent https://github.com/xxxpush/xxmesh-agent.git "$agent_sha"
      test -f package/xxmesh-agent/zmesh-agent/Makefile
      printf 'xxmesh-agent %s\n' "$agent_sha" >> xxmesh-revisions.txt
    fi
    ;;
  packages) selected_packages ;;
  configure)
    test -f .config
    # Remove stale explicit selections before applying the requested roles.
    for p in "${controller_packages[@]}" "${agent_packages[@]}"; do
      sed -i -E "/^(# )?CONFIG_PACKAGE_${p}(=| is not set)/d" .config
    done
    while IFS= read -r p; do
      [[ -n "$p" ]] && printf 'CONFIG_PACKAGE_%s=y\n' "$p"
    done < <(selected_packages) >> .config
    for p in ZMESH_BUILD_FULL ZMESH_ENABLE_DLOPEN ZMESH_AGENT_MOD_ZWRT; do
      sed -i -E "/^(# )?CONFIG_${p}(=| is not set)/d" .config
    done
    if [[ "$controller" == true ]]; then
      printf '%s\n' CONFIG_ZMESH_BUILD_FULL=y CONFIG_ZMESH_ENABLE_DLOPEN=y >> .config
    fi
    if [[ "$agent" == true ]]; then
      printf '%s\n' CONFIG_ZMESH_AGENT_MOD_ZWRT=y >> .config
    fi
    ;;
  verify)
    for p in "${controller_packages[@]}" "${agent_packages[@]}"; do
      if selected_packages | grep -Fxq "$p"; then
        grep -Fxq "CONFIG_PACKAGE_${p}=y" .config || { echo "::error::Selected XXmesh package missing: $p"; exit 1; }
      elif grep -Eq "^CONFIG_PACKAGE_${p}=[ym]$" .config; then
        echo "::error::Unselected XXmesh package included: $p"; exit 1
      fi
    done
    ;;
  manifest)
    shift
    [[ "$#" -gt 0 ]] || { echo "::error::No firmware manifests to verify"; exit 1; }
    for manifest in "$@"; do
      test -s "$manifest"
      for p in "${controller_packages[@]}" "${agent_packages[@]}"; do
        if selected_packages | grep -Fxq "$p"; then
          awk -v p="$p" '$1 == p {ok=1} END {exit !ok}' "$manifest" || { echo "::error::Selected XXmesh package missing in $manifest: $p"; exit 1; }
        elif awk -v p="$p" '$1 == p {ok=1} END {exit !ok}' "$manifest"; then
          echo "::error::Unselected XXmesh package present in $manifest: $p"; exit 1
        fi
      done
    done
    ;;
  *) echo "Usage: $0 {fetch|packages|configure|verify|manifest FILE...}" >&2; exit 2 ;;
esac
