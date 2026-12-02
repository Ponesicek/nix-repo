#!/usr/bin/env bash
# Bump sources.json to the latest Crypt dev-channel .deb.
#
# Mirrors upstream's own installer (anoma.ly/release/crypt/desktop/dev/linux-install):
# the release's update.json must carry a valid Ed25519 signature from the pinned key in
# keys/ (the same key is compiled into the app for its updater), and must name the same
# version and .deb SHA-256 as the feed. Only a strictly higher signed build number is
# taken. The .deb itself is then checked by Nix against that SHA-256 on every build.
set -euo pipefail
cd "$(dirname "$0")"

channel=dev
target=linux-x64-deb
origin=https://anoma.ly
key=$(<keys/update-ed25519.hex)
[[ $key =~ ^[0-9a-f]{64}$ ]]
get() { curl --proto '=https' --fail --silent --show-error --location "$@"; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

get "$origin/release/crypt/desktop/$channel.json" -o "$work/feed"
jq -e --arg c "$channel" '.schema == 1 and .app == "crypt" and .artifact == "desktop" and .channel == $c' "$work/feed" >/dev/null

fetch_target() {
  local hash url
  hash=$(jq -er --arg k "$1" '.release.targets[$k].sha256' "$work/feed")
  url=$(jq -er --arg k "$1" '.release.targets[$k].url' "$work/feed")
  [[ $hash =~ ^[0-9a-f]{64}$ && $url =~ ^/release/crypt/files/$hash/[A-Za-z0-9_-][A-Za-z0-9._-]*$ ]]
  get "$origin$url" -o "$2"
  [[ $(sha256sum <"$2" | cut -c1-64) == "$hash" ]]
}
fetch_target update-json "$work/meta"
fetch_target update-sig "$work/sig"

# raw Ed25519 public key -> DER SubjectPublicKeyInfo
printf "$(printf '%s' "302a300506032b6570032100$key" | sed 's/../\\x&/g')" >"$work/pub.der"
if ! openssl pkeyutl -verify -pubin -keyform DER -inkey "$work/pub.der" -rawin \
  -in "$work/meta" -sigfile "$work/sig" >/dev/null; then
  echo "update.json is not signed by the pinned Crypt key" >&2
  exit 1
fi
jq -e --slurpfile feed "$work/feed" --arg k "$target" '
  .app == "crypt" and .artifact == "desktop" and .channel == $feed[0].channel
  and .version == $feed[0].release.version
  and .targets[$k] == $feed[0].release.targets[$k].sha256' "$work/meta" >/dev/null || {
  echo "signed metadata doesn't match the feed" >&2
  exit 1
}
echo "update.json: signature from the pinned key is valid"

build=$(jq -er '.build | numbers | select(. >= 1 and . == floor)' "$work/meta")
current=$(jq -r .build sources.json)
if ((build <= current)); then
  echo "crypt is up to date (build $current)"
  exit 0
fi

version=$(jq -er .version "$work/meta")
sha=$(jq -er --arg k "$target" '.targets[$k]' "$work/meta")
url="$origin$(jq -er --arg k "$target" '.release.targets[$k].url' "$work/feed")"
hash=$(nix hash convert --hash-algo sha256 --to sri "$sha")
echo "New build: $current -> $build ($version)"
jq -n --arg version "$version" --argjson build "$build" --arg url "$url" --arg hash "$hash" \
  '{ version: $version, build: $build, url: $url, hash: $hash }' >sources.json
