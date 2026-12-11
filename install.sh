#!/usr/bin/env bash
set -euo pipefail

TARGET="${1:-both}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_ROOT="$SCRIPT_DIR/skills"
SKILLS=(
  "roblox-stylized-pbr-art"
  "roblox-weapons-and-items"
  "roblox-combat-animation"
  "roblox-stylized-modeling"
)

copy_skills() {
  local dest_root="$1"
  local label="$2"
  mkdir -p "$dest_root"
  for s in "${SKILLS[@]}"; do
    rm -rf "$dest_root/$s"
    cp -R "$SRC_ROOT/$s" "$dest_root/$s"
    echo "  [OK] $label -> $dest_root/$s"
  done
}

echo "Installing Roblox Studio Pro Skills ($TARGET)..."
if [[ "$TARGET" == "both" || "$TARGET" == "claude" ]]; then
  copy_skills "$HOME/.claude/skills" "Claude Code"
fi
if [[ "$TARGET" == "both" || "$TARGET" == "antigravity" ]]; then
  copy_skills "$HOME/.gemini/config/skills" "Antigravity"
fi
echo "Done! Start a new session in Claude Code / Antigravity to load all 4 skills."
