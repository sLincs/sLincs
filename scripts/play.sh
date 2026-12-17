#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR
# Runs a battle.  scripts/play.sh [name] [--watch=1,3]
#   no name: the opening battle (battles/opening_ambush.json)
#   a battle name plays battles/<name>.json; otherwise maps/<name>.json as a plain skirmish
set -euo pipefail
# shellcheck source=godot-env.sh
. "$(dirname "$0")/godot-env.sh"
if [ $# -gt 0 ] && [[ "$1" != --* ]]; then
  if [ -f "battles/$1.json" ]; then
    set -- "--battle=res://battles/$1.json" "${@:2}"
  else
    set -- "--map=res://maps/$1.json" "${@:2}"
  fi
fi
exec "$GODOT" --path . -- "$@"
