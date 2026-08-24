#!/usr/bin/env bash
# Installs the opencode <-> agent-tracker integration:
#   tracker-notify.ts -> ~/.config/opencode/plugins/
#   notify.py         -> ~/.config/codex/notify.py
#   OP_TRACKER_NOTIFY=1 -> ~/.zshrc
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

mkdir -p "$HOME/.config/opencode/plugins"
cp "$ROOT/plugins/tracker-notify.ts" "$HOME/.config/opencode/plugins/tracker-notify.ts"

mkdir -p "$HOME/.config/codex"
cp "$ROOT/notify.py" "$HOME/.config/codex/notify.py"
chmod +x "$HOME/.config/codex/notify.py"

if ! grep -qs 'OP_TRACKER_NOTIFY=1' "$HOME/.zshrc" 2>/dev/null; then
  printf '\nexport OP_TRACKER_NOTIFY=1\n' >> "$HOME/.zshrc"
  echo "added OP_TRACKER_NOTIFY=1 to ~/.zshrc"
fi

if ! command -v terminal-notifier >/dev/null 2>&1; then
  echo "warning: terminal-notifier not found. Run: brew install terminal-notifier"
fi

echo "opencode integration installed."
echo "Restart opencode (plugins load at startup) for it to take effect."
