#!/usr/bin/env bash
# Bump sources.json to the latest OpenCode (Rune) dev-channel .deb.
#
# Upstream signs the macOS and Windows builds but not the Linux packages
# (docs/releasing.md), so this requires two independent sources to agree: the
# release feed on anoma.ly (what upstream's own download links serve) and GitHub's
# SHA-256 digest for the same file on the mirrored v<version> release. Revoked
# versions are skipped, and only a strictly higher dev build number is taken. Nix
# then checks that SHA-256 on every build.
set -euo pipefail
cd "$(dirname "$0")"

channel=dev
target=linux-x64-deb
origin=https://anoma.ly
repo=anomalyco/opencode-rune
auth=()
[[ -n ${GH_TOKEN:-} ]] && auth=(--header "Authorization: Bearer $GH_TOKEN")
get() { curl --proto '=https' --fail --silent --show-error --location "$@"; }

feed=$(get "$origin/release/opencode/desktop-rune/$channel.json")
jq -e --arg c "$channel" '.schema == 1 and .app == "opencode" and .artifact == "desktop-rune" and .channel == $c' <<<"$feed" >/dev/null

version=$(jq -er .release.version <<<"$feed")
if [[ ! $version =~ ^0\.0\.0-dev-([0-9]+)$ ]]; then
  echo "Unexpected version: $version" >&2
  exit 1
fi
build=${BASH_REMATCH[1]}
if jq -e --arg v "$version" '.release.revoked_versions // [] | index($v)' <<<"$feed" >/dev/null; then
  echo "$version is revoked upstream, keeping the current build" >&2
  exit 0
fi
current=$(jq -r .build sources.json)
if ((build <= current)); then
  echo "opencode-rune is up to date (build $current)"
  exit 0
fi

sha=$(jq -er --arg k "$target" '.release.targets[$k].sha256' <<<"$feed")
path=$(jq -er --arg k "$target" '.release.targets[$k].url' <<<"$feed")
file="OpenCode-Rune-$version-linux-x64.deb"
if [[ ! $sha =~ ^[0-9a-f]{64}$ || $path != "/release/opencode/files/$sha/$file" ]]; then
  echo "Unexpected feed entry for $target: $path" >&2
  exit 1
fi

digest=$(get "${auth[@]}" "https://api.github.com/repos/$repo/releases/tags/v$version" |
  jq -r --arg f "$file" '.assets[] | select(.name == $f) | .digest')
if [[ $digest != "sha256:$sha" ]]; then
  echo "GitHub's digest for $file ($digest) doesn't match the feed ($sha)" >&2
  exit 1
fi
echo "$file: anoma.ly feed and GitHub agree on $sha"

echo "New build: $current -> $build ($version)"
jq -n --arg version "$version" --argjson build "$build" --arg url "$origin$path" \
  --arg hash "$(nix hash convert --hash-algo sha256 --to sri "$sha")" \
  '{ version: $version, build: $build, url: $url, hash: $hash }' >sources.json
