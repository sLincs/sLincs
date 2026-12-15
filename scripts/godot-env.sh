# shellcheck shell=bash
# Sourced by the other scripts: finds Godot and enters the game project.
# Order: $GODOT, godot on PATH, the copy from scripts/get-godot.sh.
_cached="${XDG_CACHE_HOME:-$HOME/.cache}/tactics-godot/$(cat "$(dirname "${BASH_SOURCE[0]}")/GODOT_VERSION")"
GODOT="${GODOT:-$(command -v godot || command -v godot4 || ls "$_cached"/Godot_v*_linux.x86_64 2>/dev/null || true)}"
if [ -z "$GODOT" ]; then
  echo "Godot not found. Omarchy: omarchy/install.sh. Elsewhere: scripts/get-godot.sh. Or set GODOT=/path." >&2
  exit 127
fi
cd "$(dirname "${BASH_SOURCE[0]}")/../game" || exit 1
