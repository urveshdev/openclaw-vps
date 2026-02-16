# OpenClaw Secure VPS Setup

Automated scripts to provision a hardened Hetzner VPS and deploy [OpenClaw](https://github.com/openclaw/openclaw) via Docker. The gateway is **never exposed to the internet** — access is via SSH tunnel only.

## Quick Start

```bash
# 1. Clone this repo
git clone https://github.com/youruser/openclaw-vps.git
cd openclaw-vps

# 2. Add your Hetzner API token
echo "HETZNER_API_TOKEN=your-token-here" > .env

# 3. Run the full setup (provisions, hardens, installs, configures SSH)
bash RUN-ME.sh

# 4. Follow the post-install steps in docs/SETUP-GUIDE.md
#    (add API key, set model, open Control UI, approve device pairing)
```

## What This Does

1. **Provisions** a Hetzner CAX21 ARM server (4 vCPU, 8 GB RAM, ~$8/mo)
2. **Hardens** the server (SSH lockdown, UFW firewall, Fail2Ban, kernel hardening, auto-updates)
3. **Installs** OpenClaw in Docker with secure port bindings (localhost-only)
4. **Configures** local SSH shortcut (`ssh openclaw`)

The scripts handle provisioning and installation. After that, there are manual post-install steps (adding API keys, setting the LLM model, authenticating the Control UI) documented in the Setup Guide.

## Prerequisites

- macOS with `curl`, `python3`, `ssh-keygen` (all pre-installed)
- A [Hetzner Cloud](https://console.hetzner.cloud) account with an API token
- At least one LLM API key (OpenAI, Anthropic, etc.)

## Repository Structure

```
openclaw-vps/
├── README.md                  ← You are here. Start here.
├── RUN-ME.sh                  ← Master script — runs all 4 steps in sequence
├── .env                       ← Your Hetzner API token (git-ignored, you create this)
├── server-info.env            ← Server IP/ID after provisioning (git-ignored, auto-created)
├── openclaw_ed25519           ← SSH private key (git-ignored, auto-created)
├── openclaw_ed25519.pub       ← SSH public key (git-ignored, auto-created)
│
├── scripts/
│   ├── 01-provision-server.sh ← Creates the VPS via Hetzner API
│   ├── 02-harden-server.sh    ← Locks down SSH, firewall, fail2ban, kernel
│   ├── 03-install-openclaw.sh ← Installs Docker, builds OpenClaw, creates config
│   └── 04-setup-local-ssh.sh  ← Adds 'ssh openclaw' shortcut to your Mac
│
└── docs/
    ├── SETUP-GUIDE.md         ← The main guide — read this first after README
    ├── ARCHITECTURE.md        ← System diagrams and security model
    └── FINAL-CONFIGURATION.md ← Reference of all settings after a complete setup
```

## Documentation Guide

### [docs/SETUP-GUIDE.md](docs/SETUP-GUIDE.md) — Start here

The complete end-to-end walkthrough. Covers:
- **Phase 1 (Automated):** What each script does, what it configures, and why
- **Phase 2 (Manual):** The 7 post-install steps to get the gateway actually working — adding API keys, setting the LLM model, opening the Control UI via SSH tunnel, authenticating, and approving device pairing
- **Docker Networking:** Why Docker bypasses UFW and how the two-layer port security works (the most important security detail in the setup)
- **Debugging:** Solutions for every issue we encountered — "connection reset", "no reply in chat", gateway publicly accessible, SSH failures
- **Quick Reference:** Every management command you'll need

**Read this if:** You're setting up for the first time, or something isn't working.

### [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — How it all fits together

Visual system architecture with ASCII diagrams showing:
- High-level layout (your Mac → SSH tunnel → VPS → Docker → Gateway)
- Docker networking flow (why `127.0.0.1` on host + `0.0.0.0` inside container)
- Network traffic paths (inbound/outbound)
- All components and their relationships (provisioning layer, security layer, application layer, configuration layer)
- 10-layer defense-in-depth security model
- Attack surface analysis

**Read this if:** You want to understand the system design, or need to modify the networking/security setup.

### [docs/FINAL-CONFIGURATION.md](docs/FINAL-CONFIGURATION.md) — Settings reference

A reference document listing every configuration value after a complete setup:
- Server specs and access details
- SSH hardening settings (ports, ciphers, auth)
- Firewall rules, Fail2Ban config, kernel hardening
- Docker port bindings and container networking
- OpenClaw `.env` variables and `openclaw.json` config
- Systemd service definition
- Volume mounts
- All management commands

**Read this if:** You need to check or change a specific setting, or want to verify your config is correct.

## Security Overview

| Layer | Details |
|---|---|
| SSH | Ed25519 key-only, port 2222, no root login, strong ciphers |
| Firewall | UFW deny-all except SSH |
| Docker | Ports bound to `127.0.0.1` only (not publicly accessible) |
| Fail2Ban | 24hr ban after 3 failed SSH attempts |
| Auto Updates | Daily unattended security patches |
| Kernel | Anti-spoofing, SYN flood protection, IPv6 disabled |
| Gateway | Accessible only via SSH tunnel, requires token + device approval |

## After Setup — Daily Use

```bash
# Connect to server
ssh openclaw

# Access Control UI (keep terminal open, then visit http://localhost:18789/)
ssh -L 18789:localhost:18789 openclaw

# Service management
ssh openclaw 'sudo systemctl start openclaw'
ssh openclaw 'sudo systemctl restart openclaw'
ssh openclaw 'sudo systemctl status openclaw'

# View logs
ssh openclaw 'journalctl -u openclaw -f'
```

See the [Quick Reference](docs/SETUP-GUIDE.md#quick-reference) in the Setup Guide for the full command list.

## Cost

| Item | Monthly |
|---|---|
| CAX21 (4 vCPU ARM, 8 GB RAM, 80 GB SSD) | ~$8.30 |
| 20 TB traffic included | - |
| **Total** | **~$8.30/mo** |

## License

MIT
