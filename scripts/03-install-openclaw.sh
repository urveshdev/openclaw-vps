#!/bin/bash
set -euo pipefail

#=============================================================
# STEP 3: Install OpenClaw (Node.js + Docker)
# Run this on your Mac: bash scripts/03-install-openclaw.sh
#=============================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
source "$PROJECT_DIR/server-info.env"

echo "================================================"
echo "  OpenClaw Installation"
echo "================================================"
echo ""

ssh -i "$SSH_KEY_PATH" -p "$SSH_PORT" deploy@"$SERVER_IP" << 'REMOTE_SCRIPT'
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

echo "=== [1/6] Installing Node.js 22 ==="
if command -v node &>/dev/null; then
  echo "  Node.js already installed: $(node --version)"
else
  curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
  sudo apt install -y -qq nodejs
  echo "  ✓ Node.js $(node --version) installed"
fi

echo ""
echo "=== [2/6] Installing Docker ==="
if command -v docker &>/dev/null; then
  echo "  Docker already installed"
else
  curl -fsSL https://get.docker.com | sudo sh
  sudo usermod -aG docker deploy
  echo "  ✓ Docker installed"
fi

echo ""
echo "=== [3/6] Cloning OpenClaw ==="
cd ~
if [ -d "openclaw" ]; then
  echo "  OpenClaw directory already exists, pulling latest..."
  cd openclaw && git pull
else
  git clone https://github.com/openclaw/openclaw.git
  cd openclaw
fi
echo "  ✓ OpenClaw repo ready"

echo ""
echo "=== [4/6] Building Docker image ==="
sudo docker build -t openclaw:local .
echo "  ✓ Docker image built"

echo ""
echo "=== [5/6] Configuring OpenClaw ==="
mkdir -p ~/.openclaw/workspace

# Generate .env if it doesn't exist
if [ ! -f ~/openclaw/.env ]; then
  GATEWAY_TOKEN=$(openssl rand -hex 32)
  cat > ~/openclaw/.env << EOF
# Gateway authentication
OPENCLAW_GATEWAY_TOKEN=$GATEWAY_TOKEN

# Config paths (mapped as Docker volumes)
OPENCLAW_CONFIG_DIR=/home/deploy/.openclaw
OPENCLAW_WORKSPACE_DIR=/home/deploy/.openclaw/workspace

# Docker port bindings — 127.0.0.1 = localhost only (NOT public)
# Docker bypasses UFW, so this is how we restrict access
OPENCLAW_GATEWAY_PORT=127.0.0.1:18789
OPENCLAW_BRIDGE_PORT=127.0.0.1:18790

# Gateway bind mode inside container — must be 'lan' (0.0.0.0)
# so Docker bridge traffic (172.x.x.x) can reach the gateway process
# Setting this to 'loopback' causes "connection reset" errors
OPENCLAW_GATEWAY_BIND=lan

# Model provider API keys (set at least one)
# ANTHROPIC_API_KEY=sk-ant-...
# OPENAI_API_KEY=sk-...

# Channels (set what you need)
# TELEGRAM_BOT_TOKEN=...
# DISCORD_BOT_TOKEN=...
EOF
  echo "  ✓ .env created with gateway token"
  echo "  ✓ Docker ports bound to 127.0.0.1 (localhost only)"
else
  echo "  .env already exists, keeping it"
fi

# Create gateway config if it doesn't exist
if [ ! -f ~/.openclaw/openclaw.json ]; then
  cat > ~/.openclaw/openclaw.json << 'JSONEOF'
{
  "gateway": {
    "mode": "local"
  },
  "agents": {
    "defaults": {
      "workspace": "~/.openclaw/workspace"
    }
  }
}
JSONEOF
  echo "  ✓ openclaw.json created"
else
  echo "  openclaw.json already exists, keeping it"
fi

echo ""
echo "=== [6/6] Creating systemd service ==="

sudo tee /etc/systemd/system/openclaw.service > /dev/null << 'SVCEOF'
[Unit]
Description=OpenClaw AI Agent (Docker)
After=network.target docker.service
Requires=docker.service

[Service]
Type=simple
User=deploy
WorkingDirectory=/home/deploy/openclaw
ExecStart=/usr/bin/docker compose up --remove-orphans
ExecStop=/usr/bin/docker compose down
Restart=always
RestartSec=10
EnvironmentFile=/home/deploy/openclaw/.env

[Install]
WantedBy=multi-user.target
SVCEOF

sudo systemctl daemon-reload
sudo systemctl enable openclaw

echo "  ✓ Systemd service created and enabled"

echo ""
echo "================================================"
echo "  OPENCLAW INSTALLED"
echo "================================================"
echo ""
echo "  Gateway ports bound to 127.0.0.1 only (not public)."
echo "  Access the Control UI via SSH tunnel:"
echo ""
echo "    ssh -L 18789:localhost:18789 openclaw"
echo "    Then open http://localhost:18789/"
echo ""
echo "  To configure, SSH in and edit:"
echo "    nano ~/openclaw/.env"
echo ""
echo "  Add your LLM API keys and channel tokens, then:"
echo "    sudo systemctl start openclaw"
echo "    sudo systemctl status openclaw"
echo "    journalctl -u openclaw -f  (view logs)"
echo ""
echo "  Get gateway token (for Control UI auth):"
echo "    grep OPENCLAW_GATEWAY_TOKEN ~/openclaw/.env"
echo ""
echo "================================================"
REMOTE_SCRIPT

echo ""
echo "================================================"
echo "  Installation complete!"
echo "================================================"
echo ""
echo "  Next step:"
echo "    bash scripts/04-setup-local-ssh.sh"
echo "================================================"
