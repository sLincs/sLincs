#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR
# Runs the battle prototype.  scripts/play.sh [map_name]   e.g. scripts/play.sh broken_causeway
set -euo pipefail
# shellcheck source=godot-env.sh
. "$(dirname "$0")/godot-env.sh"
if [ $# -gt 0 ]; then
  exec "$GODOT" --path . -- "--map=res://maps/$1.json"
fi
exec "$GODOT" --path .
