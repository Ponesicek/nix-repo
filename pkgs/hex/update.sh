#!/usr/bin/env bash
# Bump sources.json to Hex's latest GitHub release .deb.
#
# Upstream doesn't sign the Linux packages, so the pin is GitHub's own SHA-256 digest
# for the release asset; Nix then checks that hash on every build. Drafts and
# prereleases are skipped (/releases/latest never returns them), and only a newer
# version than the current one is taken.
set -euo pipefail
cd "$(dirname "$0")"

repo=anomalyco/hex
auth=()
[[ -n ${GH_TOKEN:-} ]] && auth=(--header "Authorization: Bearer $GH_TOKEN")
get() { curl --proto '=https' --fail --silent --show-error --location "$@"; }

release=$(get "${auth[@]}" "https://api.github.com/repos/$repo/releases/latest")
tag=$(jq -er .tag_name <<<"$release")
if [[ ! $tag =~ ^v([0-9]+\.[0-9]+\.[0-9]+)$ ]]; then
  echo "Unexpected tag: $tag" >&2
  exit 1
fi
version=${BASH_REMATCH[1]}
current=$(jq -r .version sources.json)
if [[ $(printf '%s\n%s\n' "$current" "$version" | sort -V | tail -1) == "$current" ]]; then
  echo "hex is up to date ($current)"
  exit 0
fi

file="hex-$version-linux-x64.deb"
asset=$(jq -e --arg f "$file" '.assets[] | select(.name == $f)' <<<"$release")
url=$(jq -er .browser_download_url <<<"$asset")
digest=$(jq -er .digest <<<"$asset")
if [[ ! $digest =~ ^sha256:([0-9a-f]{64})$ || $url != "https://github.com/$repo/releases/download/$tag/$file" ]]; then
  echo "Unexpected asset for $file: $url ($digest)" >&2
  exit 1
fi

echo "New version: $current -> $version"
jq -n --arg version "$version" --arg url "$url" \
  --arg hash "$(nix hash convert --hash-algo sha256 --to sri "${BASH_REMATCH[1]}")" \
  '{ version: $version, url: $url, hash: $hash }' >sources.json
