#!/usr/bin/env bash
# Run every pkgs/*/update.sh with the tools they need, then build whatever changed.
# Locally: ./scripts/update.sh      CI: .github/workflows/update.yml
set -euo pipefail
cd "$(dirname "$0")/.."

tools=(nixpkgs#curl nixpkgs#jq nixpkgs#gnupg nixpkgs#openssl nixpkgs#coreutils)
status=0
for script in pkgs/*/update.sh; do
  name=$(basename "$(dirname "$script")")
  echo "::group::$name"
  if ! nix shell "${tools[@]}" --command "$script"; then
    echo "::error::$name: update failed"
    status=1
  fi
  echo "::endgroup::"
done

for name in $(git diff --name-only -- pkgs | cut -d/ -f2 | sort -u); do
  echo "Building $name"
  nix build --no-link --print-build-logs ".#$name" || status=1
done
exit $status
