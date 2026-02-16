# OpenClaw Secure Hetzner VPS — Complete Setup Guide

> **Context**: This document contains everything needed to provision a hardened Hetzner CX22 VPS
> and deploy OpenClaw. Scripts are in this same directory.

---

## Environment

- **User's OS**: macOS
- **Target**: Hetzner CX22 (2 vCPU, 4 GB RAM, 40 GB SSD, ~€4.35/mo)
- **OS on VPS**: Ubuntu 24.04 LTS
- **Location**: fsn1 (Falkenstein, Germany)
- **Goal**: Hardened VPS running OpenClaw AI agent, accessible via `ssh openclaw`

## Prerequisites

- `.env` file in this directory with `HETZNER_API_TOKEN=<your-token>`
- macOS with `curl`, `python3`, `ssh-keygen` available (all pre-installed)

---

## How to Run

### Option A: Run everything at once
```bash
cd openclaw-vps
bash RUN-ME.sh
```
This runs all 4 steps sequentially, pausing between each for confirmation.

### Option B: Run steps individually
```bash
bash 01-provision-server.sh   # Create the VPS
bash 02-harden-server.sh      # Lock down SSH, firewall, fail2ban
bash 03-install-openclaw.sh   # Install Python, Docker, OpenClaw
bash 04-setup-local-ssh.sh    # Add 'ssh openclaw' shortcut
```

---

## Steps Overview

### Step 1: Provision Server (`01-provision-server.sh`)
- Verifies Hetzner API token
- Generates Ed25519 SSH key at `./openclaw_ed25519` (kept in project folder)
- Uploads public key to Hetzner
- Creates CX22 server with Ubuntu 24.04 in Falkenstein
- Waits for server to boot
- Saves server info to `server-info.env`

### Step 2: Harden Server (`02-harden-server.sh`)
- Updates system packages
- Creates `deploy` user with sudo access
- Hardens SSH: port 2222, key-only, no root login, strong ciphers
- Configures UFW firewall (only port 2222 open)
- Sets up Fail2Ban (24hr ban after 3 failed SSH attempts)
- Enables automatic security updates
- Applies kernel hardening (anti-spoofing, SYN flood protection)
- Disables unused services (snapd)

### Step 3: Install OpenClaw (`03-install-openclaw.sh`)
- Installs Python 3.11 from deadsnakes PPA
- Installs Docker
- Clones OpenClaw from GitHub
- Creates Python venv and installs dependencies
- Sets up systemd service with security sandboxing

### Step 4: Local SSH Config (`04-setup-local-ssh.sh`)
- Adds `Host openclaw` entry to `~/.ssh/config`
- Enables `ssh openclaw` shortcut

---

## Debugging

### If Step 1 fails at [4/5] (server creation)

```bash
# Check if a server already exists with that name
source .env
curl -s -H "Authorization: Bearer $HETZNER_API_TOKEN" \
  https://api.hetzner.cloud/v1/servers | python3 -c "
import sys,json
for s in json.load(sys.stdin)['servers']:
  print(f\"ID:{s['id']} Name:{s['name']} IP:{s['public_net']['ipv4']['ip']} Status:{s['status']}\")
"

# List available server types and prices
curl -s -H "Authorization: Bearer $HETZNER_API_TOKEN" \
  https://api.hetzner.cloud/v1/server_types | python3 -c "
import sys,json
for t in json.load(sys.stdin)['server_types']:
  p = t['prices'][0]['price_monthly']['gross'] if t['prices'] else '?'
  print(f\"{t['name']:12} {t['cores']}c {t['memory']}GB €{p}/mo\")
"
```

Common fixes:
- Server name `openclaw-vps` may already exist — delete it in Hetzner console
- Server type `cx22` may not be available — try `cpx21`
- Resource limit hit — check Hetzner console

---

## Security Summary

| Security Layer | Details |
|---|---|
| SSH Authentication | Ed25519 key-only (no passwords) |
| SSH Port | 2222 (non-default) |
| SSH User | `deploy` (no root login) |
| SSH Crypto | Strong ciphers only (ChaCha20, AES-256-GCM) |
| Firewall (UFW) | Deny all incoming except port 2222 |
| Fail2Ban | 24hr ban after 3 failed SSH attempts |
| Auto Updates | Daily unattended security patches |
| Kernel | IP spoofing prevention, SYN flood protection, no ICMP redirects, IPv6 disabled |
| Systemd Service | OpenClaw runs sandboxed (NoNewPrivileges, ProtectSystem, PrivateTmp) |

## Quick Reference After Setup

```bash
ssh openclaw                                    # Connect to server
ssh openclaw 'sudo systemctl status openclaw'   # Check OpenClaw status
ssh openclaw 'journalctl -u openclaw -f'        # View live logs
ssh openclaw 'sudo systemctl restart openclaw'  # Restart OpenClaw
scp file.txt openclaw:~/                        # Copy file to server
```

## Cost

| Item | Monthly |
|---|---|
| CX22 (2 vCPU, 4 GB RAM, 40 GB SSD) | ~€4.35 (~$4.75) |
| 20 TB traffic | Included |
| IPv4 | Included |
| Firewall | Free |
| Backups (optional) | ~€0.87 |
| **Total** | **~€4.35–5.22/mo** |

## OpenClaw Notes

- **What it is**: Open-source self-hosted AI agent that executes real-world tasks autonomously
- **Python**: Requires 3.9–3.11 (avoid 3.12, breaks dependencies)
- **Platforms**: Connects to WhatsApp, Telegram, Slack, Discord
- **LLMs**: Works with Claude, GPT, Gemini, open-source models
- **Security warning**: OpenClaw executes autonomous actions. Be careful with API keys and permissions. Monitor activity regularly.
- **Config**: Edit `~/openclaw/.env` on the server to add LLM API keys
- **Docs**: https://docs.openclaw.ai
