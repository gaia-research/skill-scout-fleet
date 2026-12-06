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
  if [ ! -t 0 ]; then
    warn "Multiple skills directories found and stdin is not a terminal, so there is no way to ask where to install."
    for c in "${CANDIDATES[@]}"; do say "  - ${c}"; done
    warn "Re-run from an interactive shell to choose, or remove the directories you do not want. No changes made."
    exit 1
  fi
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
  if [ ! -t 0 ]; then
    warn "stdin is not a terminal, so the overwrite cannot be confirmed. No changes made."
    exit 1
  fi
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

# ---------------------------------------------------------------------------
# Onboarding — interactive scout configuration
# ---------------------------------------------------------------------------

# Determine where to write the config based on the skills dir that was chosen
case "$TARGET_DIR" in
  */.pi/*)       CONFIG_DIR="$HOME/.pi"       ;;
  */.claude/*)   CONFIG_DIR="$HOME/.claude"   ;;
  */.codex/*)    CONFIG_DIR="$HOME/.codex"    ;;
  */.hermes/*)   CONFIG_DIR="${HERMES_ROOT}"  ;;
  *)             CONFIG_DIR="."               ;;
esac
# SKILL.md reads the repo-root dotfile .scout-fleet.json first (and .gitignore ignores it);
# the per-harness home dirs use the plain name scout-fleet.json.
if [ "$CONFIG_DIR" = "." ]; then
  CONFIG_FILE="./.scout-fleet.json"
else
  CONFIG_FILE="${CONFIG_DIR}/scout-fleet.json"
fi

# Skip onboarding in non-interactive mode (piped install, CI, etc.)
if [ ! -t 0 ]; then
  info "Non-interactive mode detected. Writing default config."
  SCOUT_MODEL="auto"
  SCOUT_MODE="pareto"
else
  say ""
  say "${BOLD}Scout Fleet Configuration${RESET}  ${DIM}(by Gaia Research)${RESET}"
  say ""

  # --- Scout model ---
  say "${BOLD}1. Preferred scout model${RESET}"
  say ""
  say "  ${BOLD}1)${RESET} auto    ${DIM}(use active harness fast/cheap subagent tier) [default]${RESET}"
  say "  ${BOLD}2)${RESET} custom  ${DIM}(enter your preferred lightweight model ID)${RESET}"
  say ""
  printf "  Select option [1]: "
  read -r model_choice
  model_choice="${model_choice:-1}"

  case "$model_choice" in
    1) SCOUT_MODEL="auto" ;;
    2)
      printf "  Enter model identifier: "
      read -r raw_model
      SCOUT_MODEL="$(printf '%s' "$raw_model" | tr -cd 'a-zA-Z0-9._/:-')"
      if [ -z "$SCOUT_MODEL" ]; then
        warn "No valid model name entered. Defaulting to auto."
        SCOUT_MODEL="auto"
      fi
      ;;
    *) SCOUT_MODEL="auto" ;;
  esac

  say ""

  # --- Fleet size ---
  say "${BOLD}2. Default fleet size${RESET}"
  say ""
  say "  ${BOLD}1)${RESET} quick    ${DIM}(2x scouts -- small repos, fast checks)${RESET}"
  say "  ${BOLD}2)${RESET} pareto   ${DIM}(4x scouts -- 100% recall, best cost/quality) [default]${RESET}"
  say "  ${BOLD}3)${RESET} funnel   ${DIM}(4x+1 verifier -- peak precision, high-stakes edits)${RESET}"
  say ""
  printf "  Select mode [2]: "
  read -r mode_choice
  mode_choice="${mode_choice:-2}"

  case "$mode_choice" in
    1) SCOUT_MODE="quick"  ;;
    2) SCOUT_MODE="pareto" ;;
    3) SCOUT_MODE="funnel" ;;
    *) SCOUT_MODE="pareto" ;;
  esac
fi

# Write config
mkdir -p "$(dirname "$CONFIG_FILE")"
cat > "$CONFIG_FILE" <<EOF
{
  "model": "${SCOUT_MODEL}",
  "mode": "${SCOUT_MODE}",
  "topM": 3,
  "rrfK": 60,
  "timeoutMs": 30000,
  "fallbackToSequential": true
}
EOF

ok "Config written to ${BOLD}${CONFIG_FILE}${RESET}"
say "  ${DIM}model: ${SCOUT_MODEL}, mode: ${SCOUT_MODE}${RESET}"

say ""
say "${BOLD}${GREEN}scout-fleet is ready.${RESET}"
say ""
say "  ${DIM}# Invoke in any agent conversation:${RESET}"
say "  ${BOLD}/scout-fleet${RESET}                    ${DIM}# scout the current repo${RESET}"
say ""
say "  ${DIM}# Reconfigure anytime (install.sh is not copied into the skill dir; re-run the installer):${RESET}"
say "  ${BOLD}bash <(curl -sL ${RAW}/install.sh)${RESET}"
say ""
say "  ${DIM}# Or edit directly:${RESET}"
say "  ${BOLD}${CONFIG_FILE}${RESET}"
say ""
say "  ${DIM}# Research:${RESET}"
say "  ${BOLD}https://research.gaiaskilltree.com/research/parallel-scouting${RESET}"
say ""
