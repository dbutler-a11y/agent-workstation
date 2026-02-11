#!/bin/bash
# ============================================================================
# Agent Workstation — Status Check
# ============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

check_service() {
    local name="$1"
    local label="$2"
    if systemctl is-active --quiet "$name" 2>/dev/null; then
        echo -e "  ${GREEN}[running]${NC}  $label"
    else
        echo -e "  ${RED}[stopped]${NC}  $label"
    fi
}

check_process() {
    local pattern="$1"
    local label="$2"
    if pgrep -f "$pattern" &>/dev/null; then
        echo -e "  ${GREEN}[running]${NC}  $label"
    else
        echo -e "  ${RED}[stopped]${NC}  $label"
    fi
}

echo ""
echo -e "${CYAN}${BOLD}Agent Workstation Status${NC}"
echo -e "${CYAN}═══════════════════════════════════════${NC}"
echo ""

echo -e "${BOLD}Services:${NC}"
check_service "agent-xvfb" "Xvfb (virtual display)"
check_service "agent-desktop" "XFCE Desktop"
check_service "agent-x11vnc" "x11vnc (VNC server)"
check_service "agent-novnc" "noVNC (web proxy)"

echo ""
echo -e "${BOLD}Applications:${NC}"
check_process "openclaw" "OpenClaw"
check_process "claude" "Claude Code"

echo ""
echo -e "${BOLD}Docker Containers:${NC}"
if command -v docker &>/dev/null; then
    CONTAINERS=$(docker ps --format "  {{.Names}}: {{.Status}}" 2>/dev/null)
    if [[ -n "$CONTAINERS" ]]; then
        echo "$CONTAINERS"
    else
        echo -e "  ${YELLOW}No containers running${NC}"
    fi
else
    echo -e "  ${RED}Docker not installed${NC}"
fi

echo ""
echo -e "${BOLD}tmux Sessions:${NC}"
SESSIONS=$(tmux list-sessions 2>/dev/null)
if [[ -n "$SESSIONS" ]]; then
    echo "  $SESSIONS"
else
    echo -e "  ${YELLOW}No tmux sessions${NC}"
fi

echo ""
echo -e "${BOLD}System Resources:${NC}"
echo "  CPU:    $(top -bn1 | grep 'Cpu(s)' | awk '{print 100 - $8}' 2>/dev/null || echo 'N/A')% used"
echo "  RAM:    $(free -h | awk '/^Mem:/{printf "%s / %s (%s used)", $3, $2, $3}' 2>/dev/null)"
echo "  Swap:   $(free -h | awk '/^Swap:/{printf "%s / %s", $3, $2}' 2>/dev/null)"
echo "  Disk:   $(df -h / | awk 'NR==2{printf "%s / %s (%s used)", $3, $2, $5}')"

DROPLET_IP=$(curl -s ifconfig.me 2>/dev/null || echo "unknown")
echo ""
echo -e "${BOLD}Access Points:${NC}"
echo "  noVNC:  http://$DROPLET_IP:6080"
echo "  SSH:    ssh root@$DROPLET_IP"
echo ""
