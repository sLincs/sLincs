#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR
# Rewrites data/*.json, maps/*.json, battles/*.json and dev/*.json in the canonical format the editor tools use.
# Run after hand-editing JSON; tests fail on unformatted files.
set -euo pipefail
# shellcheck source=godot-env.sh
. "$(dirname "$0")/godot-env.sh"
"$GODOT" --headless --no-header -s res://cli/format_data.gd
