#!/bin/bash
# ---------------------------------------------------------
# RecruiterClaw Public Bootstrap
#
# This is safe to host publicly. It contains no product code and no secrets.
# It downloads the install helper scripts, creates a per-client read-only
# GitHub deploy key, clones the private RecruiterClaw repo via SSH, then
# hands off to rc-install.sh.
# ---------------------------------------------------------

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

RC_DIR="$HOME/recruiterclaw"
BOOT_DIR="$HOME/.recruiterclaw-installer"
REPO_SSH="git@github.com-recruiterclaw:FlowstateSearch/RecruiterClaw.git"
RC_BRANCH="${RC_BRANCH:-main}"
INSTALLER_BASE_URL="${INSTALLER_BASE_URL:-https://raw.githubusercontent.com/FlowstateSearch/recruiterclaw-installer/main}"

run_with_tail() {
  local tmp status
  tmp="$(mktemp)"
  if "$@" >"$tmp" 2>&1; then
    tail -3 "$tmp" || true
    rm -f "$tmp"
    return 0
  else
    status=$?
    tail -20 "$tmp" || true
    rm -f "$tmp"
    return "$status"
  fi
}

have_brew() {
  command -v brew >/dev/null 2>&1 || [ -x /opt/homebrew/bin/brew ] || [ -x /usr/local/bin/brew ]
}

load_brew() {
  if command -v brew >/dev/null 2>&1; then return 0; fi
  if [ -x /opt/homebrew/bin/brew ]; then eval "$(/opt/homebrew/bin/brew shellenv)"; return 0; fi
  if [ -x /usr/local/bin/brew ]; then eval "$(/usr/local/bin/brew shellenv)"; return 0; fi
  return 1
}

echo ""
echo "================================================"
echo -e "  ${CYAN}RecruiterClaw Bootstrap${NC}"
echo "================================================"
echo ""
echo "  This prepares GitHub access and starts the install."
echo "  No secrets are stored in files."
echo ""
echo -e "  ${YELLOW}Press Enter to begin...${NC}"
read -r

if ! have_brew; then
  echo -e "${YELLOW}  Installing Homebrew...${NC}"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  if ! grep -q '/opt/homebrew/bin/brew shellenv' "$HOME/.zprofile" 2>/dev/null; then
    echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "$HOME/.zprofile"
  fi
fi
load_brew

echo -e "${GREEN}  Homebrew: $(brew --version | head -1)${NC}"

if ! command -v git >/dev/null 2>&1; then
  echo -e "${YELLOW}  Installing git...${NC}"
  brew install git
fi

# Ensure Node is present BEFORE any npm install -g attempts.
# Some Macs ship with Node from the official nodejs.org .pkg installer,
# which puts /usr/local/lib/node_modules under root ownership. That breaks
# `npm install -g` with EACCES later in rc-install.sh. We catch both cases:
#   1. No Node at all -> brew install (user-owned prefix).
#   2. Node exists but npm prefix is root-owned -> redirect npm to ~/.npm-global.
if ! command -v node >/dev/null 2>&1; then
  echo -e "${YELLOW}  Installing Node.js (via Homebrew, user-owned)...${NC}"
  brew install node
fi

NPM_PREFIX="$(npm config get prefix 2>/dev/null || echo /usr/local)"
NPM_MOD_DIR="$NPM_PREFIX/lib/node_modules"
if [ -d "$NPM_MOD_DIR" ] && [ ! -w "$NPM_MOD_DIR" ]; then
  echo -e "${YELLOW}  npm global prefix is not writable ($NPM_MOD_DIR).${NC}"
  echo -e "${YELLOW}  Redirecting npm to user-owned ~/.npm-global to avoid sudo + EACCES.${NC}"
  mkdir -p "$HOME/.npm-global"
  npm config set prefix "$HOME/.npm-global" >/dev/null
  if [ -f "$HOME/.zprofile" ]; then
    grep -q 'HOME/.npm-global/bin' "$HOME/.zprofile" 2>/dev/null || \
      echo 'export PATH="$HOME/.npm-global/bin:$PATH"' >> "$HOME/.zprofile"
  else
    echo 'export PATH="$HOME/.npm-global/bin:$PATH"' > "$HOME/.zprofile"
  fi
  export PATH="$HOME/.npm-global/bin:$PATH"
  echo -e "${GREEN}  npm prefix set to $HOME/.npm-global (added to PATH).${NC}"
fi

mkdir -p "$BOOT_DIR"

echo ""
echo "  Downloading installer helper scripts..."
for file in rc-github-access.sh; do
  curl -fsSL "$INSTALLER_BASE_URL/$file" -o "$BOOT_DIR/$file"
  chmod +x "$BOOT_DIR/$file"
done
echo -e "${GREEN}  Installer helpers ready at $BOOT_DIR${NC}"

bash "$BOOT_DIR/rc-github-access.sh"

if [ ! -d "$RC_DIR/.git" ]; then
  if [ -d "$RC_DIR" ] && [ -n "$(ls -A "$RC_DIR" 2>/dev/null)" ]; then
    echo -e "${RED}  $RC_DIR exists and is non-empty but is not a git checkout.${NC}"
    echo -e "${RED}  Rename it, then re-run bootstrap.${NC}"
    exit 1
  fi
  echo ""
  echo "  Cloning RecruiterClaw private repo via deploy-key SSH..."
  run_with_tail git clone --quiet --depth 50 --branch "$RC_BRANCH" "$REPO_SSH" "$RC_DIR"
  echo -e "${GREEN}  Cloned to $RC_DIR${NC}"
else
  echo -e "${GREEN}  $RC_DIR already exists. Switching origin to deploy-key SSH.${NC}"
  git -C "$RC_DIR" remote set-url origin "$REPO_SSH"
fi

# Use the repo's current installer after clone, not the downloaded helper copy.
cd "$RC_DIR"
exec bash rc-install.sh
