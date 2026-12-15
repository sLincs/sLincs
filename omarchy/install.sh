#!/usr/bin/env bash
# Tactics Studio setup for Omarchy (Arch Linux + Hyprland).
# Installs the game-dev toolchain and adds a "Tactics Studio" launcher + shortcut.
# Safe to re-run: it only installs what is missing and never removes packages.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HERE="$REPO_DIR/omarchy"
BIN_DIR="$HOME/.local/bin"
APP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
CONF_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/tactics-studio"
HYPR_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
HYPR_SNIPPET="$HYPR_DIR/tactics-studio.conf"
SOURCE_LINE="source = $HYPR_SNIPPET"

DRY_RUN=0 UPDATE=0 MINIMAL=0 WITH_AUR=1 WITH_ASEPRITE=0 WITH_TEMPLATES=0 KEYBIND=1 UNINSTALL=0
OLLAMA=""
INSTALLED=() SKIPPED=() FAILED=()

usage() {
  cat <<'USAGE'
Usage: omarchy/install.sh [options]

  (no options)             Godot + art, audio, capture tools + AUR art tools,
                           launcher, desktop entries and a Hyprland shortcut
  --minimal                Only the core group (Godot, git tools)
  --update                 Run a full system update (pacman -Syu) first
  --no-aur                 Skip AUR packages
  --with-aseprite          Also build Aseprite from the AUR (slow: compiles for ~15 min)
  --with-export-templates  Download Godot export templates (~1 GB) to build release binaries
  --with-ollama[=BACKEND]  Local LLM runtime for Qwen. BACKEND: auto|cuda|rocm|vulkan|cpu
  --no-keybind             Don't add the Hyprland shortcut
  --uninstall              Remove launcher, desktop entries, shortcut (packages stay)
  --dry-run                Show what would happen; change nothing
  -h, --help               This help
USAGE
}

for arg in "$@"; do
  case "$arg" in
    --minimal) MINIMAL=1 ;;
    --update) UPDATE=1 ;;
    --no-aur) WITH_AUR=0 ;;
    --with-aseprite) WITH_ASEPRITE=1 ;;
    --with-export-templates) WITH_TEMPLATES=1 ;;
    --with-ollama) OLLAMA=auto ;;
    --with-ollama=*) OLLAMA="${arg#*=}" ;;
    --no-keybind) KEYBIND=0 ;;
    --uninstall) UNINSTALL=1 ;;
    --dry-run) DRY_RUN=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; usage >&2; exit 2 ;;
  esac
done

