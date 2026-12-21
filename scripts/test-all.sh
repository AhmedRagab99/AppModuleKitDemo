#!/usr/bin/env bash
# Runs the tests of every module package (each one a git submodule).
# Usage: scripts/test-all.sh            all packages
#        scripts/test-all.sh CartModule only the named ones
set -uo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
packages=("$@")
if [ ${#packages[@]} -eq 0 ]; then
  packages=(ModuleKit CachingModule NetworkingModule NavigationModule LoginModule CartModule PaymentModule ECommerceModule FoodMarketPlaceModule TelecomModule AppModule)
fi

failed=()
for package in "${packages[@]}"; do
  dir="$root/Modules/$package"
  if [ ! -f "$dir/Package.swift" ]; then
    echo "✗ $package: not checked out (run scripts/bootstrap.sh)"; failed+=("$package"); continue
  fi
  if [ ! -d "$dir/Tests" ]; then
    if (cd "$dir" && swift build >/dev/null 2>&1); then echo "✓ $package (builds, no tests)"; else echo "✗ $package: build failed"; failed+=("$package"); fi
    continue
  fi
  output="$(cd "$dir" && swift test 2>&1)"
  summary="$(printf '%s\n' "$output" | sed 's/\x1b\[[0-9;]*m//g' | grep -E 'Test run with .* (passed|failed)' | tail -1 | sed 's/^[^T]*//')"
  if printf '%s\n' "$output" | grep -qE 'Test run with .* passed'; then
    echo "✓ $package: $summary"
  else
    echo "✗ $package: ${summary:-build or test failure}"
    printf '%s\n' "$output" | sed 's/\x1b\[[0-9;]*m//g' | grep -E 'error:|recorded an issue' | head -10 | sed 's/^/    /'
    failed+=("$package")
  fi
done

if [ ${#failed[@]} -gt 0 ]; then
  echo "Failed: ${failed[*]}"; exit 1
fi
echo "All packages passed."
