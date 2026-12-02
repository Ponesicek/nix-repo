#!/usr/bin/env bash
# Bump sources.json to the latest OpenMono release on GitHub.
#
# OpenMono publishes no signatures, so this trusts GitHub: each zip must match the
# SHA-256 digest GitHub computed for the release asset. Nix then checks that hash on
# every build.
set -euo pipefail
cd "$(dirname "$0")"

repo=anomalyco/openmono
auth=()
[[ -n ${GH_TOKEN:-} ]] && auth=(--header "Authorization: Bearer $GH_TOKEN")
get() { curl --fail --silent --show-error --location "$@"; }

release=$(get "${auth[@]}" "https://api.github.com/repos/$repo/releases/latest")
tag=$(jq -r .tag_name <<<"$release")
if [[ ! $tag =~ ^v([0-9]+(\.[0-9]+)+)$ ]]; then
  echo "Unexpected OpenMono release tag: $tag" >&2
  exit 1
fi
latest=${BASH_REMATCH[1]}

current=$(jq -r .version sources.json)
if [[ $(printf '%s\n' "$latest" "$current" | sort -V | tail -1) == "$current" ]]; then
  echo "openmono is up to date ($current)"
  exit 0
fi
echo "New release: $current -> $latest"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
hashes='{}'
for name in OpenMono OpenMonoNerd; do
  file="$name-$latest.zip"
  digest=$(jq -r --arg f "$file" '.assets[] | select(.name == $f) | .digest' <<<"$release")
  if [[ ! $digest =~ ^sha256:([0-9a-f]{64})$ ]]; then
    echo "No SHA-256 digest for $file" >&2
    exit 1
  fi
  sha=${BASH_REMATCH[1]}
  get --output "$work/$file" "https://github.com/$repo/releases/download/$tag/$file"
  if [[ $(sha256sum "$work/$file" | cut -d' ' -f1) != "$sha" ]]; then
    echo "SHA-256 mismatch for $file" >&2
    exit 1
  fi
  hashes=$(jq --arg n "$name" --arg h "$(nix hash convert --hash-algo sha256 --to sri "$sha")" '. + { ($n): $h }' <<<"$hashes")
done

jq -n --arg version "$latest" --argjson hashes "$hashes" '{ version: $version, hashes: $hashes }' >sources.json
echo "sources.json: $latest"
