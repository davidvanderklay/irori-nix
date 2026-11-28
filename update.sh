#!/usr/bin/env bash
# Points sources.json at the latest Irori release and prints its version.
set -euo pipefail

release_api="https://api.github.com/repos/irori-app/irori/releases/latest"

api_headers=(
  -H "Accept: application/vnd.github+json"
  -H "X-GitHub-Api-Version: 2022-11-28"
)
if [[ -n "${GITHUB_TOKEN:-}" ]]; then
  api_headers+=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
fi

release_json="$(curl -fsSL "${api_headers[@]}" "$release_api")"
tag="$(jq -er '.tag_name' <<<"$release_json")"
version="${tag#v}"

# Prints the SRI hash of a release asset, downloading it if GitHub has no digest.
asset_hash() {
  local name="$1" digest
  digest="$(jq -r --arg name "$name" '.assets[] | select(.name == $name) | .digest // empty' <<<"$release_json")"
  if [[ -z "$digest" ]]; then
    local url
    url="$(jq -er --arg name "$name" '.assets[] | select(.name == $name) | .browser_download_url' <<<"$release_json")"
    digest="$(curl -fsSL "$url" | sha256sum | awk '{ print $1 }')"
  fi
  nix hash convert --hash-algo sha256 --to sri "${digest#sha256:}"
}

x86_hash="$(asset_hash "Irori-${version}-linux.tar.gz")"
arm_hash="$(asset_hash "Irori-${version}-linux-arm64.tar.gz")"

jq -n --arg version "$version" --arg x86 "$x86_hash" --arg arm "$arm_hash" '{
  version: $version,
  "x86_64-linux": { suffix: "", hash: $x86 },
  "aarch64-linux": { suffix: "-arm64", hash: $arm }
}' >sources.json

printf '%s\n' "$version"
