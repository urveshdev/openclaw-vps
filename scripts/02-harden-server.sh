#!/bin/bash
set -euo pipefail

#=============================================================
# STEP 2: Harden the Server
# Run this on your Mac: bash 02-harden-server.sh
# It will SSH into the server and run hardening commands.
#=============================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
source "$PROJECT_DIR/server-info.env"

echo "================================================"
echo "  Server Hardening Script"
echo "================================================"
echo ""
echo "  Connecting to root@$SERVER_IP..."
echo ""

# Wait a moment for SSH to be ready
sleep 5

ssh -i "$SSH_KEY_PATH" -o StrictHostKeyChecking=accept-new root@"$SERVER_IP" << 'REMOTE_SCRIPT'
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

echo "=== [1/8] System Updates ==="
apt update -qq && apt upgrade -y -qq
apt install -y -qq ufw fail2ban unattended-upgrades curl wget git logwatch lynis

echo ""
echo "=== [2/8] Creating 'deploy' user ==="
if id "deploy" &>/dev/null; then
  echo "  User 'deploy' already exists"
else
  adduser --disabled-password --gecos "Deploy User" deploy
  usermod -aG sudo deploy
  echo "deploy ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/deploy
fi

# Copy SSH keys to deploy user
mkdir -p /home/deploy/.ssh
cp /root/.ssh/authorized_keys /home/deploy/.ssh/authorized_keys
chown -R deploy:deploy /home/deploy/.ssh
chmod 700 /home/deploy/.ssh
chmod 600 /home/deploy/.ssh/authorized_keys
echo "  ✓ User 'deploy' configured with SSH key"

echo ""
echo "=== [3/8] Hardening SSH ==="
cp /etc/ssh/sshd_config /etc/ssh/sshd_config.bak

cat > /etc/ssh/sshd_config.d/hardened.conf << 'SSHEOF'
# Disable root login
PermitRootLogin no

# Key-only authentication
PasswordAuthentication no
ChallengeResponseAuthentication no
UsePAM yes

# Custom SSH port
Port 2222

# Limit login attempts
MaxAuthTries 3
LoginGraceTime 30

# Disable X11
X11Forwarding no

# Idle timeout (5 min)
ClientAliveInterval 300
ClientAliveCountMax 2

# Only allow deploy user
AllowUsers deploy

# Strong crypto
KexAlgorithms curve25519-sha256@libssh.org,diffie-hellman-group16-sha512,diffie-hellman-group18-sha512
Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com,aes128-gcm@openssh.com
MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com
SSHEOF

# Test before applying
if sshd -t; then
  systemctl restart ssh
  echo "  ✓ SSH hardened (port 2222, key-only, no root)"
else
  echo "  ERROR: SSH config test failed, reverting"
  cp /etc/ssh/sshd_config.bak /etc/ssh/sshd_config
  rm -f /etc/ssh/sshd_config.d/hardened.conf
  systemctl restart ssh
  exit 1
fi

echo ""
echo "=== [4/8] Configuring UFW Firewall ==="
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow 2222/tcp comment 'SSH'
ufw --force enable
echo "  ✓ Firewall enabled (only port 2222 open)"

echo ""
echo "=== [5/8] Configuring Fail2Ban ==="
cat > /etc/fail2ban/jail.local << 'F2BEOF'
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 3
banaction = ufw

[sshd]
enabled = true
port = 2222
filter = sshd
logpath = /var/log/auth.log
maxretry = 3
bantime = 86400
F2BEOF

systemctl enable fail2ban
systemctl restart fail2ban
echo "  ✓ Fail2Ban active (24h ban after 3 failed attempts)"

echo ""
echo "=== [6/8] Enabling Automatic Security Updates ==="
cat > /etc/apt/apt.conf.d/20auto-upgrades << 'APTEOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
APTEOF
systemctl enable unattended-upgrades
echo "  ✓ Automatic security updates enabled"

echo ""
echo "=== [7/8] Kernel Hardening ==="
cat > /etc/sysctl.d/99-hardening.conf << 'SYSEOF'
# Prevent IP spoofing
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1

# Disable source routing
net.ipv4.conf.all.accept_source_route = 0
net.ipv6.conf.all.accept_source_route = 0

# Disable ICMP redirects
net.ipv4.conf.all.accept_redirects = 0
net.ipv6.conf.all.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0

# SYN flood protection
net.ipv4.tcp_syncookies = 1

# Log suspicious packets
net.ipv4.conf.all.log_martians = 1

# Disable IPv6
net.ipv6.conf.all.disable_ipv6 = 1
net.ipv6.conf.default.disable_ipv6 = 1
SYSEOF

sysctl --system > /dev/null 2>&1
echo "  ✓ Kernel hardened"

echo ""
echo "=== [8/8] Disabling Unused Services ==="
systemctl disable --now snapd 2>/dev/null || true
systemctl disable --now snapd.socket 2>/dev/null || true
echo "  ✓ Unused services disabled"

echo ""
echo "================================================"
echo "  SERVER HARDENING COMPLETE"
echo "================================================"
REMOTE_SCRIPT

echo ""
echo "================================================"
echo "  Hardening applied! Verifying new SSH access..."
echo "================================================"
echo ""

# Update server-info with new port
sed -i.bak 's/SSH_PORT=22/SSH_PORT=2222/' "$PROJECT_DIR/server-info.env"

echo "Testing SSH on port 2222 as deploy user..."
sleep 2
if ssh -i "$SSH_KEY_PATH" -p 2222 -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10 deploy@"$SERVER_IP" "echo '  ✓ SSH connection as deploy@$SERVER_IP:2222 works!'"; then
  echo ""
  echo "  Next step:"
  echo "    bash 03-install-openclaw.sh"
else
  echo ""
  echo "  WARNING: Could not connect on port 2222."
  echo "  The old root connection on port 22 should still work briefly."
  echo "  Try manually: ssh -i $SSH_KEY_PATH -p 2222 deploy@$SERVER_IP"
fi
echo "================================================"
