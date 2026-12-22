#!/usr/bin/env bash
# Choose which module folders are checked out, with git sparse checkout. Every module is a
# folder of this one repository, on the same commits; this only changes which folders are in
# your working tree (and, in a --filter=blob:none clone, which files git downloads).
#
# Usage:
#   scripts/modules.sh use CartModule ...   check out only these modules and the modules they
#                                           depend on (read from their Package.swift)
#   scripts/modules.sh add LoginModule ...  add modules (and their dependencies) to the checkout
#   scripts/modules.sh app                  everything the app needs (App/ and every module)
#   scripts/modules.sh all                  turn sparse checkout off: the whole repository
#   scripts/modules.sh list                 show which modules are checked out
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
modules=(ModuleKit CachingModule NetworkingModule NavigationModule LoginModule CartModule ECommerceModule AppModule)

die() { echo "error: $*" >&2; exit 1; }
known() { local m; for m in "${modules[@]}"; do [ "$m" = "$1" ] && return 0; done; return 1; }

# The module and, recursively, every sibling its Package.swift lists as .package(path: "../X").
# Reads the manifest from the index, so it works for modules that are not checked out.
closure() {
  local queue=("$@") seen=() m dep
  while [ ${#queue[@]} -gt 0 ]; do
    m="${queue[0]}"; queue=("${queue[@]:1}")
    known "$m" || die "unknown module '$m' (one of: ${modules[*]})"
    case " ${seen[*]-} " in *" $m "*) continue ;; esac
    seen+=("$m")
    for dep in $(git show ":$m/Package.swift" | sed -n 's/.*\.package(path: "\.\.\/\([A-Za-z]*\)").*/\1/p'); do
      queue+=("$dep")
    done
  done
  printf '%s\n' "${seen[@]}"
}

cmd="${1:-list}"; shift || true
case "$cmd" in
  use)
    [ $# -gt 0 ] || die "name at least one module"
    folders=$(closure "$@")
    git sparse-checkout set --cone scripts $folders
    echo "✓ Checked out: $(echo $folders)" ;;
  add)
    [ $# -gt 0 ] || die "name at least one module"
    folders=$(closure "$@")
    git sparse-checkout add $folders
    echo "✓ Added: $(echo $folders)" ;;
  app)
    git sparse-checkout set --cone scripts App "${modules[@]}"
    echo "✓ Checked out App/ and every module" ;;
  all)
    git sparse-checkout disable
    echo "✓ Sparse checkout off: the whole repository is checked out" ;;
  list)
    for m in "${modules[@]}"; do
      if [ -d "$m" ]; then echo "✓ $m"; else echo "- $m (not checked out)"; fi
    done ;;
  *) die "unknown command '$cmd' (use, add, app, all, list)" ;;
esac
