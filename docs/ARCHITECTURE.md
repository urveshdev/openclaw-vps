# OpenClaw VPS — Architecture

> Overview of the system architecture, network topology, and component layout.

---

## High-Level Architecture

```
┌──────────────────────────────────────────────────────────────────────────┐
│                          YOUR MAC (local)                                │
│                                                                          │
│  ~/.ssh/config             openclaw-vps/                                 │
│  ┌───────────────┐         ┌──────────────────────────────┐              │
│  │ Host openclaw │         │ .env (Hetzner API token)     │              │
│  │ Port 2222     │         │ openclaw_ed25519 (SSH key)   │              │
│  │ User deploy   │         │ server-info.env              │              │
│  └───────┬───────┘         └──────────────────────────────┘              │
│          │                                                               │
│          │  1. SSH tunnel:  ssh -L 18789:localhost:18789 openclaw        │
│          │  2. Browser:     http://localhost:18789/                      │
│          │  3. Paste gateway token in Control UI settings                │
│          │                                                               │
└──────────┼───────────────────────────────────────────────────────────────┘
           │
           │ SSH (port 2222, Ed25519 key-only)
           │
┌──────────▼───────────────────────────────────────────────────────────────┐
│                   HETZNER VPS — openclaw-vps                              │
│                   <your-server-ip> (nbg1, Nuremberg)                      │
│                   CAX21: 4 vCPU ARM / 8 GB / 80 GB                       │
│                   Ubuntu 24.04 LTS (aarch64)                              │
│                                                                           │
│  ┌───────────────────────────────────────────────────────────────────┐    │
│  │                     SECURITY LAYERS                                │    │
│  │                                                                    │    │
│  │  UFW Firewall ───── ALLOW 2222/tcp (SSH only)                     │    │
│  │                ───── DENY all other incoming                      │    │
│  │                                                                    │    │
│  │  Docker Ports ───── 127.0.0.1:18789 (gateway, localhost only)     │    │
│  │                ───── 127.0.0.1:18790 (bridge, localhost only)     │    │
│  │                ───── NOT on 0.0.0.0 (not public)                  │    │
│  │                                                                    │    │
│  │  Fail2Ban ────────── 24hr ban after 3 failed SSH attempts         │    │
│  │  SSH Hardening ───── Key-only, no root, strong ciphers            │    │
│  │  Kernel ──────────── Anti-spoofing, SYN protection, no IPv6       │    │
│  │  Auto Updates ────── Daily unattended security patches            │    │
│  └───────────────────────────────────────────────────────────────────┘    │
│                                                                           │
│  ┌───────────────────────────────────────────────────────────────────┐    │
│  │                     APPLICATION LAYER                              │    │
│  │                                                                    │    │
│  │  User: deploy                                                      │    │
│  │  Source: /home/deploy/openclaw/                                    │    │
│  │  Config: /home/deploy/.openclaw/openclaw.json                     │    │
│  │                                                                    │    │
│  │  ┌─────────────────────────────────────────────────────────────┐  │    │
│  │  │               Docker Compose                                │  │    │
│  │  │                                                             │  │    │
│  │  │  ┌───────────────────────────┐  ┌────────────────────────┐ │  │    │
│  │  │  │   openclaw-gateway        │  │   openclaw-cli          │ │  │    │
│  │  │  │   (Node.js in container)  │  │   (Node.js in container)│ │  │    │
│  │  │  │                           │  │   (on-demand only)      │ │  │    │
│  │  │  │   0.0.0.0:18789 (in-ctr) │  │                         │ │  │    │
│  │  │  │    ▲ mapped to host as:   │  │                         │ │  │    │
│  │  │  │    127.0.0.1:18789        │  │                         │ │  │    │
│  │  │  │                           │  │                         │ │  │    │
│  │  │  │   0.0.0.0:18790 (in-ctr) │  │                         │ │  │    │
│  │  │  │    ▲ mapped to host as:   │  │                         │ │  │    │
│  │  │  │    127.0.0.1:18790        │  │                         │ │  │    │
│  │  │  └────────────┬──────────────┘  └─────────────────────────┘ │  │    │
│  │  │               │                                              │  │    │
│  │  │               ▼                                              │  │    │
│  │  │  ┌──────────────────────────────────────────────────────┐   │  │    │
│  │  │  │               Volumes (host → container)             │   │  │    │
│  │  │  │  ~/.openclaw/            → /home/node/.openclaw      │   │  │    │
│  │  │  │  ~/.openclaw/workspace/  → /home/node/.openclaw/ws   │   │  │    │
│  │  │  └──────────────────────────────────────────────────────┘   │  │    │
│  │  └─────────────────────────────────────────────────────────────┘  │    │
│  │                                                                    │    │
│  │  Systemd: openclaw.service                                         │    │
│  │  Restart: always (10s delay)                                       │    │
│  │  Env: /home/deploy/openclaw/.env                                   │    │
│  └───────────────────────────────────────────────────────────────────┘    │
│                                                                           │
└───────────────────────────────────────────────────────────────────────────┘
           │
           │ HTTPS (outbound only)
           ▼
┌───────────────────────────────────────────────────────────────────────────┐
│                       EXTERNAL SERVICES                                    │
│                                                                            │
│  ┌─────────────┐  ┌──────────┐  ┌──────────┐  ┌───────────────┐          │
│  │  Anthropic   │  │  OpenAI  │  │  Gemini  │  │  OpenRouter   │          │
│  │  (Claude)    │  │  (GPT)   │  │          │  │               │          │
│  └─────────────┘  └──────────┘  └──────────┘  └───────────────┘          │
│                                                                            │
│  ┌─────────────┐  ┌──────────┐  ┌──────────┐  ┌───────────────┐          │
│  │  Telegram    │  │  Discord │  │  Slack   │  │  WhatsApp     │          │
│  └─────────────┘  └──────────┘  └──────────┘  └───────────────┘          │
└───────────────────────────────────────────────────────────────────────────┘
```

