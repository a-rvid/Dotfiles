#!/usr/bin/env bash
set -euo pipefail

apply_mode() {
  local mode
  mode="$(noctalia msg theme-mode-get 2>/dev/null | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')"

  case "$mode" in
    light)
      pkill -USR2 -x foot 2>/dev/null || true
      ;;
    dark|*)
      pkill -USR1 -x foot 2>/dev/null || true
      ;;
  esac
}

if [[ "${1:-}" == "--once" ]]; then
  apply_mode
  exit 0
fi

last_mode=""
while true; do
  current_mode="$(noctalia msg theme-mode-get 2>/dev/null | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')"
  if [[ -n "$current_mode" && "$current_mode" != "$last_mode" ]]; then
    apply_mode
    last_mode="$current_mode"
  fi
  sleep 2
done
