#!/bin/bash
set -euo pipefail

#=============================================================
# STEP 1: Provision Hetzner VPS with SSH Key
# Run this on your Mac: bash 01-provision-server.sh
#=============================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
source "$PROJECT_DIR/.env"

echo "================================================"
echo "  Hetzner VPS Provisioner for OpenClaw"
echo "================================================"
echo ""

# --- Verify token ---
echo "[1/5] Verifying Hetzner API token..."
RESPONSE=$(curl -s -w "\n%{http_code}" -H "Authorization: Bearer $HETZNER_API_TOKEN" \
  https://api.hetzner.cloud/v1/servers)
HTTP_CODE=$(echo "$RESPONSE" | tail -1)

if [ "$HTTP_CODE" != "200" ]; then
  echo "ERROR: API token invalid or request failed (HTTP $HTTP_CODE)"
  echo "$RESPONSE" | head -5
  exit 1
fi
echo "  ✓ Token verified"

# --- Generate SSH key ---
echo ""
echo "[2/5] Generating SSH key pair..."
SSH_KEY_PATH="$PROJECT_DIR/openclaw_ed25519"

if [ -f "$SSH_KEY_PATH" ]; then
  echo "  SSH key already exists at $SSH_KEY_PATH"
  read -p "  Overwrite? (y/N): " OVERWRITE
  if [ "$OVERWRITE" != "y" ]; then
    echo "  Using existing key"
  else
    ssh-keygen -t ed25519 -C "openclaw-vps" -f "$SSH_KEY_PATH"
  fi
else
  echo "  You'll be prompted to set a passphrase (recommended!):"
  ssh-keygen -t ed25519 -C "openclaw-vps" -f "$SSH_KEY_PATH"
fi
echo "  ✓ SSH key ready at $SSH_KEY_PATH"

# --- Upload SSH key to Hetzner ---
echo ""
echo "[3/5] Uploading SSH public key to Hetzner..."
PUB_KEY=$(cat "${SSH_KEY_PATH}.pub")

# Check if key already exists
EXISTING_KEYS=$(curl -s -H "Authorization: Bearer $HETZNER_API_TOKEN" \
  https://api.hetzner.cloud/v1/ssh_keys)

KEY_EXISTS=$(echo "$EXISTING_KEYS" | python3 -c "
import sys, json
data = json.load(sys.stdin)
for k in data.get('ssh_keys', []):
    if k.get('name') == 'openclaw-mac-key':
        print(k['id'])
        break
" 2>/dev/null || echo "")

if [ -n "$KEY_EXISTS" ]; then
  echo "  SSH key 'openclaw-mac-key' already exists (ID: $KEY_EXISTS), deleting old one..."
  curl -s -X DELETE -H "Authorization: Bearer $HETZNER_API_TOKEN" \
    "https://api.hetzner.cloud/v1/ssh_keys/$KEY_EXISTS" > /dev/null
fi

KEY_RESPONSE=$(curl -s -X POST \
  -H "Authorization: Bearer $HETZNER_API_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"name\": \"openclaw-mac-key\", \"public_key\": \"$PUB_KEY\"}" \
  https://api.hetzner.cloud/v1/ssh_keys)

SSH_KEY_ID=$(echo "$KEY_RESPONSE" | python3 -c "import sys,json; print(json.load(sys.stdin)['ssh_key']['id'])" 2>/dev/null)

if [ -z "$SSH_KEY_ID" ]; then
  echo "ERROR: Failed to upload SSH key"
  echo "$KEY_RESPONSE"
  exit 1
fi
echo "  ✓ SSH key uploaded (ID: $SSH_KEY_ID)"

# --- Create server ---
echo ""
echo "[4/5] Provisioning CAX21 server (Ubuntu 24.04, Nuremberg)..."

SERVER_RESPONSE=$(curl -s -X POST \
  -H "Authorization: Bearer $HETZNER_API_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{
    \"name\": \"openclaw-vps\",
    \"server_type\": \"cax21\",
    \"image\": \"ubuntu-24.04\",
    \"location\": \"nbg1\",
    \"ssh_keys\": [$SSH_KEY_ID],
    \"start_after_create\": true
  }" \
  https://api.hetzner.cloud/v1/servers)

SERVER_IP=$(echo "$SERVER_RESPONSE" | python3 -c "import sys,json; print(json.load(sys.stdin)['server']['public_net']['ipv4']['ip'])" 2>/dev/null)
SERVER_ID=$(echo "$SERVER_RESPONSE" | python3 -c "import sys,json; print(json.load(sys.stdin)['server']['id'])" 2>/dev/null)

if [ -z "$SERVER_IP" ]; then
  echo "ERROR: Failed to create server"
  echo "$SERVER_RESPONSE" | python3 -m json.tool 2>/dev/null || echo "$SERVER_RESPONSE"
  echo ""
  echo "Common fixes:"
  echo "  - Server name 'openclaw-vps' may already exist. Delete it in Hetzner console or use a different name."
  echo "  - Server type 'cax21' may not be available. Check Hetzner API for alternatives."
  echo "  - You may have hit a resource limit. Check Hetzner console."
  exit 1
fi

echo "  ✓ Server created!"
echo "    ID: $SERVER_ID"
echo "    IP: $SERVER_IP"

# --- Wait for server to be ready ---
echo ""
echo "[5/5] Waiting for server to boot..."
for i in $(seq 1 30); do
  STATUS=$(curl -s -H "Authorization: Bearer $HETZNER_API_TOKEN" \
    "https://api.hetzner.cloud/v1/servers/$SERVER_ID" | \
    python3 -c "import sys,json; print(json.load(sys.stdin)['server']['status'])" 2>/dev/null)

  if [ "$STATUS" = "running" ]; then
    echo "  ✓ Server is running!"
    break
  fi
  echo "  Status: $STATUS (attempt $i/30)..."
  sleep 5
done

# --- Save server info ---
cat > "$PROJECT_DIR/server-info.env" << EOF
SERVER_IP=$SERVER_IP
SERVER_ID=$SERVER_ID
SSH_KEY_PATH=$SSH_KEY_PATH
SSH_PORT=22
EOF

echo ""
echo "================================================"
echo "  SERVER PROVISIONED SUCCESSFULLY"
echo "================================================"
echo ""
echo "  IP Address:  $SERVER_IP"
echo "  Server ID:   $SERVER_ID"
echo "  SSH Key:     $SSH_KEY_PATH"
echo ""
echo "  Test connection:"
echo "    ssh -i $SSH_KEY_PATH root@$SERVER_IP"
echo ""
echo "  Next step:"
echo "    bash 02-harden-server.sh"
echo "================================================"
