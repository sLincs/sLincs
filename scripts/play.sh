#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR
# Runs a battle.  scripts/play.sh [name] [--watch=1,3]
#   no name: the opening battle (battles/opening_ambush.json)
#   a battle name plays battles/<name>.json; otherwise maps/<name>.json as a plain skirmish
#   world: the campaign from Westhaven (--atlas: debug preview with every road)
#   party: Units with the opening roster and stash (--sample: dev balances and stash, --no-stash: empty)
#   party --options: open the Options tab
#   items: the Inventory tab
#   jobs: the same, opened on Job Assignment for the first member
set -euo pipefail
# shellcheck source=godot-env.sh
. "$(dirname "$0")/godot-env.sh"
if [ "${1:-}" = world ]; then
  exec "$GODOT" --path . res://scenes/world.tscn -- "${@:2}"
fi
if [ "${1:-}" = party ]; then
  exec "$GODOT" --path . res://scenes/party.tscn -- "${@:2}"
fi
if [ "${1:-}" = items ]; then
  exec "$GODOT" --path . res://scenes/party.tscn -- --items "${@:2}"
fi
if [ "${1:-}" = jobs ]; then
  exec "$GODOT" --path . res://scenes/party.tscn -- --jobs "${@:2}"
fi
if [ $# -gt 0 ] && [[ "$1" != --* ]]; then
  if [ -f "battles/$1.json" ]; then
    set -- "--battle=res://battles/$1.json" "${@:2}"
  else
    set -- "--map=res://maps/$1.json" "${@:2}"
  fi
fi
exec "$GODOT" --path . -- "$@"
