#!/usr/bin/env bash
# Runs the tests of every checked-out module on an iOS simulator (the modules are iOS-only,
# so `swift test` on the Mac cannot build them). Modules outside your sparse checkout are
# skipped: add them with `scripts/modules.sh add <Module>`.
# Usage: scripts/test-all.sh            every checked-out module
#        scripts/test-all.sh CartModule only the named ones
# Set SIMULATOR to pick a device (default: the first available iPhone).
set -uo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
packages=("$@")
if [ ${#packages[@]} -eq 0 ]; then
  packages=(ModuleKit CachingModule NetworkingModule NavigationModule LoginModule CartModule ECommerceModule AppModule)
fi
if [ -n "${SIMULATOR:-}" ]; then pattern="^ +${SIMULATOR} \("; else pattern="^ +iPhone[^(]* \("; fi
device="$(xcrun simctl list devices available | grep -E "$pattern" | head -1)"
[ -n "$device" ] || { echo "No simulator matching '${SIMULATOR:-iPhone}' found; set SIMULATOR"; exit 1; }
udid="$(printf '%s' "$device" | grep -oE '[0-9A-F]{8}-[0-9A-F-]{27}')"
destination="platform=iOS Simulator,id=$udid"
echo "Testing on: $(printf '%s' "$device" | sed -E 's/^ +//; s/ \(.*//') ($udid)"

failed=()
for package in "${packages[@]}"; do
  dir="$root/$package"
  if [ ! -f "$dir/Package.swift" ]; then
    echo "- $package: not checked out (scripts/modules.sh add $package), skipped"; continue
  fi
  action=test; [ -d "$dir/Tests" ] || action=build
  output="$(cd "$dir" && xcodebuild "$action" -scheme "$package" -destination "$destination" \
    -derivedDataPath "$root/.build/test-all/$package" 2>&1 | sed 's/\x1b\[[0-9;]*m//g')"
  if printf '%s\n' "$output" | grep -qE "\*\* (TEST|BUILD) SUCCEEDED \*\*"; then
    summary="$(printf '%s\n' "$output" | grep -E 'Test run with .* passed' | tail -1 | sed 's/^[^T]*//')"
    echo "✓ $package: ${summary:-builds, no tests}"
  else
    echo "✗ $package"
    errors="$(printf '%s\n' "$output" | grep -E 'error:|recorded an issue|failed' | head -10)"
    printf '%s\n' "${errors:-$(printf '%s\n' "$output" | grep -v '^\s*$' | tail -8)}" | sed 's/^/    /'
    failed+=("$package")
  fi
done

if [ ${#failed[@]} -gt 0 ]; then
  echo "Failed: ${failed[*]}"; exit 1
fi
echo "All checked-out modules passed."
