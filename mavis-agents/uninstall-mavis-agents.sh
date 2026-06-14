#!/usr/bin/env bash
# uninstall-mavis-agents.sh — remove the 6 global agents installed by init-mavis-agents.sh
# Destructive: deletes agent dirs under ~/.mavis/agents/. Memory is preserved in dotfiles
# (re-run init to bring back).
set -euo pipefail

ROLES=(
  frontend-expert
  backend-expert
  qa-expert
  architect-expert
  security-expert
  devops-expert
)

for role in "${ROLES[@]}"; do
  if [ -d "$HOME/.mavis/agents/$role" ]; then
    mavis agent delete "$role" 2>/dev/null \
      || mv "$HOME/.mavis/agents/$role" "$HOME/.mavis/.trash/$role-$(date +%Y%m%dT%H%M%S)"
    echo "removed $role"
  else
    echo "skipped $role (not installed)"
  fi
done