say()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m ok\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m !!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mERR\033[0m %s\n' "$*" >&2; exit 1; }

# run CMD...  (prints instead of running in --dry-run)
run() {
  if [ "$DRY_RUN" = 1 ]; then
    printf '   [dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

have() { command -v "$1" >/dev/null 2>&1; }
installed() { have pacman && pacman -Qq "$1" >/dev/null 2>&1; }

group_packages() { # group_packages NAME -> words from packages.conf
  sed -n "s/^$1:[[:space:]]*//p" "$HERE/packages.conf" | sed 's/#.*//'
}

# --- checks -------------------------------------------------------------------

preflight() {
  [ "$(id -u)" -ne 0 ] || die "Run as your normal user. The script calls sudo when needed."
  if [ ! -f /etc/arch-release ]; then
    [ "$DRY_RUN" = 1 ] || die "This script is for Omarchy / Arch Linux."
    warn "Not Arch Linux; continuing because of --dry-run."
  fi
  if [ -d "$HOME/.local/share/omarchy" ]; then
    ok "Omarchy detected"
  else
    warn "Omarchy not detected. Packages will still install; the Hyprland bits need Hyprland."
  fi
}

# --- packages -----------------------------------------------------------------

pacman_group() { # pacman_group NAME
  local name="$1" p missing=()
  # shellcheck disable=SC2207
  local pkgs=($(group_packages "$name"))
  for p in "${pkgs[@]}"; do installed "$p" || missing+=("$p"); done
  if [ ${#missing[@]} -eq 0 ]; then ok "$name: all ${#pkgs[@]} packages present"; return; fi
  say "$name: installing ${missing[*]}"
  if run sudo pacman -S --needed --noconfirm "${missing[@]}"; then
    INSTALLED+=("${missing[@]}")
    return
  fi
  warn "$name: batch install failed, retrying one package at a time"
  for p in "${missing[@]}"; do
    if run sudo pacman -S --needed --noconfirm "$p"; then INSTALLED+=("$p"); else FAILED+=("$p"); fi
  done
}

aur_packages() { # aur_packages PKG...
  local p
  if ! have yay; then
    warn "yay not found; skipping AUR packages: $*"
    SKIPPED+=("$@")
    return
  fi
  for p in "$@"; do
    if installed "$p"; then ok "$p already installed"; continue; fi
    say "AUR: $p"
    if run yay -S --needed --noconfirm --answerdiff None --answerclean None --removemake "$p"; then
      INSTALLED+=("$p")
    else
      FAILED+=("$p")
    fi
  done
}

install_ollama() {
  local backend="$OLLAMA" pkg gpus
  if [ "$backend" = auto ]; then
    gpus="$(lspci 2>/dev/null | grep -iE 'vga|3d|display' || true)"
    if grep -qi nvidia <<<"$gpus"; then backend=cuda
    elif grep -qiE 'amd|ati|radeon' <<<"$gpus"; then backend=rocm
    elif grep -qi intel <<<"$gpus"; then backend=vulkan
    else backend=cpu
    fi
    say "Ollama backend: $backend (override with --with-ollama=cuda|rocm|vulkan|cpu)"
  fi
  case "$backend" in
    cuda|rocm|vulkan) pkg="ollama-$backend" ;;
    cpu) pkg=ollama ;;
    *) die "Unknown Ollama backend '$backend'" ;;
  esac
  if installed "$pkg"; then ok "$pkg already installed"
  elif run sudo pacman -S --needed --noconfirm "$pkg"; then INSTALLED+=("$pkg")
  else FAILED+=("$pkg"); return
  fi
  run sudo systemctl enable --now ollama.service || warn "Could not start ollama.service"
  ok "Pull a model when ready, e.g.: ollama pull qwen3  (pick the size your GPU fits)"
}

install_export_templates() {
  if ! have godot; then
    if [ "$DRY_RUN" = 1 ]; then warn "godot not installed yet (dry-run): templates step skipped"; return 0; fi
    FAILED+=("export-templates (godot missing)")
    return 0
  fi
  local ver tag dest url tmp
  ver="$(godot --version | grep -oE '^[0-9]+\.[0-9]+(\.[0-9]+)?\.[a-z0-9]+' || true)"
  [ -n "$ver" ] || { FAILED+=("export-templates"); warn "Could not read the Godot version"; return; }
  tag="${ver%.*}-${ver##*.}"
  dest="$HOME/.local/share/godot/export_templates/$ver"
  if [ -f "$dest/version.txt" ]; then ok "Export templates $ver already installed"; return; fi
  url="https://github.com/godotengine/godot/releases/download/$tag/Godot_v${tag}_export_templates.tpz"
  say "Downloading export templates $tag (~1 GB)"
  tmp="$(mktemp -d)"
  if run curl -fL --retry 3 -o "$tmp/templates.tpz" "$url" \
    && run unzip -q "$tmp/templates.tpz" -d "$tmp" \
    && run mkdir -p "$dest" \
    && run cp -r "$tmp/templates/." "$dest/"; then
    INSTALLED+=("export-templates-$ver")
  else
    FAILED+=("export-templates-$ver")
  fi
  rm -rf "$tmp"
}

# --- desktop integration ------------------------------------------------------

install_launcher() {
  say "Launcher, desktop entries and config"
  run mkdir -p "$BIN_DIR" "$APP_DIR" "$CONF_DIR"
  run install -m 755 "$HERE/bin/tactics-studio" "$BIN_DIR/tactics-studio"
  local f
  for f in "$HERE"/applications/*.desktop; do
    if [ "$DRY_RUN" = 1 ]; then
      printf '   [dry-run] install %s -> %s\n' "$(basename "$f")" "$APP_DIR"
    else
      sed "s|@BIN@|$BIN_DIR/tactics-studio|g" "$f" > "$APP_DIR/$(basename "$f")"
    fi
  done
  if [ "$DRY_RUN" = 1 ]; then
    printf '   [dry-run] write %s/config (PROJECT_DIR=%s)\n' "$CONF_DIR" "$REPO_DIR"
  else
    printf '# Written by omarchy/install.sh\nPROJECT_DIR=%q\n' "$REPO_DIR" > "$CONF_DIR/config"
  fi
  if have update-desktop-database; then run update-desktop-database -q "$APP_DIR" || true; fi
  case ":$PATH:" in *":$BIN_DIR:"*) ;; *) warn "$BIN_DIR is not on PATH; the app launcher still works" ;; esac
}

# Prints the first "MODS, KEY" not already bound in the running Hyprland.
free_binding() {
  local binds candidate mods key mask
  binds="$(hyprctl binds -j 2>/dev/null)" || return 1
  for candidate in "SUPER CTRL:G:68" "SUPER ALT:T:72" "SUPER CTRL ALT:G:76" "SUPER CTRL:F9:68"; do
    IFS=: read -r mods key mask <<<"$candidate"
    if ! jq -e --arg k "$key" --argjson m "$mask" \
      'any(.[]; (.key | ascii_upcase) == $k and .modmask == $m)' <<<"$binds" >/dev/null; then
      printf '%s, %s\n' "$mods" "$key"
      return 0
    fi
  done
  return 1
}

install_keybind() {
  [ "$KEYBIND" = 1 ] || { SKIPPED+=("keybind"); return; }
  if ! have hyprctl || [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || ! have jq; then
    warn "Not inside a Hyprland session (or jq missing): shortcut skipped. Re-run from Hyprland to add it."
    SKIPPED+=("keybind")
    return
  fi
  local conf="$HYPR_DIR/hyprland.conf" combo
  [ -f "$conf" ] || { warn "$conf not found; shortcut skipped"; SKIPPED+=("keybind"); return; }
  if ! combo="$(free_binding)"; then
    warn "All candidate shortcuts are taken; use the app launcher (Super+Space → Tactics Studio)."
    SKIPPED+=("keybind")
    return
  fi
  say "Hyprland shortcut: $combo → Tactics Studio"
  if [ "$DRY_RUN" = 1 ]; then
    printf '   [dry-run] write %s and add "%s" to %s\n' "$HYPR_SNIPPET" "$SOURCE_LINE" "$conf"
    return
  fi
  printf '# Added by Tactics Studio (omarchy/install.sh). Remove with: omarchy/install.sh --uninstall\nbindd = %s, Tactics Studio, exec, %s\n' \
    "$combo" "$BIN_DIR/tactics-studio" > "$HYPR_SNIPPET"
  if ! grep -qxF "$SOURCE_LINE" "$conf"; then
    cp "$conf" "$conf.bak-tactics-$(date +%Y%m%d%H%M%S)"
    printf '\n%s\n' "$SOURCE_LINE" >> "$conf"
  fi
  hyprctl reload >/dev/null 2>&1 || true
  INSTALLED+=("keybind ($combo)")
}

setup_git_lfs() {
  if ! git lfs version >/dev/null 2>&1; then
    [ "$DRY_RUN" = 1 ] || warn "git-lfs is not installed; LFS setup skipped"
    return 0
  fi
  if [ -n "$(git config --global --get filter.lfs.process 2>/dev/null)" ]; then
    ok "Git LFS already set up"
  else
    run git lfs install --skip-repo >/dev/null
    ok "Git LFS enabled for your user"
  fi
}

uninstall() {
  say "Removing Tactics Studio launcher, desktop entries and shortcut (packages stay installed)"
  run rm -f "$BIN_DIR/tactics-studio" "$APP_DIR/tactics-studio.desktop" "$APP_DIR/tactics-studio-art.desktop" "$HYPR_SNIPPET"
  run rm -rf "$CONF_DIR"
  local conf="$HYPR_DIR/hyprland.conf"
  if [ -f "$conf" ] && grep -qxF "$SOURCE_LINE" "$conf"; then
    run cp "$conf" "$conf.bak-tactics-$(date +%Y%m%d%H%M%S)"
    if [ "$DRY_RUN" = 1 ]; then
      printf '   [dry-run] remove "%s" from %s\n' "$SOURCE_LINE" "$conf"
    else
      grep -vxF "$SOURCE_LINE" "$conf" > "$conf.tmp" && mv "$conf.tmp" "$conf"
    fi
    if have hyprctl; then hyprctl reload >/dev/null 2>&1 || true; fi
  fi
  ok "Done"
}

summary() {
  echo
  say "Summary"
  local verb="installed"
  [ "$DRY_RUN" = 1 ] && verb="would install"
  [ ${#INSTALLED[@]} -gt 0 ] && echo "  $verb: ${INSTALLED[*]}"
  [ ${#SKIPPED[@]} -gt 0 ] && echo "  skipped:   ${SKIPPED[*]}"
  if [ ${#FAILED[@]} -gt 0 ]; then
    echo "  FAILED:    ${FAILED[*]}"
    echo "  Tip: 'Failed retrieving file' usually means old package lists. Run with --update."
    return 1
  fi
  echo
  echo "  Open the studio:  Super+Space → Tactics Studio   (or run: tactics-studio)"
  echo "  Run the checks:   $REPO_DIR/scripts/test.sh"
}

main() {
  if [ "$UNINSTALL" = 1 ]; then uninstall; exit 0; fi
  preflight
  if [ "$UPDATE" = 1 ]; then say "Full system update"; run sudo pacman -Syu --noconfirm; fi
  pacman_group core
  if [ "$MINIMAL" = 0 ]; then
    pacman_group art
    pacman_group audio
    pacman_group capture
    if [ "$WITH_AUR" = 1 ]; then
      # shellcheck disable=SC2046
      aur_packages $(group_packages aur-art)
      [ "$WITH_ASEPRITE" = 1 ] && aur_packages aseprite
    else
      SKIPPED+=("AUR packages")
    fi
  fi
  [ -n "$OLLAMA" ] && install_ollama
  [ "$WITH_TEMPLATES" = 1 ] && install_export_templates
  setup_git_lfs
  install_launcher
  install_keybind
  summary
}

main
