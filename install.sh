#!/usr/bin/env bash
#
# install.sh — one-liner installer for the scout-fleet agent skill.
#
# Usage:
#   bash <(curl -sL https://raw.githubusercontent.com/gaia-research/skill-scout-fleet/main/install.sh)
#
# Auto-detects the agent skills directory and drops scout-fleet/ inside it.
# Pure SKILL.md — no runtime dependencies beyond the agent harness itself.

set -euo pipefail

REPO="gaia-research/skill-scout-fleet"
RAW="https://raw.githubusercontent.com/${REPO}/main"
SKILL_NAME="scout-fleet"
FILES=(
  SKILL.md
)

if [ -t 1 ]; then
  BOLD=$'\033[1m'; DIM=$'\033[2m'; GREEN=$'\033[32m'; YELLOW=$'\033[33m'
  BLUE=$'\033[34m'; RESET=$'\033[0m'
else
  BOLD=''; DIM=''; GREEN=''; YELLOW=''; BLUE=''; RESET=''
fi

say()  { printf '%s\n' "$*"; }
info() { printf '%s->%s %s\n' "$BLUE"   "$RESET" "$*"; }
ok()   { printf '%s[ok]%s %s\n' "$GREEN"  "$RESET" "$*"; }
warn() { printf '%s[!]%s %s\n' "$YELLOW" "$RESET" "$*"; }

# ---------------------------------------------------------------------------
# Locate a skills directory (in preference order)
# ---------------------------------------------------------------------------
CANDIDATES=()
HERMES_ROOT="${HERMES_HOME:-$HOME/.hermes}"
[ -d "$HOME/.pi/agent/skills" ]   && CANDIDATES+=("$HOME/.pi/agent/skills")
[ -d "$HOME/.claude/skills" ]     && CANDIDATES+=("$HOME/.claude/skills")
[ -d "$HOME/.codex/skills" ]      && CANDIDATES+=("$HOME/.codex/skills")
{ [ -d "$HERMES_ROOT/skills" ] || [ -f "$HERMES_ROOT/state.db" ]; } && CANDIDATES+=("$HERMES_ROOT/skills")
[ -d "$HOME/.agents/skills" ]     && CANDIDATES+=("$HOME/.agents/skills")
[ -d ".agents/skills" ]           && CANDIDATES+=(".agents/skills")
[ -d ".claude/skills" ]           && CANDIDATES+=(".claude/skills")

TARGET_DIR=""
if [ "${#CANDIDATES[@]}" -eq 0 ]; then
  info "No skills directory found. Creating ${BOLD}.agents/skills${RESET} in current dir."
  mkdir -p ".agents/skills"
  TARGET_DIR=".agents/skills"
elif [ "${#CANDIDATES[@]}" -eq 1 ]; then
  TARGET_DIR="${CANDIDATES[0]}"
  info "Detected skills directory: ${BOLD}${TARGET_DIR}${RESET}"
else
  say ""
  say "${BOLD}Multiple skills directories found. Where should ${SKILL_NAME} go?${RESET}"
  i=1
  for c in "${CANDIDATES[@]}"; do
    printf "  ${BOLD}%d)${RESET} %s\n" "$i" "$c"
    i=$((i + 1))
  done
  say ""
  printf "Select [1-${#CANDIDATES[@]}]: "
  read -r choice
  if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt "${#CANDIDATES[@]}" ]; then
    warn "Invalid selection. Aborting."
    exit 1
  fi
  TARGET_DIR="${CANDIDATES[$((choice - 1))]}"
fi

INSTALL_DIR="${TARGET_DIR}/${SKILL_NAME}"

if [ -d "$INSTALL_DIR" ]; then
  warn "${BOLD}${INSTALL_DIR}${RESET} already exists."
  printf "Overwrite? [y/N]: "
  read -r reply
  case "$reply" in
    y|Y|yes|YES) rm -rf "$INSTALL_DIR" ;;
    *) info "Aborted. No changes made."; exit 0 ;;
  esac
fi

mkdir -p "$INSTALL_DIR"

# ---------------------------------------------------------------------------
# Fetch files
# ---------------------------------------------------------------------------
for f in "${FILES[@]}"; do
  info "Fetching ${f}..."
  curl -fsSL "${RAW}/${f}" -o "${INSTALL_DIR}/${f}"
done

# ---------------------------------------------------------------------------
# Validate
# ---------------------------------------------------------------------------
if ! grep -q '^name: scout-fleet$' "${INSTALL_DIR}/SKILL.md"; then
  warn "Downloaded SKILL.md does not contain expected frontmatter. Install may be corrupt."
  exit 1
fi

ok "Installed to ${BOLD}${INSTALL_DIR}${RESET}"

say ""
say "${BOLD}${GREEN}scout-fleet is ready.${RESET}"
say ""
say "  ${DIM}# Invoke in any agent conversation:${RESET}"
say "  ${BOLD}/scout-fleet${RESET}                    ${DIM}# scout the current repo${RESET}"
say ""
say "  ${DIM}# Or via npx skills:${RESET}"
say "  ${BOLD}npx skills add gaia-research/skill-scout-fleet${RESET}"
say ""
say "  ${DIM}# Research:${RESET}"
say "  ${BOLD}https://research.gaiaskilltree.com/research/parallel-scouting${RESET}"
say ""
