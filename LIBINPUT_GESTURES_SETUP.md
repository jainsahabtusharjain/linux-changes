# Libinput-Gestures Setup Guide for Ubuntu 20.04

## Overview

This document describes the complete setup process for `libinput-gestures` on Ubuntu 20.04 (GNOME 3.36) to enable three-finger and four-finger touchpad gestures.

**Date:** December 25, 2025  
**System:** Ubuntu 20.04.6 LTS  
**Desktop Environment:** GNOME Shell 3.36.9  
**Display Server:** X11 (Xorg)

---

## Table of Contents

1. [Why Libinput-Gestures?](#why-libinput-gestures)
2. [Prerequisites](#prerequisites)
3. [Installation](#installation)
4. [Configuration](#configuration)
5. [Permissions Setup](#permissions-setup)
6. [Service Management](#service-management)
7. [Configured Gestures](#configured-gestures)
8. [Troubleshooting](#troubleshooting)
9. [Technical Details](#technical-details)

---

## Why Libinput-Gestures?

### Problem Statement

GNOME 3.36 (Ubuntu 20.04) has **limited built-in gesture support**:
- ✅ Two-finger scrolling
- ✅ Two-finger tap (right-click)
- ✅ Single-finger tap
- ❌ **No three-finger gestures**
- ❌ **No four-finger gestures**
- ❌ **No pinch gestures**
- ❌ **No custom gesture commands**

### Solution

`libinput-gestures` is a community-maintained tool that adds advanced multi-touch gesture support to Linux systems using the `libinput` library.

**Key Features:**
- Three-finger swipe gestures
- Four-finger swipe gestures
- Pinch gestures
- Custom command mapping
- Works on X11/Xorg (our setup)
- Lightweight and reliable

---

## Prerequisites

### System Requirements

- Ubuntu 20.04 or later
- Python 3.8 or later
- X11/Xorg display server (not Wayland)
- Touchpad device

### Required Packages

```bash
# Check if already installed
python3 --version    # Should be 3.8+
which xdotool        # Required for keyboard simulation
which wmctrl         # Required for workspace management
which libinput       # Core input library
```

### Install Missing Dependencies

```bash
sudo apt update
sudo apt install -y wmctrl xdotool libinput-tools
```

**What these packages do:**
- `wmctrl`: Window Manager Control - manages windows and workspaces
- `xdotool`: Simulates keyboard/mouse input for gesture commands
- `libinput-tools`: Command-line tools for libinput

---

## Installation

### Step 1: Clone the Repository

```bash
cd /tmp
git clone https://github.com/bulletmark/libinput-gestures.git
cd libinput-gestures
```

### Step 2: Install

```bash
sudo make install
```

**What this does:**
- Installs `libinput-gestures` to `/usr/bin/libinput-gestures`
- Installs `libinput-gestures-setup` to `/usr/bin/libinput-gestures-setup`
- Creates systemd user service file
- Creates desktop application entry
- Installs default configuration to `/etc/libinput-gestures.conf`

### Step 3: Verify Installation

```bash
which libinput-gestures
libinput-gestures-setup --help
```

---

## Permissions Setup

### Why Permissions Are Needed

Touchpad device files (`/dev/input/event*`) have restricted permissions:

```
/dev/input/event0
Permissions: crw-rw---- (0660)
Owner: root
Group: input
```

This means:
- Only `root` can read/write
- Only members of `input` group can read/write
- Other users get "Permission denied"

### Add User to Input Group

```bash
sudo gpasswd -a $USER input
```

**Important:** You must **log out and log back in** (or reboot) for the group membership to take effect in your session.

### Verify Group Membership

After logging back in:

```bash
groups | grep input
# Should show: input

id -nG | grep input
# Should show: input
```

If you don't see `input`, you haven't logged out/in yet.

---

## Configuration

### Create User Configuration File

```bash
mkdir -p ~/.config
```

### Configuration Location

- **System default:** `/etc/libinput-gestures.conf`
- **User custom:** `~/.config/libinput-gestures.conf` (takes precedence)

### Our Configuration

**File:** `~/.config/libinput-gestures.conf`

```ini
# Custom libinput-gestures configuration
# Three-finger gestures for showing all apps (like Windows key)

# 3-finger swipe UP = Show all apps (Activities overview)
gesture swipe up 3 xdotool key super

# 3-finger swipe DOWN = Show all apps (alternative)
gesture swipe down 3 xdotool key super

# 3-finger swipe LEFT = Go back (Alt+Left)
gesture swipe left 3 xdotool key alt+Left

# 3-finger swipe RIGHT = Go forward (Alt+Right)
gesture swipe right 3 xdotool key alt+Right

# 4-finger swipe UP = Switch to next workspace
gesture swipe up 4 _internal ws_up

# 4-finger swipe DOWN = Switch to previous workspace
gesture swipe down 4 _internal ws_down

# 4-finger pinch IN = Show all apps
gesture pinch in 4 xdotool key super

# 4-finger pinch OUT = Show all apps (alternative)
gesture pinch out 4 xdotool key super
```

### Configuration Syntax

```
gesture <action> <direction> [finger_count] <command>
```

**Actions:**
- `swipe` - Swipe gesture
- `pinch` - Pinch gesture
- `hold` - Hold gesture (libinput 1.19+)

**Directions:**
- `up`, `down`, `left`, `right`
- `left_up`, `left_down`, `right_up`, `right_down`
- `in`, `out`, `clockwise`, `anticlockwise` (for pinch)

**Finger Count:**
- Optional: `3` or `4` (specify exact finger count)
- If omitted: works with any finger count

**Commands:**
- `xdotool key super` - Simulate Windows/Super key
- `xdotool key alt+Left` - Simulate Alt+Left arrow
- `_internal ws_up` - Internal workspace switching (uses wmctrl)

---

## Service Management

### Enable Autostart

```bash
libinput-gestures-setup autostart
```

This creates: `~/.config/autostart/libinput-gestures.desktop`

### Start Service

**Note:** `libinput-gestures` can run in two modes:
1. **Desktop Application** (via autostart) - Recommended
2. **Systemd Service** (via systemd)

**Option 1: Desktop Application (Recommended)**
```bash
libinput-gestures-setup autostart
# Then log out and log back in, or manually start:
libinput-gestures &
```

**Option 2: Systemd Service**
```bash
systemctl --user enable libinput-gestures
systemctl --user start libinput-gestures
```

**Note:** If you see "already running" error with systemd, it means the desktop application is already running. This is fine - both methods work.

### Check Status

```bash
systemctl --user status libinput-gestures
```

**Expected output:**
```
● libinput-gestures.service - Actions gestures on your touchpad using libinput
     Loaded: loaded (/usr/lib/systemd/user/libinput-gestures.service; enabled)
     Active: active (running)
```

### Service Commands

```bash
# Start
systemctl --user start libinput-gestures

# Stop
systemctl --user stop libinput-gestures

# Restart
systemctl --user restart libinput-gestures

# Enable (start on login)
systemctl --user enable libinput-gestures

# Disable
systemctl --user disable libinput-gestures

# View logs
journalctl --user -u libinput-gestures -f
```

---

## Configured Gestures

### Three-Finger Gestures

| Gesture | Action | Command |
|---------|--------|---------|
| Swipe Up | Show all apps | `xdotool key super` |
| Swipe Down | Show all apps | `xdotool key super` |
| Swipe Left | Go back | `xdotool key alt+Left` |
| Swipe Right | Go forward | `xdotool key alt+Right` |

### Four-Finger Gestures

| Gesture | Action | Command |
|---------|--------|---------|
| Swipe Up | Next workspace | `_internal ws_up` |
| Swipe Down | Previous workspace | `_internal ws_down` |
| Pinch In | Show all apps | `xdotool key super` |
| Pinch Out | Show all apps | `xdotool key super` |

### Testing Gestures

1. **3-finger swipe up/down** → Should open GNOME Activities overview
2. **3-finger swipe left/right** → Should navigate browser history (if in browser)
3. **4-finger swipe up/down** → Should switch workspaces
4. **4-finger pinch** → Should open Activities overview

---

## Troubleshooting

### Problem: Service Fails to Start

**Symptoms:**
```
Failed to open /dev/input/event* (Permission denied)
Could not determine touchpad device.
```

**Solution:**
1. Verify you're in `input` group: `groups | grep input`
2. If not, add yourself: `sudo gpasswd -a $USER input`
3. **Log out and log back in** (required!)
4. Restart service: `systemctl --user restart libinput-gestures`

### Problem: Gestures Not Working

**Checklist:**
1. ✅ Service is running: `systemctl --user status libinput-gestures`
2. ✅ User in input group: `groups | grep input`
3. ✅ Configuration file exists: `ls ~/.config/libinput-gestures.conf`
4. ✅ Using X11 (not Wayland): `echo $XDG_SESSION_TYPE` should show `x11`

**Debug Mode:**
```bash
libinput-gestures -d
# Shows device detection and gesture recognition
```

### Problem: Configuration Not Loading

**Check:**
- User config takes precedence: `~/.config/libinput-gestures.conf`
- System config: `/etc/libinput-gestures.conf`
- Restart service after config changes: `systemctl --user restart libinput-gestures`

### Problem: Some Gestures Conflict with GNOME

**Solution:**
- GNOME 3.36 doesn't have native 3/4-finger gestures, so no conflicts
- If upgrading to GNOME 40+, you may need to disable conflicting native gestures

---

## Technical Details

### How It Works

1. **Hardware Detection:**
   - `libinput-gestures` reads from `/dev/input/event*` devices
   - Detects touchpad input events

2. **Gesture Recognition:**
   - Analyzes finger movements (swipes, pinches)
   - Matches patterns to configured gestures

3. **Command Execution:**
   - Executes corresponding command (xdotool, wmctrl, etc.)
   - Commands run in your user session

### Architecture

```
Touchpad → /dev/input/event* → libinput-gestures → Command Execution
                                              ↓
                                    xdotool / wmctrl / custom
```

### Why Two-Finger Tap Works Without Input Group

**GNOME's two-finger tap:**
- Goes through Xorg/display server (privileged)
- Display server has root access to input devices
- Your apps use display server, not direct device access

**libinput-gestures:**
- Accesses `/dev/input/event*` directly
- Runs as regular user
- Needs `input` group membership for permissions

### Service Details

**Service File:** `/usr/lib/systemd/user/libinput-gestures.service`

```ini
[Unit]
Description=Actions gestures on your touchpad using libinput
Documentation=https://github.com/bulletmark/libinput-gestures
PartOf=graphical-session.target
After=graphical-session.target

[Service]
Type=simple
ExecStart=/usr/bin/libinput-gestures

[Install]
WantedBy=graphical-session.target
```

**Key Points:**
- Runs as user service (`systemctl --user`)
- Starts after graphical session
- Runs as your user (not root)

---

## File Locations

| File | Location | Purpose |
|------|----------|---------|
| Binary | `/usr/bin/libinput-gestures` | Main executable |
| Setup script | `/usr/bin/libinput-gestures-setup` | Configuration helper |
| System config | `/etc/libinput-gestures.conf` | Default configuration |
| User config | `~/.config/libinput-gestures.conf` | User customizations |
| Service file | `/usr/lib/systemd/user/libinput-gestures.service` | Systemd service |
| Autostart | `~/.config/autostart/libinput-gestures.desktop` | Desktop autostart |

---

## Useful Commands Reference

```bash
# Installation
cd /tmp && git clone https://github.com/bulletmark/libinput-gestures.git
cd libinput-gestures && sudo make install

# Permissions
sudo gpasswd -a $USER input
# Then: LOG OUT AND LOG BACK IN

# Configuration
nano ~/.config/libinput-gestures.conf

# Service Management
systemctl --user enable libinput-gestures
systemctl --user start libinput-gestures
systemctl --user status libinput-gestures
systemctl --user restart libinput-gestures

# Debugging
libinput-gestures -d
journalctl --user -u libinput-gestures -f

# List devices
libinput list-devices
```

---

## Additional Resources

- **GitHub Repository:** https://github.com/bulletmark/libinput-gestures
- **Documentation:** See `/usr/share/doc/libinput-gestures/README.md`
- **Configuration Examples:** `/etc/libinput-gestures.conf`

---

## Summary

This setup enables three-finger and four-finger touchpad gestures on Ubuntu 20.04 with GNOME 3.36. The key steps are:

1. ✅ Install dependencies (`wmctrl`, `xdotool`)
2. ✅ Install `libinput-gestures` from GitHub
3. ✅ Add user to `input` group
4. ✅ **Log out and log back in** (critical step!)
5. ✅ Configure gestures in `~/.config/libinput-gestures.conf`
6. ✅ Enable and start the service

**Current Status:** ✅ Working  
**Last Verified:** December 25, 2025  
**Running Mode:** Desktop application (via autostart)  
**Input Group:** Active in current session

---

*Document created: December 25, 2025*  
*System: Ubuntu 20.04.6 LTS, GNOME Shell 3.36.9*
