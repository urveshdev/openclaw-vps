#!/bin/bash
set -euo pipefail

#=============================================================
# MASTER SETUP SCRIPT — runs all 4 steps in sequence
#
# Open Terminal on your Mac and run:
#   cd openclaw-vps
#   bash RUN-ME.sh
#
# It will pause between steps so you can verify each one.
#=============================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

echo ""
echo "╔══════════════════════════════════════════════════╗"
echo "║  OpenClaw Secure VPS — Full Setup                ║"
echo "║  This will provision, harden, and install.       ║"
echo "╚══════════════════════════════════════════════════╝"
echo ""

# --- Step 1 ---
echo "▶ STEP 1: Provision Server"
echo "  This will generate an SSH key, upload it, and create the VPS."
read -p "  Press Enter to start (or Ctrl+C to abort)..."
bash scripts/01-provision-server.sh

echo ""
echo "─────────────────────────────────────────────────────"

# --- Step 2 ---
echo ""
echo "▶ STEP 2: Harden Server"
echo "  This will lock down SSH, enable firewall, fail2ban, etc."
read -p "  Press Enter to continue..."
bash scripts/02-harden-server.sh

echo ""
echo "─────────────────────────────────────────────────────"

# --- Step 3 ---
echo ""
echo "▶ STEP 3: Install OpenClaw"
echo "  This will install Node.js, Docker, and build OpenClaw."
read -p "  Press Enter to continue..."
bash scripts/03-install-openclaw.sh

echo ""
echo "─────────────────────────────────────────────────────"

# --- Step 4 ---
echo ""
echo "▶ STEP 4: Configure Local SSH"
echo "  This will add 'ssh openclaw' shortcut to your Mac."
read -p "  Press Enter to continue..."
bash scripts/04-setup-local-ssh.sh

echo ""
echo "╔══════════════════════════════════════════════════╗"
echo "║  ALL DONE!                                       ║"
echo "║                                                  ║"
echo "║  Connect:  ssh openclaw                          ║"
echo "║  Console:  https://console.hetzner.cloud         ║"
echo "╚══════════════════════════════════════════════════╝"
echo ""
