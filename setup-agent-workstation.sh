#!/bin/bash
set -euo pipefail

# ============================================================================
# Remote AI Agent Workstation — One-Command Setup
# ============================================================================
# Run on a fresh Ubuntu 24.04 DigitalOcean Droplet (4 vCPU / 8GB RAM recommended)
#
# Usage:
#   chmod +x setup-agent-workstation.sh
#   ./setup-agent-workstation.sh
#
# Prerequisites (do these BEFORE running this script):
#   1. Create a Discord server with channels: #claude-code, #openclaw, #notifications
#   2. Create two Discord bots and save their tokens
#   3. Have your Claude Max account ready (no API key needed!)
#   4. Know your Discord User ID AND your partner's (if applicable)
# ============================================================================

CONFIG_DIR="/root/.agent-config"
CONFIG_FILE="$CONFIG_DIR/config.env"
LOG_FILE="/var/log/agent-workstation-setup.log"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

log() { echo -e "${GREEN}[$(date '+%H:%M:%S')]${NC} $1" | tee -a "$LOG_FILE"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1" | tee -a "$LOG_FILE"; }
err() { echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"; exit 1; }
header() { echo -e "\n${CYAN}${BOLD}═══════════════════════════════════════════════════${NC}"; echo -e "${CYAN}${BOLD}  $1${NC}"; echo -e "${CYAN}${BOLD}═══════════════════════════════════════════════════${NC}\n"; }

# ============================================================================
# Pre-flight checks
# ============================================================================
preflight() {
    header "Pre-flight Checks"

    if [[ $EUID -ne 0 ]]; then
        err "This script must be run as root. Use: sudo ./setup-agent-workstation.sh"
    fi

    if ! grep -q "Ubuntu" /etc/os-release 2>/dev/null; then
        warn "This script is designed for Ubuntu 24.04. Proceed with caution on other distros."
    fi

    TOTAL_MEM=$(free -m | awk '/^Mem:/{print $2}')
    if [[ $TOTAL_MEM -lt 3500 ]]; then
        warn "Only ${TOTAL_MEM}MB RAM detected. 8GB recommended. Performance may suffer."
    fi

    log "System: $(lsb_release -ds 2>/dev/null || cat /etc/os-release | head -1)"
    log "RAM: ${TOTAL_MEM}MB | CPUs: $(nproc) | Disk: $(df -h / | awk 'NR==2{print $4}') free"
}

# ============================================================================
# Collect credentials interactively
# ============================================================================
collect_credentials() {
    header "Credential Setup"

    mkdir -p "$CONFIG_DIR"
    chmod 700 "$CONFIG_DIR"

    if [[ -f "$CONFIG_FILE" ]]; then
        echo -e "${YELLOW}Existing config found at $CONFIG_FILE${NC}"
        read -rp "Use existing config? (y/n): " use_existing
        if [[ "$use_existing" == "y" ]]; then
            source "$CONFIG_FILE"
            log "Loaded existing config"
            return
        fi
    fi

    echo -e "${BOLD}Enter your credentials (they'll be saved to $CONFIG_FILE):${NC}\n"

    echo -e "${CYAN}NOTE: No Anthropic API key needed — Claude Code will use your Max plan.${NC}"
    echo -e "${CYAN}You'll run 'claude login' after setup to authenticate.${NC}\n"

    echo -e "${BOLD}Claude Code Discord Bot:${NC}"
    read -rp "  Discord Bot Token: " CLAUDE_DISCORD_TOKEN
    read -rp "  Application ID: " CLAUDE_APPLICATION_ID
    read -rp "  Your Discord User ID: " DISCORD_USER_ID

    echo ""
    echo -e "${BOLD}Partner Access (optional):${NC}"
    read -rp "  Partner's Discord User ID [leave blank to skip]: " PARTNER_USER_ID

    echo ""
    echo -e "${BOLD}OpenClaw Discord Bot:${NC}"
    read -rp "  Discord Bot Token: " OPENCLAW_DISCORD_TOKEN
    read -rp "  Discord Server ID: " DISCORD_SERVER_ID

    echo ""
    read -rsp "VNC Password (for viewing browser from phone): " VNC_PASSWORD
    echo ""
    [[ -z "$VNC_PASSWORD" ]] && err "VNC password is required"

    echo ""
    read -rp "GitHub repo to clone (e.g. user/repo) [leave blank to skip]: " GITHUB_REPO

    # Build authorized user list (you + partner)
    ALLOWED_USERS="$DISCORD_USER_ID"
    if [[ -n "${PARTNER_USER_ID:-}" ]]; then
        ALLOWED_USERS="$DISCORD_USER_ID,$PARTNER_USER_ID"
    fi

    # Save config
    cat > "$CONFIG_FILE" <<CONF
# Agent Workstation Config — generated $(date)
# NOTE: No API key — using Claude Max plan via 'claude login'
CLAUDE_DISCORD_TOKEN="$CLAUDE_DISCORD_TOKEN"
CLAUDE_APPLICATION_ID="$CLAUDE_APPLICATION_ID"
DISCORD_USER_ID="$DISCORD_USER_ID"
PARTNER_USER_ID="$PARTNER_USER_ID"
ALLOWED_USERS="$ALLOWED_USERS"
OPENCLAW_DISCORD_TOKEN="$OPENCLAW_DISCORD_TOKEN"
DISCORD_SERVER_ID="$DISCORD_SERVER_ID"
VNC_PASSWORD="$VNC_PASSWORD"
GITHUB_REPO="$GITHUB_REPO"
CONF
    chmod 600 "$CONFIG_FILE"
    log "Config saved to $CONFIG_FILE"
}

# ============================================================================
# Phase 2: Base System Setup
# ============================================================================
setup_base_system() {
    header "Phase 2: Base System Setup"

    log "Updating system packages..."
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq
    apt-get upgrade -y -qq

    # Swap (prevents OOM kills under load)
    if [[ ! -f /swapfile ]]; then
        log "Creating 4GB swap..."
        fallocate -l 4G /swapfile
        chmod 600 /swapfile
        mkswap /swapfile
        swapon /swapfile
        if ! grep -q '/swapfile' /etc/fstab; then
            echo '/swapfile none swap sw 0 0' >> /etc/fstab
        fi
        log "Swap enabled"
    else
        log "Swap already exists, skipping"
    fi

    # Node.js 22
    if ! command -v node &>/dev/null || [[ "$(node -v | cut -d. -f1 | tr -d v)" -lt 22 ]]; then
        log "Installing Node.js 22..."
        curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
        apt-get install -y -qq nodejs
    else
        log "Node.js $(node -v) already installed"
    fi

    # Essential tools
    log "Installing essential packages..."
    apt-get install -y -qq git tmux curl wget unzip build-essential jq htop

    # Docker
    if ! command -v docker &>/dev/null; then
        log "Installing Docker..."
        curl -fsSL https://get.docker.com | sh
    else
        log "Docker $(docker --version | awk '{print $3}') already installed"
    fi

    # Firewall
    log "Configuring firewall..."
    ufw allow 22/tcp    # SSH
    ufw allow 6080/tcp  # noVNC
    ufw --force enable

    log "Base system setup complete"
}

# ============================================================================
# Phase 3: Install Claude Code (Max Plan — no API key)
# ============================================================================
install_claude_code() {
    header "Phase 3: Install Claude Code (Max Plan)"

    if command -v claude &>/dev/null; then
        log "Claude Code already installed: $(claude --version 2>/dev/null || echo 'unknown version')"
    else
        log "Installing Claude Code..."
        npm install -g @anthropic-ai/claude-code
        log "Claude Code installed: $(claude --version 2>/dev/null || echo 'installed')"
    fi

    # Install pm2 for process management (replaces Docker for the bot)
    if ! command -v pm2 &>/dev/null; then
        log "Installing pm2 for process management..."
        npm install -g pm2
    fi

    # Remove any old API key from environment (we use Max plan now)
    sed -i '/ANTHROPIC_API_KEY/d' /root/.bashrc 2>/dev/null || true
    unset ANTHROPIC_API_KEY 2>/dev/null || true

    log "Claude Code installed — run 'claude login' after setup to authenticate with Max plan"
}

# ============================================================================
# Phase 4: Install OpenClaw
# ============================================================================
install_openclaw() {
    header "Phase 4: Install OpenClaw"

    if command -v openclaw &>/dev/null; then
        log "OpenClaw already installed"
    else
        log "Installing OpenClaw..."
        curl -fsSL https://openclaw.ai/install.sh | bash
        log "OpenClaw installed"
    fi

    # Install Playwright + Chromium for browser automation
    log "Installing Playwright with Chromium..."
    npx -y playwright install --with-deps chromium

    # Write OpenClaw config for Discord channel
    log "OpenClaw installed. You'll need to run 'openclaw onboard' manually to complete setup."
    log "  - LLM Provider: Anthropic"
    log "  - API Key: (already saved in config)"
    log "  - Channel: Discord (use OpenClaw bot token)"
    log "  - Browser: Enable Playwright"
    log "  - Daemon: Yes"
}

# ============================================================================
# Phase 5: Viewable Browser (noVNC)
# ============================================================================
setup_novnc() {
    header "Phase 5: Viewable Browser (noVNC)"

    log "Installing display server, VNC, and desktop environment..."
    apt-get install -y -qq xvfb x11vnc xfce4 xfce4-goodies dbus-x11

    # Install Chromium
    if ! command -v chromium-browser &>/dev/null && ! command -v chromium &>/dev/null; then
        apt-get install -y -qq chromium-browser 2>/dev/null || apt-get install -y -qq chromium
    fi

    # Install noVNC
    if [[ ! -d /opt/noVNC ]]; then
        log "Installing noVNC..."
        git clone --depth 1 https://github.com/novnc/noVNC.git /opt/noVNC
        git clone --depth 1 https://github.com/novnc/websockify.git /opt/noVNC/utils/websockify
    else
        log "noVNC already installed"
    fi

    # Store VNC password
    mkdir -p /root/.vnc
    x11vnc -storepasswd "$VNC_PASSWORD" /root/.vnc/passwd

    log "noVNC setup complete. Access at http://<DROPLET_IP>:6080"
}

# ============================================================================
# Phase 6: Claude Code Discord Bot (Max Plan + Multi-User via pm2)
# ============================================================================
setup_claude_discord_bot() {
    header "Phase 6: Claude Code Discord Bot (Max Plan)"

    if [[ -z "${CLAUDE_DISCORD_TOKEN:-}" ]]; then
        warn "No Claude Discord bot token provided, skipping bot setup"
        return
    fi

    BOTDIR="/root/claude-code-discord"

    if [[ ! -d "$BOTDIR" ]]; then
        log "Cloning claude-code-discord bot..."
        git clone https://github.com/zebbern/claude-code-discord.git "$BOTDIR"
    else
        log "Bot repo already exists, pulling latest..."
        git -C "$BOTDIR" pull --ff-only 2>/dev/null || true
    fi

    # Install bot dependencies (running directly, not in Docker)
    log "Installing bot dependencies..."
    cd "$BOTDIR" && npm install
    cd /root

    # Write .env — NO API key, Claude CLI uses Max plan auth
    cat > "$BOTDIR/.env" <<ENV
DISCORD_TOKEN=$CLAUDE_DISCORD_TOKEN
APPLICATION_ID=$CLAUDE_APPLICATION_ID
USER_ID=$ALLOWED_USERS
WORK_DIR=/root/projects
ENV
    chmod 600 "$BOTDIR/.env"

    # Create pm2 ecosystem file for auto-restart and boot persistence
    cat > "$BOTDIR/ecosystem.config.js" <<'ECOSYSTEM'
module.exports = {
  apps: [{
    name: 'claude-discord',
    script: 'index.js',
    cwd: '/root/claude-code-discord',
    restart_delay: 5000,
    max_restarts: 10,
    env: {
      NODE_ENV: 'production'
    }
  }]
};
ECOSYSTEM

    log "Claude Discord bot configured at $BOTDIR"
    log "Authorized users: $ALLOWED_USERS"
    if [[ -n "${PARTNER_USER_ID:-}" ]]; then
        log "Partner access ENABLED (ID: $PARTNER_USER_ID)"
    fi
    log "Start with: cd $BOTDIR && pm2 start ecosystem.config.js"
}

# ============================================================================
# Phase 7: OpenClaw Discord Config
# ============================================================================
setup_openclaw_discord() {
    header "Phase 7: OpenClaw Discord Config"

    if [[ -z "${OPENCLAW_DISCORD_TOKEN:-}" ]]; then
        warn "No OpenClaw Discord bot token provided, skipping"
        return
    fi

    log "OpenClaw Discord integration notes:"
    log "  Run: openclaw config"
    log "  Set bot token: $OPENCLAW_DISCORD_TOKEN"
    log "  Set server ID: $DISCORD_SERVER_ID"
    log "  Set allowed users: $ALLOWED_USERS"
    log "  Enable Message Content Intent in Discord Developer Portal"
    if [[ -n "${PARTNER_USER_ID:-}" ]]; then
        log "  Add partner (ID: $PARTNER_USER_ID) as allowed user in OpenClaw config"
    fi
}

# ============================================================================
# Phase 8: Clone Projects
# ============================================================================
clone_projects() {
    header "Phase 8: Clone Projects"

    mkdir -p /root/projects

    if [[ -n "${GITHUB_REPO:-}" ]]; then
        REPO_NAME=$(basename "$GITHUB_REPO" .git)
        REPO_DIR="/root/projects/$REPO_NAME"

        if [[ ! -d "$REPO_DIR" ]]; then
            log "Cloning $GITHUB_REPO..."
            git clone "https://github.com/$GITHUB_REPO.git" "$REPO_DIR" || warn "Clone failed — check repo URL and access"
        else
            log "Repo $REPO_NAME already exists at $REPO_DIR"
        fi
    else
        log "No GitHub repo specified, skipping clone"
    fi

    log "Project directory ready at /root/projects/"
}

# ============================================================================
# Phase 9: Install systemd services & startup script
# ============================================================================
install_services() {
    header "Phase 9: Systemd Services & Startup Script"

    SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

    # Copy systemd service files
    if [[ -d "$SCRIPT_DIR/services" ]]; then
        log "Installing systemd services..."
        cp "$SCRIPT_DIR/services/"*.service /etc/systemd/system/ 2>/dev/null || true

        # Substitute VNC password in x11vnc service
        sed -i "s|__VNC_PASSWORD__|$VNC_PASSWORD|g" /etc/systemd/system/agent-x11vnc.service 2>/dev/null || true

        systemctl daemon-reload

        # Enable services
        for svc in agent-xvfb agent-x11vnc agent-novnc agent-desktop; do
            if [[ -f "/etc/systemd/system/${svc}.service" ]]; then
                systemctl enable "$svc"
                systemctl start "$svc" || warn "Failed to start $svc"
                log "  Enabled: $svc"
            fi
        done
    else
        warn "No services/ directory found — copy service files manually"
    fi

    # Copy startup script
    if [[ -f "$SCRIPT_DIR/scripts/start-workstation.sh" ]]; then
        cp "$SCRIPT_DIR/scripts/start-workstation.sh" /root/start-workstation.sh
        chmod +x /root/start-workstation.sh
        log "Startup script installed at /root/start-workstation.sh"
    fi

    # Copy status script
    if [[ -f "$SCRIPT_DIR/scripts/workstation-status.sh" ]]; then
        cp "$SCRIPT_DIR/scripts/workstation-status.sh" /root/workstation-status.sh
        chmod +x /root/workstation-status.sh
        log "Status script installed at /root/workstation-status.sh"
    fi
}

# ============================================================================
# Final summary
# ============================================================================
print_summary() {
    DROPLET_IP=$(curl -s ifconfig.me 2>/dev/null || echo "<DROPLET_IP>")

    header "Setup Complete!"

    echo -e "${BOLD}Your Agent Workstation is ready.${NC}\n"
    echo -e "  noVNC (viewable browser):  ${CYAN}http://$DROPLET_IP:6080${NC}"
    echo -e "  VNC Password:              (saved in /root/.vnc/passwd)"
    echo -e "  Config:                    $CONFIG_FILE"
    echo -e "  Projects:                  /root/projects/"
    echo ""
    echo -e "${BOLD}REQUIRED — Authenticate Claude Max (do this now):${NC}"
    echo -e "  ${CYAN}claude login${NC}"
    echo "  This opens a URL — paste it in your browser, sign in with your Max account."
    echo "  Once authenticated, Claude Code uses your Max plan (no API charges)."
    echo ""
    echo -e "${BOLD}Next steps:${NC}"
    echo "  1. Run 'claude login' to authenticate with your Max plan"
    echo "  2. Run 'openclaw onboard --install-daemon' to finish OpenClaw setup"
    echo "  3. Start the Discord bot:"
    echo "     cd /root/claude-code-discord && pm2 start ecosystem.config.js"
    echo "     pm2 save && pm2 startup"
    echo "  4. Run '/root/start-workstation.sh' to launch tmux workspace"
    echo "  5. Open Discord and test both bots"
    echo "  6. Open http://$DROPLET_IP:6080 from your phone to view browser"
    echo ""
    if [[ -n "${PARTNER_USER_ID:-}" ]]; then
        echo -e "${BOLD}Partner Access:${NC}"
        echo "  Your partner (ID: $PARTNER_USER_ID) can use the bot in any channel it has access to."
        echo "  Create a private channel, add the bot + your partner, and they can build directly"
        echo "  on this machine. All changes land in /root/projects/."
        echo ""
    fi
    echo -e "${BOLD}Quick commands:${NC}"
    echo "  pm2 status                     — Check bot status"
    echo "  pm2 logs claude-discord        — View bot logs"
    echo "  pm2 restart claude-discord     — Restart the bot"
    echo "  /root/start-workstation.sh     — Launch tmux workspace"
    echo "  /root/workstation-status.sh    — Check all service status"
    echo "  tmux attach -t workstation     — Reconnect to workspace"
    echo ""
    log "Setup log saved to $LOG_FILE"
}

# ============================================================================
# Main
# ============================================================================
main() {
    echo ""
    echo -e "${CYAN}${BOLD}╔══════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}${BOLD}║     Remote AI Agent Workstation — Setup Script       ║${NC}"
    echo -e "${CYAN}${BOLD}║     Claude Code + OpenClaw + Discord Control         ║${NC}"
    echo -e "${CYAN}${BOLD}╚══════════════════════════════════════════════════════╝${NC}"
    echo ""

    mkdir -p "$(dirname "$LOG_FILE")"
    echo "Setup started: $(date)" > "$LOG_FILE"

    preflight
    collect_credentials
    source "$CONFIG_FILE"
    setup_base_system
    install_claude_code
    install_openclaw
    setup_novnc
    setup_claude_discord_bot
    setup_openclaw_discord
    clone_projects
    install_services
    print_summary
}

main "$@"
