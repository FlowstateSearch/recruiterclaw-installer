#!/bin/bash
# ---------------------------------------------------------
# RecruiterClaw GitHub Access Prep
#
# Run this on the client Mac before cloning RecruiterClaw.
# It creates a per-client read-only SSH deploy key and configures
# a host alias so auto-update can pull without a personal access token.
# ---------------------------------------------------------

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

SSH_DIR="$HOME/.ssh"
KEY_PATH="$SSH_DIR/recruiterclaw_deploy_key"
PUB_PATH="$KEY_PATH.pub"
SSH_CONFIG="$SSH_DIR/config"
HOST_ALIAS="github.com-recruiterclaw"
REPO_SSH="git@github.com-recruiterclaw:FlowstateSearch/RecruiterClaw.git"
DEPLOY_KEYS_URL="https://github.com/FlowstateSearch/RecruiterClaw/settings/keys"

echo ""
echo "================================================"
echo -e "  ${CYAN}RecruiterClaw GitHub Access Prep${NC}"
echo "================================================"
echo ""
echo "  This creates a read-only deploy key for this Mac."
echo "  The key is repo-specific and does not expire like a PAT."
echo ""

mkdir -p "$SSH_DIR"
chmod 700 "$SSH_DIR"

if [ ! -f "$KEY_PATH" ]; then
  COMMENT="recruiterclaw-${USER}@$(hostname -s 2>/dev/null || hostname)-$(date +%Y%m%d)"
  ssh-keygen -t ed25519 -f "$KEY_PATH" -C "$COMMENT" -N "" >/dev/null
  chmod 600 "$KEY_PATH"
  chmod 644 "$PUB_PATH"
  echo -e "${GREEN}  Created SSH key: $KEY_PATH${NC}"
else
  echo -e "${GREEN}  SSH key already exists: $KEY_PATH${NC}"
fi

touch "$SSH_CONFIG"
chmod 600 "$SSH_CONFIG"

if ! grep -q "^Host $HOST_ALIAS$" "$SSH_CONFIG" 2>/dev/null; then
  cat >> "$SSH_CONFIG" <<EOF

Host $HOST_ALIAS
  HostName github.com
  User git
  IdentityFile $KEY_PATH
  IdentitiesOnly yes
EOF
  echo -e "${GREEN}  Added SSH host alias: $HOST_ALIAS${NC}"
else
  echo -e "${GREEN}  SSH host alias already configured: $HOST_ALIAS${NC}"
fi

echo ""
echo -e "${YELLOW}  Add this public key to GitHub as a READ-ONLY deploy key:${NC}"
echo ""
cat "$PUB_PATH"
echo ""

if command -v pbcopy >/dev/null 2>&1; then
  pbcopy < "$PUB_PATH"
  echo -e "${GREEN}  Public key copied to clipboard.${NC}"
fi

echo ""
echo "  GitHub path:"
echo "    $DEPLOY_KEYS_URL"
echo ""
echo "  Name it like:"
echo "    $(hostname -s 2>/dev/null || hostname)-recruiterclaw"
echo ""
echo "  Leave 'Allow write access' UNCHECKED."
echo ""
echo -n "  Press Enter after the deploy key is added in GitHub..."
read -r

echo ""
echo "  Testing read-only repo access..."
if git ls-remote "$REPO_SSH" HEAD >/dev/null 2>&1; then
  echo -e "${GREEN}  GitHub deploy key works.${NC}"
else
  echo -e "${RED}  GitHub deploy key test failed.${NC}"
  echo ""
  echo "  Check that:"
  echo "    - The full public key was pasted into GitHub"
  echo "    - The deploy key was added to FlowstateSearch/RecruiterClaw"
  echo "    - 'Allow write access' is unchecked"
  echo ""
  exit 1
fi

if [ -d "$HOME/recruiterclaw/.git" ]; then
  git -C "$HOME/recruiterclaw" remote set-url origin "$REPO_SSH"
  echo -e "${GREEN}  Updated existing ~/recruiterclaw remote to deploy-key SSH.${NC}"
else
  echo ""
  echo -e "${CYAN}  Clone command:${NC}"
  echo "    git clone $REPO_SSH ~/recruiterclaw"
fi

echo ""
echo -e "${GREEN}  GitHub access prep complete.${NC}"
echo ""
