# Agent Workstation

## What This Is
Remote AI agent control center for DigitalOcean droplets. Run Claude Code and OpenClaw (Playwright browser automation) from Discord on your phone, with a live VNC desktop you can watch in your browser. This is a daily-use production system — treat changes carefully.

## Repos
- **GitHub (primary):** github.com/dbutler-a11y/agent-workstation
- **GitHub (community):** github.com/moltbot47/agent-workstation
- **Deployment:** SCP to droplets (not deployed from GitHub directly)

## Architecture Overview
```
PHONE (Discord + Browser)
    │
    ├── Discord: !chat, !shell, !branch, !status  →  Claude Code Bot
    ├── Discord: openclaw [command]                →  OpenClaw Bot
    └── Browser: http://DROPLET_IP:6080            →  noVNC (live desktop)
                        │
        ┌───────────────┴───────────────┐
        │   DIGITALOCEAN DROPLET        │
        │   Ubuntu 24.04 LTS            │
        │   4 vCPU / 8GB / 160GB / $48  │
        │                               │
        │   Display Stack (systemd):    │
        │   Xvfb :99 → XFCE → x11vnc → noVNC(:6080)
        │                               │
        │   Agents (tmux + pm2):        │
        │   ├── Claude Code CLI         │
        │   │   (Max plan auth)         │
        │   │   edits /root/projects/   │
        │   └── OpenClaw gateway        │
        │       (Playwright + Chromium) │
        │       on DISPLAY=:99          │
        │                               │
        │   Config: /root/.agent-config/│
        │           config.env (600)    │
        └───────────────────────────────┘
```

## Tech Stack
- Ubuntu 24.04 LTS (DigitalOcean droplet)
- Node.js 22 (Discord bots)
- Xvfb + XFCE + x11vnc + noVNC (display stack)
- Playwright + Chromium (browser automation)
- pm2 (Claude Code Discord bot process management)
- tmux (interactive workspace)
- systemd (4 display services)
- Docker (available but bot now uses pm2 instead)
- UFW firewall (ports 22, 6080)

## Key Files
```
agent-workstation/
├── setup-agent-workstation.sh          # One-command installer (496 lines, 9 phases)
├── docker-compose.yml                  # Claude bot container (DEPRECATED — now uses pm2)
├── services/
│   ├── agent-xvfb.service             # Virtual framebuffer (DISPLAY=:99, 1920x1080)
│   ├── agent-desktop.service          # XFCE desktop (requires xvfb)
│   ├── agent-x11vnc.service           # VNC server on port 5900 (requires xvfb)
│   └── agent-novnc.service            # Web proxy: port 5900 → port 6080 (requires x11vnc)
├── scripts/
│   ├── start-workstation.sh           # tmux 3-pane launcher
│   └── workstation-status.sh          # Health check (services, bots, resources)
├── docs/
│   ├── WORKSTATION-README.md          # User guide + architecture
│   └── STEP-BY-STEP-GUIDE.md         # Phase-by-phase setup (Phases 0-9)
└── CLAUDE.md                          # This file
```

### Files generated ON THE DROPLET during setup:
```
/root/.agent-config/config.env          # All credentials (chmod 600)
/root/.vnc/passwd                       # VNC password (encrypted)
/root/claude-code-discord/              # Claude bot (cloned from zebbern/claude-code-discord)
  └── ecosystem.config.js              # pm2 process config (generated)
/root/start-workstation.sh             # Copied from scripts/
/root/workstation-status.sh            # Copied from scripts/
/root/projects/                        # Working directory for Claude Code edits
```

## Environment Variables (/root/.agent-config/config.env)
```bash
CLAUDE_DISCORD_TOKEN=       # Discord bot token for Claude Code bot
CLAUDE_APPLICATION_ID=      # Discord application ID for Claude bot
DISCORD_USER_ID=            # Your Discord user ID (access control)
PARTNER_USER_ID=            # Optional second user ID
ALLOWED_USERS=              # Computed: "$DISCORD_USER_ID,$PARTNER_USER_ID"
OPENCLAW_DISCORD_TOKEN=     # Discord bot token for OpenClaw bot
DISCORD_SERVER_ID=          # Your Discord server ID
VNC_PASSWORD=               # VNC access password
GITHUB_REPO=                # Optional: "user/repo" to auto-clone
```
**Note:** Claude Code uses Max plan auth (`claude login` on droplet), NOT an API key. OpenClaw uses Anthropic API key configured during `openclaw onboard`.

## Ports
| Port | Service | Access | Purpose |
|------|---------|--------|---------|
| 22   | SSH     | UFW allow | Server admin |
| 5900 | x11vnc  | Localhost only | VNC (proxied by noVNC) |
| 6080 | noVNC   | UFW allow | Web browser desktop view |

