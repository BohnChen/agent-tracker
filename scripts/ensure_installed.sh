#!/usr/bin/env bash
# Bootstrap agent-tracker from the TPM-managed clone into the canonical
# location ~/.config/agent-tracker. Idempotent: exits 0 if already installed.
set -euo pipefail

TARGET="$HOME/.config/agent-tracker"
SRC="${AGENT_TRACKER_SRC:-$HOME/.config/tmux/plugins/agent-tracker}"

if [ -x "$TARGET/bin/agent" ]; then
  exit 0
fi

if [ ! -f "$SRC/install.sh" ]; then
  echo "agent-tracker: source not found at $SRC (install TPM plugins first)" >&2
  exit 1
fi

echo "agent-tracker: installing to $TARGET ..."
rm -rf "$TARGET"
mkdir -p "$HOME/.config"
cp -R "$SRC" "$TARGET"
rm -rf "$TARGET/.git"

if ! command -v go >/dev/null 2>&1; then
  echo "agent-tracker: Go toolchain not found; build skipped." >&2
  echo "  Install Go, then run: $TARGET/install.sh" >&2
  exit 1
fi

(cd "$TARGET" && ./install.sh)

if command -v brew >/dev/null 2>&1; then
  (cd "$TARGET" && ./scripts/install_brew_service.sh) || \
    echo "agent-tracker: brew service install failed; run: $TARGET/scripts/install_brew_service.sh" >&2
fi

echo "agent-tracker: installed."
