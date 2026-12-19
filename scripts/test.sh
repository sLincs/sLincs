#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR
# All checks, headless: import, unit + tool tests, then an AI-vs-AI battle on every map
# and every scripted battle.
#   scripts/test.sh                 everything
#   scripts/test.sh --only=combat   just tests whose file:name contains "combat"
set -uo pipefail
# shellcheck source=godot-env.sh
. "$(dirname "$0")/godot-env.sh"

# Import refreshes the class cache (needed after adding class_name scripts or on a fresh clone).
if ! "$GODOT" --headless --import > /tmp/tactics-import.log 2>&1; then
  echo "Import failed:"; tail -30 /tmp/tactics-import.log; exit 1
fi
if grep -E "SCRIPT ERROR|Parse Error" /tmp/tactics-import.log; then
  echo "Script errors during import (see above)"; exit 1
fi

status=0
"$GODOT" --headless --no-header -s res://tests/run_tests.gd -- "$@" || status=1

if [ $# -eq 0 ]; then
  for file in maps/*.json battles/*.json; do
    kind="${file%%/*}"; kind="${kind%s}"
    out="$("$GODOT" --headless --no-header --fixed-fps 60 --quit-after 40000 res://scenes/battle.tscn -- --autoplay "--$kind=res://$file" 2>&1)"
    if grep -q "BATTLE OVER" <<<"$out" && ! grep -qE "SCRIPT ERROR|^ERROR" <<<"$out"; then
      echo "ok   battle $file: $(grep -o 'BATTLE OVER.*' <<<"$out" | sed 's/BATTLE OVER: //')"
    else
      echo "FAIL battle $file"; tail -30 <<<"$out"; status=1
    fi
  done
fi
exit $status
