# Remote AI Agent Workstation

A cloud-based AI workstation on DigitalOcean you control from your phone via Discord. Runs Claude Code for coding and OpenClaw for browser automation (Skool, etc.). Watch it work live through noVNC on your phone.

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    YOUR PHONE / ANY DEVICE                   │
│                     (Discord App)                            │
└──────────────────────┬──────────────────────────────────────┘
                       │
            Discord Bot Gateway
                       │
┌──────────────────────▼──────────────────────────────────────┐
│              DIGITALOCEAN DROPLET (Ubuntu 24.04)             │
│              4 vCPU / 8GB RAM / 160GB SSD                    │
│                                                              │
│  ┌─ tmux workspace ────────────────────────────────────┐     │
│  │  Claude Code  │  OpenClaw Gateway  │  Terminal      │     │
│  └─────────────────────────────────────────────────────┘     │
│                                                              │
│  ┌─ Services (systemd, auto-start on boot) ────────────┐     │
│  │  Xvfb → XFCE Desktop → x11vnc → noVNC (:6080)      │     │
│  └─────────────────────────────────────────────────────┘     │
│                                                              │
│  ┌─ Bots ──────────────────────────────────────────────┐     │
│  │  Claude Code Discord Bot (Docker)                    │     │
│  │  OpenClaw Agent + Browser Automation (Playwright)    │     │
│  └─────────────────────────────────────────────────────┘     │
│                                                              │
│  ┌─ Projects ──────────────────────────────────────────┐     │
│  │  ~/projects/jetlag-recovery                          │     │
│  │  ~/projects/*                                        │     │
│  └─────────────────────────────────────────────────────┘     │
└──────────────────────────────────────────────────────────────┘
```

## Quick Start

### Prerequisites (manual steps)

1. **Create a Discord server** with channels: `#claude-code`, `#openclaw`, `#notifications`
2. **Create two Discord bots** at https://discord.com/developers/applications
   - Bot 1: "Claude Agent" — for Claude Code commands
   - Bot 2: "OpenClaw Agent" — for browser automation commands
   - Enable **Message Content Intent** on both
   - Save both bot tokens, your User ID, and Server ID
3. **Create a DigitalOcean Droplet**
   - Ubuntu 24.04 LTS
   - 4 vCPU / 8GB RAM / 160GB SSD ($48/mo)
   - Add your SSH key
4. **Have your Anthropic API key** ready

### Deploy

SSH into your droplet, then:

```bash
# Upload the agent-workstation folder (from your local machine):
scp -r ~/agent-workstation root@YOUR_DROPLET_IP:/root/agent-workstation

# On the droplet:
cd /root/agent-workstation
chmod +x setup-agent-workstation.sh
./setup-agent-workstation.sh
```

The script will:
- Prompt for all API keys and tokens
- Install Node.js 22, Docker, system tools
- Install Claude Code CLI
- Install OpenClaw + Playwright
- Set up noVNC viewable browser (phone-accessible)
- Configure Claude Code Discord bot
- Clone your project repos
- Install systemd services for auto-start
- Create tmux workspace launcher

### Post-Install (2 manual steps)

```bash
# 1. Finish OpenClaw onboarding
openclaw onboard --install-daemon

# 2. Start Claude Discord bot
cd /root/claude-code-discord && docker compose up -d

# 3. Launch workspace
/root/start-workstation.sh
```

## Daily Usage

| From Your Phone | What Happens |
|-----------------|-------------|
| Discord: `!chat fix the pricing page` | Claude Code edits code on the server |
| Discord: `!shell git push` | Pushes changes to GitHub |
| Discord: `openclaw add module 5 to skool` | OpenClaw opens browser, navigates Skool, pastes content |
| Browser: `http://IP:6080` | Watch the agent controlling the browser live |
| Discord: `!status` | See what the agents are doing |

## Commands Reference

| Command | Description |
|---------|-------------|
| `/root/start-workstation.sh` | Launch tmux workspace |
| `/root/workstation-status.sh` | Check all services and resources |
| `tmux attach -t workstation` | Reconnect to workspace |
| `journalctl -u agent-novnc -f` | View noVNC logs |
| `journalctl -u agent-xvfb -f` | View display server logs |
| `systemctl restart agent-novnc` | Restart noVNC |
| `docker logs -f claude-code-discord` | View Discord bot logs |

## Cost Breakdown

| Item | Monthly Cost |
|------|-------------|
| DigitalOcean Droplet (4vCPU/8GB) | $48 |
| Anthropic API (Claude Code + OpenClaw) | $20-50 (usage-based) |
| **Total** | **~$68-98/mo** |

## Clone for a New Client

### Option 1: DigitalOcean Snapshot (instant)
1. Power off your droplet
2. Create Snapshot in DigitalOcean dashboard
3. Deploy new droplet from snapshot
4. SSH in and update `/root/.agent-config/config.env` with new API keys
5. Restart services: `systemctl restart agent-*`

### Option 2: Fresh Install (20 min)
1. Create new droplet
2. Upload `agent-workstation/` folder
3. Run `./setup-agent-workstation.sh` with new credentials

### Option 3: SCP from Existing
```bash
# From your current droplet, copy to new one:
scp -r /root/agent-workstation root@NEW_IP:/root/
ssh root@NEW_IP "cd /root/agent-workstation && ./setup-agent-workstation.sh"
```

## Troubleshooting

**noVNC not loading:**
```bash
systemctl status agent-xvfb agent-x11vnc agent-novnc
# Restart the chain:
systemctl restart agent-xvfb && sleep 2 && systemctl restart agent-x11vnc && sleep 2 && systemctl restart agent-novnc
```

**Claude Code not responding in Discord:**
```bash
cd /root/claude-code-discord && docker compose logs -f
# Restart:
docker compose down && docker compose up -d
```

**OpenClaw browser automation failing:**
```bash
# Check Playwright is installed
npx playwright install --with-deps chromium
# Check display is running
echo $DISPLAY  # Should be :99
xdpyinfo -display :99  # Should show display info
```

**Out of memory:**
```bash
free -h          # Check RAM + swap
htop             # See per-process usage
# Add more swap if needed:
fallocate -l 8G /swapfile2 && chmod 600 /swapfile2 && mkswap /swapfile2 && swapon /swapfile2
```

**Services won't start after reboot:**
```bash
systemctl enable agent-xvfb agent-desktop agent-x11vnc agent-novnc
systemctl daemon-reload
reboot
```

## File Structure

```
/root/
├── .agent-config/
│   └── config.env              # API keys, tokens (chmod 600)
├── agent-workstation/
│   ├── setup-agent-workstation.sh   # Main setup script
│   ├── services/                    # systemd unit files
│   │   ├── agent-xvfb.service
│   │   ├── agent-desktop.service
│   │   ├── agent-x11vnc.service
│   │   └── agent-novnc.service
│   ├── scripts/
│   │   ├── start-workstation.sh     # tmux launcher
│   │   └── workstation-status.sh    # status checker
│   └── docs/
│       └── WORKSTATION-README.md
├── claude-code-discord/         # Claude Discord bot (Docker)
├── start-workstation.sh         # Copied here by setup
├── workstation-status.sh        # Copied here by setup
├── projects/
│   └── jetlag-recovery/         # Your project repos
└── .vnc/
    └── passwd                   # VNC password file
```

## Security Notes

- Config file at `/root/.agent-config/config.env` is chmod 600 (root only)
- VNC password is stored encrypted in `/root/.vnc/passwd`
- UFW firewall only allows SSH (22) and noVNC (6080)
- Discord bots restricted to your User ID only
- Consider adding nginx with basic auth in front of noVNC for extra security
- Never commit API keys to git repos
