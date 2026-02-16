#!/bin/bash
set -euo pipefail

#=============================================================
# STEP 4: Configure local SSH for easy access
# Run this on your Mac: bash 04-setup-local-ssh.sh
#=============================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
source "$PROJECT_DIR/server-info.env"

echo "================================================"
echo "  Local SSH Config Setup"
echo "================================================"
echo ""

SSH_CONFIG="$HOME/.ssh/config"

# Backup existing config
if [ -f "$SSH_CONFIG" ]; then
  cp "$SSH_CONFIG" "${SSH_CONFIG}.bak.$(date +%s)"
  echo "  Backed up existing config"
fi

# Check if entry already exists
if grep -q "Host openclaw" "$SSH_CONFIG" 2>/dev/null; then
  echo "  'openclaw' entry already exists in SSH config."
  read -p "  Replace it? (y/N): " REPLACE
  if [ "$REPLACE" = "y" ]; then
    # Remove existing block
    sed -i '' '/^Host openclaw$/,/^$/d' "$SSH_CONFIG"
  else
    echo "  Skipping. You can manually edit ~/.ssh/config"
    exit 0
  fi
fi

# Add the config
cat >> "$SSH_CONFIG" << EOF

Host openclaw
    HostName $SERVER_IP
    User deploy
    Port 2222
    IdentityFile $SSH_KEY_PATH
    IdentitiesOnly yes
    ServerAliveInterval 60
    ServerAliveCountMax 3
EOF

chmod 600 "$SSH_CONFIG"

echo "  ✓ SSH config updated"
echo ""
echo "================================================"
echo "  ALL DONE! You can now connect with:"
echo ""
echo "    ssh openclaw"
echo ""
echo "================================================"
echo ""
echo "  Quick reference:"
echo "    ssh openclaw              # Connect to server"
echo "    ssh openclaw 'command'    # Run remote command"
echo "    scp file openclaw:~/      # Copy file to server"
echo ""
echo "  Server management:"
echo "    ssh openclaw 'sudo systemctl status openclaw'"
echo "    ssh openclaw 'journalctl -u openclaw -f'"
echo ""
echo "================================================"
