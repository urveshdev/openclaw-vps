#!/bin/bash
set -euo pipefail

#=============================================================
# STEP 3: Install OpenClaw
# Run this on your Mac: bash 03-install-openclaw.sh
#=============================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/server-info.env"

echo "================================================"
echo "  OpenClaw Installation"
echo "================================================"
echo ""

ssh -i "$SSH_KEY_PATH" -p 2222 deploy@"$SERVER_IP" << 'REMOTE_SCRIPT'
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

echo "=== [1/4] Installing Python 3.11 ==="
sudo apt install -y -qq software-properties-common
sudo add-apt-repository -y ppa:deadsnakes/ppa
sudo apt update -qq
sudo apt install -y -qq python3.11 python3.11-venv python3.11-dev
python3.11 --version
echo "  ✓ Python 3.11 installed"

echo ""
echo "=== [2/4] Installing Docker ==="
if command -v docker &>/dev/null; then
  echo "  Docker already installed"
else
  curl -fsSL https://get.docker.com | sudo sh
  sudo usermod -aG docker deploy
  echo "  ✓ Docker installed"
fi

echo ""
echo "=== [3/4] Installing OpenClaw ==="
cd ~

if [ -d "openclaw" ]; then
  echo "  OpenClaw directory already exists, pulling latest..."
  cd openclaw && git pull
else
  git clone https://github.com/openclaw/openclaw.git
  cd openclaw
fi

python3.11 -m venv venv
source venv/bin/activate
pip install --upgrade pip -q
pip install -r requirements.txt -q
echo "  ✓ OpenClaw installed"

echo ""
echo "=== [4/4] Creating systemd service ==="
sudo tee /etc/systemd/system/openclaw.service > /dev/null << 'SVCEOF'
[Unit]
Description=OpenClaw AI Agent
After=network.target

[Service]
Type=simple
User=deploy
WorkingDirectory=/home/deploy/openclaw
ExecStart=/home/deploy/openclaw/venv/bin/python main.py
Restart=always
RestartSec=10
EnvironmentFile=/home/deploy/openclaw/.env

# Security restrictions
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=read-only
ReadWritePaths=/home/deploy/openclaw
PrivateTmp=true

[Install]
WantedBy=multi-user.target
SVCEOF

sudo systemctl daemon-reload
sudo systemctl enable openclaw
echo "  ✓ Systemd service created (will start after you configure .env)"

echo ""
echo "================================================"
echo "  OPENCLAW INSTALLED"
echo "================================================"
echo ""
echo "  To configure, SSH in and edit:"
echo "    nano ~/openclaw/.env"
echo ""
echo "  Add your LLM API keys and settings, then:"
echo "    sudo systemctl start openclaw"
echo "    sudo systemctl status openclaw"
echo "    journalctl -u openclaw -f  (view logs)"
echo ""
echo "================================================"
REMOTE_SCRIPT

echo ""
echo "================================================"
echo "  Installation complete!"
echo "================================================"
echo ""
echo "  Next step:"
echo "    bash 04-setup-local-ssh.sh"
echo "================================================"
