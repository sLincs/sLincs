#!/usr/bin/env bash
# Downloads the official Godot editor binary that matches this project (scripts/GODOT_VERSION)
# into ~/.cache/tactics-godot/ and verifies its checksum. For machines without Godot,
# such as Cloudroom cloud sandboxes. Prints the binary path; other scripts use it automatically.
set -euo pipefail
VERSION="$(cat "$(dirname "$0")/GODOT_VERSION")"
DIR="${XDG_CACHE_HOME:-$HOME/.cache}/tactics-godot/$VERSION"
BIN="$DIR/Godot_v${VERSION}_linux.x86_64"
if [ -x "$BIN" ]; then echo "$BIN"; exit 0; fi
case "$(uname -m)" in x86_64) ;; *) echo "Only x86_64 Linux is handled here" >&2; exit 1 ;; esac
mkdir -p "$DIR"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
base="https://github.com/godotengine/godot/releases/download/$VERSION"
zip="Godot_v${VERSION}_linux.x86_64.zip"
echo "Downloading Godot $VERSION..." >&2
curl -fsSL --retry 3 -o "$tmp/$zip" "$base/$zip"
curl -fsSL --retry 3 -o "$tmp/SHA512-SUMS.txt" "$base/SHA512-SUMS.txt"
(cd "$tmp" && grep " $zip\$" SHA512-SUMS.txt | sha512sum -c - >&2)
unzip -q -o "$tmp/$zip" -d "$DIR"
chmod +x "$BIN"
echo "$BIN"
