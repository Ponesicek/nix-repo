#!/usr/bin/env bash
# Bump sources.json to the latest stable Helium release on GitHub.
#
# Before the new hash is written, the tarball must carry a valid detached
# signature from the pinned upstream key in keys/ (fingerprint published in
# imputnet/helium-linux's README). Nix then checks that hash on every build.
set -euo pipefail
cd "$(dirname "$0")"

repo=imputnet/helium-linux
fpr=BE677C1989D35EAB2C5F26C9351601AD01D6378E
auth=()
[[ -n ${GH_TOKEN:-} ]] && auth=(--header "Authorization: Bearer $GH_TOKEN")
get() { curl --fail --silent --show-error --location "$@"; }

# /releases/latest skips drafts and prereleases.
tag=$(get "${auth[@]}" "https://api.github.com/repos/$repo/releases/latest" | jq -r .tag_name)
if [[ ! $tag =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
  echo "Unexpected Helium release tag: $tag" >&2
  exit 1
fi

current=$(jq -r .version sources.json)
if [[ $(printf '%s\n' "$tag" "$current" | sort -V | tail -1) == "$current" ]]; then
  echo "helium is up to date ($current)"
  exit 0
fi

echo "New release: $current -> $tag"
file="helium-${tag}-x86_64_linux.tar.xz"
base="https://github.com/$repo/releases/download/$tag"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# gpgv with a keyring holding only the pinned key: no other key can pass.
gpg --batch --quiet --dearmor --output "$work/upstream.gpg" "keys/$fpr.asc"
get --output "$work/$file" "$base/$file"
get --output "$work/$file.asc" "$base/$file.asc"
if ! gpgv --keyring "$work/upstream.gpg" "$work/$file.asc" "$work/$file"; then
  echo "$file is not signed by $fpr" >&2
  exit 1
fi
echo "$file: signature from $fpr is valid"

hash=$(nix hash file --type sha256 --sri "$work/$file" 2>/dev/null || nix hash file "$work/$file")
jq -n --arg version "$tag" --arg hash "$hash" '{ version: $version, hash: $hash }' > sources.json
echo "sources.json: $tag $hash"