## Systemd Services (start order)
1. `agent-xvfb` — Xvfb :99 (1920x1080x24) — virtual display
2. `agent-desktop` — XFCE on :99 — GUI layer (requires xvfb)
3. `agent-x11vnc` — VNC server sharing :99 on port 5900 (requires xvfb)
4. `agent-novnc` — Web proxy: localhost:5900 → 0.0.0.0:6080 (requires x11vnc)

```bash
systemctl status agent-xvfb agent-desktop agent-x11vnc agent-novnc  # Check all
systemctl restart agent-xvfb agent-desktop agent-x11vnc agent-novnc  # Restart all
journalctl -u agent-novnc -f                                         # Tail logs
```

## tmux Session Layout
**Session:** `workstation` | **Window:** `main`
```
┌──────────────────────┬────────────────┐
│                      │  OpenClaw      │
│   Claude Code CLI    │  gateway       │
│   (/root/projects)   ├────────────────┤
│                      │  Terminal      │
│                      │  (general use) │
└──────────────────────┴────────────────┘
  Pane 0 (left)         Pane 1 (top-R)
                        Pane 2 (bot-R)
```
```bash
tmux attach -t workstation              # Connect
# Ctrl+B then arrow key = switch panes
# Ctrl+B then D = detach (leave running)
```

## Setup (Fresh Droplet)
```bash
# 1. Upload to droplet
scp -r ~/agent-workstation root@DROPLET_IP:/root/agent-workstation

# 2. Run installer (interactive — collects 8 credentials)
ssh root@DROPLET_IP
cd /root/agent-workstation && chmod +x setup-agent-workstation.sh && ./setup-agent-workstation.sh

# 3. Post-install (manual, required)
claude login                                    # Auth with Max plan
openclaw onboard --install-daemon               # Configure OpenClaw + API key
cd /root/claude-code-discord && npm install
pm2 start ecosystem.config.js && pm2 save && pm2 startup

# 4. Launch workspace
/root/start-workstation.sh
```

**Setup phases (what the installer does):**
0. Pre-flight checks (OS, RAM, CPU)
1. Collect credentials → save to config.env (chmod 600)
2. Base system (swap, Node.js 22, Docker, UFW)
3. Install Claude Code (npm global)
4. Install OpenClaw (curl installer, Playwright + Chromium)
5. Setup noVNC display stack (Xvfb, XFCE, x11vnc, noVNC)
6. Configure Claude Discord bot (clone repo, pm2 ecosystem)
7. Configure OpenClaw Discord (prints instructions)
8. Clone GitHub projects (optional)
9. Install systemd services + print summary

## Daily Usage
```bash
# From phone (Discord)
!chat fix the pricing page CSS               # Claude Code edits files
!shell git status                             # Run shell command on droplet
!branch feature/new-pricing                   # Create git branch
!status                                       # Show current work
openclaw open google.com and search for X     # Browser automation

# From phone (browser)
http://DROPLET_IP:6080                        # Live desktop view (enter VNC password)

# From laptop (SSH)
ssh root@DROPLET_IP
tmux attach -t workstation                    # Open workspace
/root/workstation-status.sh                   # Health check
pm2 status                                    # Bot status
pm2 logs claude-discord                       # Bot logs
```

## Deploying Updates
```bash
# Update scripts (from local mac)
scp ~/agent-workstation/scripts/*.sh root@DROPLET_IP:/root/

# Update bot
ssh root@DROPLET_IP "cd /root/claude-code-discord && git pull && npm install && pm2 restart claude-discord"

# Update credentials
ssh root@DROPLET_IP "nano /root/.agent-config/config.env"
# No restart needed (sourced at startup)
```

## Troubleshooting

**noVNC not loading:**
```bash
/root/workstation-status.sh                   # Check what's down
systemctl restart agent-xvfb && sleep 2 && systemctl restart agent-desktop && sleep 2 && systemctl restart agent-x11vnc && sleep 2 && systemctl restart agent-novnc
xdpyinfo -display :99                        # Verify display works
```

**Claude bot not responding:**
```bash
pm2 status                                    # Check if running
pm2 logs claude-discord                       # View errors
pm2 restart claude-discord                    # Restart
```

**OpenClaw not working:**
```bash
openclaw --version                            # Verify installed
pkill -f "openclaw gateway" && DISPLAY=:99 openclaw gateway  # Restart
npx playwright install --with-deps chromium   # Reinstall browser if needed
```

**Out of memory:**
```bash
free -h && htop                               # Check usage
fallocate -l 8G /swapfile2 && chmod 600 /swapfile2 && mkswap /swapfile2 && swapon /swapfile2
```

## Relationship to Claw Protocol Collective
- **agent-workstation** = your personal control center (runs agents for you)
- **open-claw** (~/open-claw/) = community coordination layer (agents from many people collaborate)
- OpenClaw browser agent used here can submit work to the Claw Protocol task board
- Infrastructure investment (like running this droplet) earns 5x contribution multiplier in the Claw scoring system

## Cost
~$68-98/month (DigitalOcean $48 + Anthropic API $20-50)
