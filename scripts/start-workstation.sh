#!/bin/bash
# ============================================================================
# Agent Workstation — tmux Session Launcher
# ============================================================================
# Creates a 3-pane tmux session:
#   Pane 0 (left):         Claude Code CLI
#   Pane 1 (top-right):    OpenClaw gateway
#   Pane 2 (bottom-right): General terminal
# ============================================================================

SESSION="workstation"

# Load config for API key
if [[ -f /root/.agent-config/config.env ]]; then
    source /root/.agent-config/config.env
    export ANTHROPIC_API_KEY
fi

export DISPLAY=:99

# Kill existing session if present
tmux has-session -t "$SESSION" 2>/dev/null && tmux kill-session -t "$SESSION"

# Create session with Claude Code in first pane
tmux new-session -d -s "$SESSION" -n main

# Pane 0: Claude Code
tmux send-keys -t "$SESSION:main" "export ANTHROPIC_API_KEY=\"$ANTHROPIC_API_KEY\" && cd /root/projects && clear && echo '=== Claude Code ===' && claude" Enter

# Split right for OpenClaw
tmux split-window -h -t "$SESSION:main"
tmux send-keys -t "$SESSION:main.1" "clear && echo '=== OpenClaw Gateway ===' && openclaw gateway 2>&1 || echo 'OpenClaw not configured yet — run: openclaw onboard'" Enter

# Split bottom-right for general terminal
tmux split-window -v -t "$SESSION:main.1"
tmux send-keys -t "$SESSION:main.2" "cd /root/projects && clear && echo '=== Terminal ===' && echo '' && echo 'Workstation is running.' && echo '  noVNC: http://'\$(curl -s ifconfig.me)':6080' && echo '  Status: /root/workstation-status.sh' && echo ''" Enter

# Focus on Claude Code pane
tmux select-pane -t "$SESSION:main.0"

echo "Workstation started!"
echo "  Attach: tmux attach -t $SESSION"
echo "  noVNC:  http://$(curl -s ifconfig.me 2>/dev/null || echo '<IP>'):6080"

# Attach if running interactively
if [[ -t 0 ]]; then
    tmux attach -t "$SESSION"
fi
