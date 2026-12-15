#!/usr/bin/env bash
# Renders the Homebrew cask from packaging/powerups.rb.tmpl into dist/powerups.rb and checks its Ruby
# syntax. The release's cask workflow pushes the result to kedrzu/homebrew-tap.
#
#   scripts/cask.sh <version> <sha256>   e.g. 0.2.0 and the sha256 of PowerUps-0.2.0.zip
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ $# -ne 2 ]]; then
    echo "usage: $0 <version> <sha256>" >&2
    exit 2
fi
version="$1" sha256="$2"

if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "cask: '$version' is not a version like 0.2.0" >&2
    exit 1
fi
if [[ ! "$sha256" =~ ^[0-9a-f]{64}$ ]]; then
    echo "cask: '$sha256' is not a sha256 (64 lowercase hex digits)" >&2
    exit 1
fi

mkdir -p dist
cask="dist/powerups.rb"
sed -e "s/@VERSION@/$version/g" -e "s/@SHA256@/$sha256/g" packaging/powerups.rb.tmpl >"$cask"
if grep -q '@[A-Z0-9]*@' "$cask"; then
    echo "cask: $cask still holds a placeholder" >&2
    exit 1
fi
ruby -c "$cask" >/dev/null
echo "cask: $cask, powerups $version"