## Docker Networking (Critical Detail)

Docker bypasses UFW — it manipulates iptables directly. Simply closing a port in UFW does **not** prevent Docker from exposing it publicly.

The solution uses two layers:

| Layer | What it controls | Setting |
|---|---|---|
| **Docker port binding** (host-side) | Which host IP Docker listens on | `OPENCLAW_GATEWAY_PORT=127.0.0.1:18789` |
| **Gateway bind** (inside container) | Which interface the gateway process binds to | `OPENCLAW_GATEWAY_BIND=lan` (0.0.0.0 inside container) |

**Why both are needed:**
- Docker maps `host:port → container:port` via its bridge network (172.x.x.x)
- If the gateway inside the container listens on `127.0.0.1`, it rejects Docker bridge traffic → connection reset
- If Docker binds to `0.0.0.0`, the port is publicly accessible even with UFW deny rules
- Solution: Docker binds to `127.0.0.1` (host-side security) + gateway binds to `0.0.0.0` inside container (accepts Docker bridge traffic)

```
Browser (Mac)
  │
  ▼ http://localhost:18789
SSH Tunnel (port 2222)
  │
  ▼ localhost:18789 on VPS
Docker port map: 127.0.0.1:18789 → container:18789
  │
  ▼ 172.18.0.1 (Docker bridge)
Gateway process (0.0.0.0:18789 inside container)
  │
  ▼ Accepts connection
Control UI / WebSocket response
```

## Network Flow

### Inbound Traffic

```
Internet ──► UFW Firewall ──► Port 2222 ──► SSH (deploy user only)
                            ──► ALL OTHER ──► DROPPED

Docker ports (127.0.0.1 only — not reachable from internet):
  127.0.0.1:18789 ──► Gateway (Control UI + WebSocket API)
  127.0.0.1:18790 ──► Bridge (internal container use)

Gateway access (from your Mac, via SSH tunnel):
  Mac ──► ssh -L 18789:localhost:18789 openclaw ──► 127.0.0.1:18789 ──► Gateway
```

### Outbound Traffic

```
OpenClaw Gateway ──► LLM APIs (Anthropic, OpenAI, etc.)
                 ──► Channel APIs (Telegram, Discord, etc.)
                 ──► Package registries (npm, Docker Hub)
```

## Component Details

### 1. Provisioning Layer (Mac-side)

| File | Purpose |
|---|---|
| `.env` | Hetzner API token (git-ignored) |
| `openclaw_ed25519` | SSH private key (git-ignored) |
| `openclaw_ed25519.pub` | SSH public key (git-ignored) |
| `server-info.env` | Server IP, ID, SSH path (git-ignored) |
| `RUN-ME.sh` | Runs all 4 steps sequentially |
| `scripts/01-provision-server.sh` | Creates VPS via Hetzner API |
| `scripts/02-harden-server.sh` | Applies all security hardening |
| `scripts/03-install-openclaw.sh` | Installs Node.js, Docker, builds OpenClaw |
| `scripts/04-setup-local-ssh.sh` | Adds `ssh openclaw` shortcut |

### 2. Security Layer (VPS)

```
UFW (packet filter) ─── only port 2222 allowed
  └── Fail2Ban (dynamic banning after 3 failed SSH attempts)
       └── SSH hardened config (Ed25519 key-only, no root, strong ciphers)
            └── Kernel sysctl (anti-spoofing, SYN flood, no ICMP redirects)
                 └── Docker port binding (127.0.0.1 only, not 0.0.0.0)
                      └── Unattended upgrades (daily auto-patching)
```

