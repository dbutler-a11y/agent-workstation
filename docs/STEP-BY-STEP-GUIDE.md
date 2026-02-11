# Remote AI Agent Workstation — Step-by-Step Guide

Follow each phase in order. Check off each step as you go.

---

## Phase 0: Create Discord Server + Bots

**Time: ~10 minutes | Done on: Phone or Computer**

### Step 0.1: Create the Discord Server

1. Open Discord (app or browser)
2. On the left sidebar, tap the **+** icon
3. Select **"Create My Own"**
4. Select **"For me and my friends"**
5. Name it: **Agent Command Center**
6. Tap **Create**

### Step 0.2: Create the Channels

1. In your new server, tap the **+** next to "TEXT CHANNELS"
2. Create these 4 channels (one at a time):
   - `claude-code`
   - `openclaw`
   - `notifications`
   - `browser-logs`
3. You should now see all 4 channels in your sidebar

### Step 0.3: Create Discord Bot #1 (Claude Code Bot)

1. Open your browser and go to: **https://discord.com/developers/applications**
2. Sign in with your Discord account
3. Click **"New Application"** (top right)
4. Name it: **Claude Agent**
5. Click **Create**
6. You're now on the app's General Information page
7. Copy the **Application ID** — paste it somewhere safe (you'll need it later)

**Set up the Bot tab:**

8. Click **"Bot"** in the left sidebar
9. Click **"Reset Token"**
10. Click **"Yes, do it!"**
11. Copy the **Bot Token** — paste it somewhere safe (this is your `CLAUDE_DISCORD_TOKEN`)
12. Scroll down to **"Privileged Gateway Intents"**
13. Toggle ON: **Message Content Intent**
14. Toggle ON: **Server Members Intent**
15. Click **Save Changes**

**Generate the invite link:**

16. Click **"OAuth2"** in the left sidebar
17. Click **"URL Generator"**
18. Under **Scopes**, check: `bot` and `applications.commands`
19. Under **Bot Permissions**, check:
    - Send Messages
    - Read Messages/View Channels
    - Manage Channels
    - Attach Files
    - Read Message History
20. Scroll down and copy the **Generated URL**
21. Paste the URL in your browser
22. Select your **Agent Command Center** server
23. Click **Authorize**
24. The bot is now in your server (it will show offline — that's normal)

### Step 0.4: Create Discord Bot #2 (OpenClaw Bot)

1. Go back to **https://discord.com/developers/applications**
2. Click **"New Application"**
3. Name it: **OpenClaw Agent**
4. Click **Create**
5. Click **"Bot"** in the left sidebar
6. Click **"Reset Token"** → **"Yes, do it!"**
7. Copy the **Bot Token** — save it (this is your `OPENCLAW_DISCORD_TOKEN`)
8. Toggle ON: **Message Content Intent**
9. Toggle ON: **Server Members Intent**
10. Click **Save Changes**
11. Click **"OAuth2"** → **"URL Generator"**
12. Check: `bot` and `applications.commands`
13. Same permissions as before (Send Messages, Read Messages, Manage Channels, Attach Files, Read Message History)
14. Copy the **Generated URL** → open in browser → add to your server → **Authorize**

### Step 0.5: Get Your Discord User ID and Server ID

**Your User ID:**

1. Open Discord Settings (gear icon)
2. Go to **App Settings → Advanced**
3. Toggle ON: **Developer Mode**
4. Go back to your server
5. Right-click **your own name** in the member list
6. Click **"Copy User ID"**
7. Save this — it's your `DISCORD_USER_ID`

**Your Server ID:**

8. Right-click your **server name** (top of the channel list)
9. Click **"Copy Server ID"**
10. Save this — it's your `DISCORD_SERVER_ID`

### Step 0.6: Save All Your Credentials

Write these down or put them in a note on your phone:

```
Anthropic API Key:        ___________________________
Claude Bot Token:         ___________________________
Claude Application ID:    ___________________________
OpenClaw Bot Token:       ___________________________
Discord User ID:          ___________________________
Discord Server ID:        ___________________________
VNC Password (pick one):  ___________________________
GitHub Repo (optional):   ___________________________
```

You'll enter all of these during the setup script.

---

## Phase 1: Create DigitalOcean Droplet

**Time: ~5 minutes | Done on: Phone or Computer**

### Step 1.1: Log In

1. Go to **https://cloud.digitalocean.com**
2. Sign in (or create an account if you don't have one)

### Step 1.2: Create the Droplet

1. Click the green **"Create"** button (top right)
2. Select **"Droplets"**

### Step 1.3: Choose Settings

3. **Region:** Select the closest to you (e.g. NYC1, SFO3)
4. **Image:** Click **Ubuntu** → select **24.04 (LTS) x64**
5. **Size:** Click **"Regular"** (SSD)
   - Select: **$48/mo** — 4 vCPUs, 8 GB RAM, 160 GB SSD
   - (If budget is tight, $24/mo 2vCPU/4GB works but will be slower)
6. **Authentication:**
   - **SSH Key (recommended):** Click "New SSH Key" and paste your public key
     - Don't have one? On your Mac terminal run: `cat ~/.ssh/id_rsa.pub`
     - If that doesn't exist, run: `ssh-keygen -t rsa` then try again
   - **OR Password:** Choose a strong root password
7. **Hostname:** Name it `agent-workstation`
8. Click **"Create Droplet"**

### Step 1.4: Get Your IP Address

9. Wait ~60 seconds for the droplet to spin up
10. Your droplet's **IP address** will appear on the dashboard
11. Copy it — you'll need it for everything below

### Step 1.5: Test SSH Connection

From your Mac terminal:

```bash
ssh root@YOUR_DROPLET_IP
```

- If using SSH key: It should connect immediately
- If using password: Enter the password you set
- You should see an Ubuntu welcome message
- Type `exit` to disconnect (we'll come back)

---

## Phase 2: Upload and Run the Setup Script

**Time: ~15 minutes | Done on: Mac Terminal**

### Step 2.1: Upload the Workstation Files

Open Terminal on your Mac and run:

```bash
scp -r ~/agent-workstation root@YOUR_DROPLET_IP:/root/agent-workstation
```

Replace `YOUR_DROPLET_IP` with your actual IP.

Wait for all files to finish uploading.

### Step 2.2: SSH Into Your Droplet

```bash
ssh root@YOUR_DROPLET_IP
```

### Step 2.3: Run the Setup Script

```bash
cd /root/agent-workstation
chmod +x setup-agent-workstation.sh
./setup-agent-workstation.sh
```

### Step 2.4: Enter Your Credentials When Prompted

The script will ask for each one. Paste them in order:

1. **Anthropic API Key** → paste and press Enter
2. **Claude Discord Bot Token** → paste and press Enter
3. **Claude Application ID** → paste and press Enter
4. **Your Discord User ID** → paste and press Enter
5. **OpenClaw Discord Bot Token** → paste and press Enter
6. **Discord Server ID** → paste and press Enter
7. **VNC Password** → type it (won't show on screen) and press Enter
8. **GitHub repo** → type `dbutler-a11y/jetlag-recovery` (or leave blank and press Enter)

### Step 2.5: Wait for Installation

The script will now:
- Update the system and create swap space
- Install Node.js 22, Docker, and tools
- Install Claude Code CLI
- Install OpenClaw and Playwright browser
- Set up the virtual display, VNC, and noVNC
- Configure the Claude Code Discord bot
- Clone your project repo
- Install and start systemd services

**This takes about 10-15 minutes.** You'll see progress messages the whole time.

### Step 2.6: Verify It Finished

When done, you'll see a summary like:

```
Your Agent Workstation is ready.

  noVNC (viewable browser):  http://123.45.67.89:6080
  Config:                    /root/.agent-config/config.env
  Projects:                  /root/projects/
```

---

## Phase 3: Finish OpenClaw Setup

**Time: ~5 minutes | Done on: SSH (still connected to droplet)**

### Step 3.1: Run OpenClaw Onboarding

```bash
openclaw onboard --install-daemon
```

### Step 3.2: Answer the Prompts

When asked, choose:

1. **LLM Provider:** Select **Anthropic**
2. **API Key:** Paste your Anthropic API key
3. **Channel:** Select **Discord**
4. **Discord Bot Token:** Paste your **OpenClaw bot token** (not the Claude one)
5. **Browser Tool:** Select **Yes / Enable**
6. **Install as daemon:** Select **Yes**

### Step 3.3: Verify OpenClaw is Running

```bash
openclaw --version
systemctl status openclaw 2>/dev/null || echo "Check: openclaw gateway"
```

---

## Phase 4: Start the Claude Code Discord Bot

**Time: ~2 minutes | Done on: SSH**

### Step 4.1: Navigate to the Bot Directory

```bash
cd /root/claude-code-discord
```

### Step 4.2: Start It with Docker

```bash
docker compose up -d
```

### Step 4.3: Check It's Running

```bash
docker compose ps
```

You should see the container listed with status "Up".

### Step 4.4: Check the Logs

```bash
docker compose logs -f
```

Look for a message like "Bot is online" or "Logged in as Claude Agent". Press `Ctrl+C` to stop watching logs.

---

## Phase 5: Test noVNC (Viewable Browser)

**Time: ~2 minutes | Done on: Phone**

### Step 5.1: Open noVNC in Your Phone Browser

1. Open Safari or Chrome on your phone
2. Go to: `http://YOUR_DROPLET_IP:6080`
3. You'll see the noVNC connection page
4. Click **"Connect"**
5. Enter your **VNC password**
6. You should see a Linux desktop (XFCE)

### Step 5.2: If It Doesn't Load

Go back to SSH and run:

```bash
/root/workstation-status.sh
```

If any display services show `[stopped]`, restart them:

```bash
systemctl restart agent-xvfb
sleep 2
systemctl restart agent-desktop
sleep 2
systemctl restart agent-x11vnc
sleep 2
systemctl restart agent-novnc
```

Then try the phone browser again.

---

## Phase 6: Test Discord Bots

**Time: ~5 minutes | Done on: Phone (Discord app)**

### Step 6.1: Test Claude Code Bot

1. Open Discord on your phone
2. Go to your **Agent Command Center** server
3. Go to the `#claude-code` channel
4. Type: `!help`
5. The bot should respond with a list of commands
6. Try: `!chat what files are in the projects directory?`
7. Claude should respond with the file listing

### Step 6.2: Test OpenClaw Bot

1. Go to the `#openclaw` channel
2. Type a message like: `hello, are you online?`
3. OpenClaw should respond
4. Try: `read the file /root/projects/jetlag-recovery/README.md`
5. It should return the file contents

### Step 6.3: Test Browser Automation

1. In `#openclaw`, type: `open chromium and go to google.com`
2. Switch to your phone browser and check `http://YOUR_DROPLET_IP:6080`
3. You should see Chromium opening on the virtual desktop

---

## Phase 7: Launch the Workspace

**Time: ~1 minute | Done on: SSH**

### Step 7.1: Run the Startup Script

```bash
/root/start-workstation.sh
```

This creates a tmux session with 3 panes:
- **Left:** Claude Code CLI
- **Top-right:** OpenClaw gateway logs
- **Bottom-right:** General terminal

### Step 7.2: Navigate tmux

- Switch panes: `Ctrl+B` then arrow key
- Detach (leave running): `Ctrl+B` then `D`
- Reattach later: `tmux attach -t workstation`
- Scroll up: `Ctrl+B` then `[` then arrow keys (press `Q` to exit scroll)

### Step 7.3: Check Everything

```bash
/root/workstation-status.sh
```

All services should show `[running]`.

---

## Phase 8: Daily Usage Cheat Sheet

### From Your Phone (Discord)

| What You Type | What Happens |
|---------------|-------------|
| `!chat fix the pricing page CSS` | Claude Code edits your code |
| `!chat add a new API endpoint for users` | Claude writes new code |
| `!shell git status` | Shows changed files |
| `!shell git add -A && git commit -m "update" && git push` | Commits and pushes |
| `!branch feature/new-page` | Creates and switches to a new branch |
| `!status` | Shows what Claude is working on |

### From Your Phone (OpenClaw in Discord)

| What You Type | What Happens |
|---------------|-------------|
| `go to skool.com and log in` | Opens browser, navigates, logs in |
| `create a new module called "Understanding Credit Reports"` | Navigates Skool and creates it |
| `take a screenshot` | Screenshots the current browser view |
| `read ~/projects/jetlag-recovery/README.md` | Reads a file on the server |

### From Your Phone (Browser)

| URL | What You See |
|-----|-------------|
| `http://YOUR_IP:6080` | Live view of the desktop + browser |

### From SSH

| Command | What It Does |
|---------|-------------|
| `tmux attach -t workstation` | Open the workspace |
| `/root/workstation-status.sh` | Check all services |
| `docker compose -f /root/claude-code-discord/docker-compose.yml logs -f` | Claude bot logs |
| `journalctl -u agent-novnc -f` | noVNC logs |
| `htop` | Live system resource monitor |

---

## Phase 9: Cloning for a Client

### Option A: Snapshot (Fastest — instant deploy)

1. Go to DigitalOcean dashboard
2. Click on your droplet → **Power** → **Power Off**
3. Wait for it to shut down
4. Click **Snapshots** → **Take Snapshot**
5. Name it: `agent-workstation-v1`
6. Wait for snapshot to complete (~5 min)
7. **Power On** your droplet again
8. To deploy for a client: **Create Droplet** → **Snapshots** → select `agent-workstation-v1`
9. SSH into the new droplet and update credentials:

```bash
nano /root/.agent-config/config.env
# Change all API keys and tokens to the client's
systemctl restart agent-*
cd /root/claude-code-discord && docker compose down && docker compose up -d
```

### Option B: Fresh Install from Script (20 min)

1. Create a new droplet (same specs)
2. From your Mac:

```bash
scp -r ~/agent-workstation root@NEW_DROPLET_IP:/root/agent-workstation
ssh root@NEW_DROPLET_IP
cd /root/agent-workstation && ./setup-agent-workstation.sh
```

3. Enter the client's API keys when prompted
4. Complete Phases 3-4 (OpenClaw onboard + Docker bot start)

---

## Troubleshooting

### "Connection refused" on noVNC

```bash
# Check if display services are running
systemctl status agent-xvfb agent-x11vnc agent-novnc

# Restart everything
systemctl restart agent-xvfb && sleep 3 && systemctl restart agent-x11vnc && sleep 3 && systemctl restart agent-novnc

# Check firewall
ufw status  # Port 6080 should show ALLOW
```

### Discord bot not responding

```bash
# Check if container is running
cd /root/claude-code-discord && docker compose ps

# View logs for errors
docker compose logs --tail 50

# Restart
docker compose down && docker compose up -d
```

### "Out of memory" or system is slow

```bash
# Check memory
free -h

# See what's using RAM
htop  # Press M to sort by memory

# Add more swap
fallocate -l 8G /swapfile2
chmod 600 /swapfile2
mkswap /swapfile2
swapon /swapfile2
```

### OpenClaw can't control the browser

```bash
# Make sure DISPLAY is set
export DISPLAY=:99

# Test that the display works
xdpyinfo -display :99

# Reinstall Playwright if needed
npx playwright install --with-deps chromium
```

### Can't SSH into droplet

1. Check you're using the right IP: look at DigitalOcean dashboard
2. Check your SSH key: `ssh -i ~/.ssh/id_rsa root@YOUR_IP`
3. Try from DigitalOcean console: Droplet → **Access** → **Launch Recovery Console**

### Need to start fresh

```bash
# Re-run setup (keeps your config)
cd /root/agent-workstation && ./setup-agent-workstation.sh
# It will ask if you want to use existing config — say yes
```
