#!/usr/bin/env bash
# init-mavis-agents.sh
# ----------------------------------------------------------------
# Install the 6 global Mavis agents (frontend/backend/qa/architect/security/devops-expert)
# onto a fresh machine. Idempotent — safe to re-run.
#
# Source of truth: $HOME/dotfiles/mavis-agents/agents/<role>/
#   ├── agent.md          # system prompt
#   ├── config.yaml       # model config (if any)
#   ├── description.txt   # one-line description (≤100 chars) for `mavis agent update`
#   └── memory/           # cross-machine agent memory (committed, not gitignored)
#
# Usage:
#   ./init-mavis-agents.sh                   # install everything
#   ./init-mavis-agents.sh frontend-expert   # install one role
#   ./init-mavis-agents.sh --skip-memory     # don't sync memory/ this time
#   MAVIS_AGENTS_REMOTE=https://raw.githubusercontent.com/<you>/dotfiles/main/mavis-agents/agents \
#     ./init-mavis-agents.sh                  # pull from remote (post-GitHub)
# ----------------------------------------------------------------
set -euo pipefail

# ---------- config ----------
ROLES=(
  frontend-expert
  backend-expert
  qa-expert
  architect-expert
  security-expert
  devops-expert
)

DOTFILES_DIR="${DOTFILES_DIR:-$HOME/dotfiles/mavis-agents}"
AGENTS_DIR="$HOME/.mavis/agents"
SKIP_MEMORY=0
ONLY_ROLE=""

# ---------- arg parse ----------
for arg in "$@"; do
  case "$arg" in
    --skip-memory) SKIP_MEMORY=1 ;;
    --help|-h)
      sed -n '3,25p' "$0"
      exit 0
      ;;
    -*) echo "Unknown flag: $arg" >&2; exit 1 ;;
    *)  ONLY_ROLE="$arg" ;;
  esac
done

# ---------- helpers ----------
color() { printf "\033[%sm%s\033[0m" "$1" "$2"; }
ok()    { printf "  %s %s\n" "$(color '32' '✓')" "$1"; }
warn()  { printf "  %s %s\n" "$(color '33' '!')" "$1"; }
fail()  { printf "  %s %s\n" "$(color '31' '✗')" "$1"; }
hdr()   { printf "\n%s %s\n" "$(color '36' '==')" "$1"; }

# Resolve source dir for a given role: prefer local dotfiles, else remote.
#   $1 = role name
#   echoes absolute path to the role's source dir
resolve_source() {
  local role="$1"
  local local_path="$DOTFILES_DIR/agents/$role"
  if [ -d "$local_path" ] && [ -f "$local_path/agent.md" ]; then
    echo "$local_path"; return 0
  fi
  if [ -n "${MAVIS_AGENTS_REMOTE:-}" ]; then
    echo "$MAVIS_AGENTS_REMOTE/$role"; return 0
  fi
  return 1
}

# Pull one file from remote URL or local path; $1=url-or-path $2=dest-path
fetch_file() {
  local src="$1" dst="$2"
  if [[ "$src" == http* ]]; then
    if command -v curl >/dev/null 2>&1; then
      curl -fsSL "$src" -o "$dst" || return 1
    elif command -v wget >/dev/null 2>&1; then
      wget -qO "$dst" "$src" || return 1
    else
      fail "Need curl or wget to fetch from remote"
      return 1
    fi
  else
    cp "$src" "$dst" || return 1
  fi
}

# ---------- preflight ----------
hdr "Preflight"
if ! command -v mavis >/dev/null 2>&1; then
  fail "mavis CLI not found. Install MiniMax Code first: https://minimaxi.com/code"
  exit 1
fi
ok "mavis CLI: $(command -v mavis)"

# Check daemon is reachable (with a short retry — it may be starting up)
for i in 1 2 3; do
  if mavis agent list --limit 1 >/dev/null 2>&1; then break; fi
  warn "Waiting for mavis daemon (try $i/3)..."
  sleep 2
done
mavis agent list --limit 1 >/dev/null 2>&1 || { fail "mavis daemon unreachable. Is MiniMax Code running?"; exit 1; }
ok "mavis daemon is up"

if [ -n "$ONLY_ROLE" ]; then
  ROLES=("$ONLY_ROLE")
fi

# ---------- main loop ----------
hdr "Installing agents"
mkdir -p "$AGENTS_DIR"

for role in "${ROLES[@]}"; do
  src_dir="$(resolve_source "$role" 2>/dev/null || true)"
  if [ -z "$src_dir" ]; then
    fail "$role: source not found (looked in $DOTFILES_DIR/agents/$role and \$MAVIS_AGENTS_REMOTE)"
    continue
  fi

  target="$AGENTS_DIR/$role"
  display_name="${role%-expert}"
  display_name="$(tr '[:lower:]' '[:upper:]' <<< "${display_name:0:1}")${display_name:1}"

  # 1. Create the agent if it doesn't exist (or recreate if directory missing)
  if [ ! -d "$target" ]; then
    mavis agent new "$role" \
      --display-name "$display_name" \
      --description "placeholder" >/dev/null 2>&1
  fi

  # 2. Copy agent.md → system prompt
  if fetch_file "$src_dir/agent.md" "$target/agent.md"; then
    ok "$role: agent.md installed"
  else
    fail "$role: failed to fetch agent.md from $src_dir"
    continue
  fi

  # 3. Copy config.yaml (if present in source)
  if [ -f "$src_dir/config.yaml" ] && [ -s "$src_dir/config.yaml" ]; then
    fetch_file "$src_dir/config.yaml" "$target/config.yaml" >/dev/null 2>&1 || true
  fi

  # 4. Set description via mavis agent update (must be ≤100 chars)
  if [ -f "$src_dir/description.txt" ]; then
    desc="$(cat "$src_dir/description.txt")"
    if [ -n "$desc" ]; then
      if mavis agent update "$role" --description "$desc" >/dev/null 2>&1; then
        ok "$role: description set (\"$desc\")"
      else
        warn "$role: description update failed (likely >100 chars). Edit manually: mavis agent update $role --description '...'"
      fi
    fi
  fi

  # 5. Sync memory (overwrite local)
  if [ "$SKIP_MEMORY" -eq 0 ] && [ -d "$src_dir/memory" ]; then
    mkdir -p "$target/memory"
    # Copy contents, but don't blow away the .gitkeep if it exists
    shopt -s nullglob
    for f in "$src_dir/memory/"*.md; do
      cp "$f" "$target/memory/"
    done
    ok "$role: memory synced"
  fi
done

# ---------- verify ----------
hdr "Verification"
mavis agent list --human 2>&1 | grep -E "$(IFS='|'; echo "${ROLES[*]}")" || warn "Some roles didn't show up — run: mavis agent list"

hdr "Done"
echo "Try:  ask Mavis to 'let frontend-expert add a login page' to test routing."
echo "Customize: edit $DOTFILES_DIR/agents/<role>/agent.md, then re-run this script."
