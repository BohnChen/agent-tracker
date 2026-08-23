#!/usr/bin/env bash
# TPM sources this file as an executable after installing the plugin.
# It bootstraps the canonical install at ~/.config/agent-tracker.
exec "$(dirname "$0")/scripts/ensure_installed.sh"