### 3. Application Layer (VPS)

```
systemd (openclaw.service)
  │
  ├── EnvironmentFile: /home/deploy/openclaw/.env
  │     Contains: gateway token, API keys, Docker port bindings
  │
  └── docker compose up --remove-orphans
       │
       ├── openclaw-gateway (always running)
       │    ├── Gateway WebSocket API (127.0.0.1:18789 on host)
       │    ├── Control UI served at http://localhost:18789/
       │    ├── Bridge (127.0.0.1:18790 on host, internal)
       │    └── Channel connectors (outbound to Telegram, Discord, etc.)
       │
       └── openclaw-cli (on-demand, via docker compose run)
            └── CLI for setup commands
            └── NOTE: Cannot reach gateway via 127.0.0.1 (see below)

CLI Container Limitation:
  openclaw-cli reads openclaw.json → gateway.mode: local → ws://127.0.0.1:18789
  But 127.0.0.1 inside the CLI container is its own loopback, NOT the gateway.
  Workaround: Run CLI inside the gateway container instead:
    docker exec openclaw-openclaw-gateway-1 node dist/index.js <command>
```

### 4. Configuration Layer (VPS)

| Path | Contents | Mounted In Container |
|---|---|---|
| `/home/deploy/openclaw/` | Source code, Dockerfile, docker-compose.yml | No (host only) |
| `/home/deploy/openclaw/.env` | Gateway token, API keys, port bindings, bind mode | Read by systemd |
| `/home/deploy/.openclaw/` | Runtime config, state, conversation history | Yes → `/home/node/.openclaw` |
| `/home/deploy/.openclaw/openclaw.json` | Gateway mode, agent defaults | Yes (inside volume) |
| `/home/deploy/.openclaw/workspace/` | Workspace data, files | Yes → `/home/node/.openclaw/workspace` |

### 5. Key Configuration Files

**`/home/deploy/openclaw/.env`** (read by systemd + docker compose):
```bash
# Gateway authentication
OPENCLAW_GATEWAY_TOKEN=<auto-generated-hex>

# Config paths (mapped as Docker volumes)
OPENCLAW_CONFIG_DIR=/home/deploy/.openclaw
OPENCLAW_WORKSPACE_DIR=/home/deploy/.openclaw/workspace

# Docker port bindings — 127.0.0.1 = localhost only (NOT public)
OPENCLAW_GATEWAY_PORT=127.0.0.1:18789
OPENCLAW_BRIDGE_PORT=127.0.0.1:18790

# Gateway bind mode inside container — must be 'lan' (0.0.0.0)
# so Docker bridge traffic can reach the gateway process
OPENCLAW_GATEWAY_BIND=lan

# LLM API keys (at least one required)
# OPENAI_API_KEY=your-openai-key
# ANTHROPIC_API_KEY=your-anthropic-key

# Channel tokens (optional)
# TELEGRAM_BOT_TOKEN=your-telegram-token
# DISCORD_BOT_TOKEN=your-discord-token
```

**`/home/deploy/.openclaw/openclaw.json`** (mounted into container):
```json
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
```

## Security Model

### Defense in Depth

```
Layer 1: Network     ── UFW drops all non-whitelisted ports (only 2222 open)
Layer 2: Docker      ── Ports bound to 127.0.0.1 only (bypasses UFW but still local)
Layer 3: Detection   ── Fail2Ban monitors auth.log, bans attackers for 24hrs
Layer 4: Auth        ── SSH Ed25519 key-only, no passwords, no root login
Layer 5: Crypto      ── Strong ciphers only (ChaCha20-Poly1305, AES-256-GCM)
Layer 6: Kernel      ── Anti-spoofing, SYN flood protection, no ICMP redirects
Layer 7: Updates     ── Daily unattended security patches
Layer 8: Isolation   ── Docker containers, non-root user (deploy)
Layer 9: App Auth    ── Gateway token required for Control UI WebSocket
Layer 10: Device     ── One-time device pairing approval for new browsers
```

### Attack Surface

| Port | Service | Binding | Authentication | Notes |
|---|---|---|---|---|
| 2222 | SSH | 0.0.0.0 (public) | Ed25519 key + Fail2Ban | Only user `deploy` allowed |
| 18789 | Gateway | 127.0.0.1 (local) | Gateway token + device pairing | Access only via SSH tunnel |
| 18790 | Bridge | 127.0.0.1 (local) | Internal | Container-to-container only |
| All others | - | - | Dropped by UFW | No response sent |

## Rebuild / Reprovisioning

If the server needs to be rebuilt from scratch:

```bash
cd openclaw-vps

# Delete old server (via Hetzner console or API)
# Then run the full setup again:
bash RUN-ME.sh
```

The scripts are idempotent — they check for existing resources before creating new ones.
