# MacBook Lid Sleep Fix 💤

> **Automatic sleep when closing MacBook lid — workaround for broken Hall sensor, with clamshell mode support**

[![macOS](https://img.shields.io/badge/macOS-Ventura%20%7C%20Sonoma%20%7C%20Sequoia-blue)](https://www.apple.com/macos/)
[![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-M1%20%7C%20M2%20%7C%20M3%20%7C%20M4-orange)](https://support.apple.com/en-us/HT211814)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](https://opensource.org/licenses/MIT)

## The Problem

Your MacBook doesn't go to sleep when you close the lid. The screen stays on, the system remains unlocked, and battery drains while in your bag.

**Root cause**: The Hall sensor (magnetic sensor that detects lid closure) is broken or malfunctioning. This is a hardware issue that typically requires expensive top case replacement ($300-500).

### Symptoms

- ❌ Closing the lid doesn't trigger sleep
- ❌ `AppleClamshellState` always shows "No" (open) in IORegistry
- ❌ External magnets don't trigger display sleep
- ❌ Problem persists in Safe Mode and after macOS reinstall

## The Solution

This lightweight script uses the **ambient light sensor** as an alternative trigger. When you close the lid physically, the sensor detects darkness and automatically puts your Mac to sleep.

It also checks for external displays, so **clamshell mode works normally**: if a display is connected, closing the lid keeps the Mac awake instead of putting it to sleep.

### How It Works

1. Script monitors ambient light levels every 0.4 seconds
2. When light drops below threshold (lid closing = darkness)
3. After ~1.5 seconds of sustained darkness, checks for external displays
4. No external display → triggers system sleep
5. External display connected → stays awake in clamshell mode
6. Runs silently in background via LaunchAgent

## Installation

### Quick Install (Recommended)

```bash
# Clone the repository
git clone https://github.com/sickn33/macbook-lid-sleep-fix.git
cd macbook-lid-sleep-fix

# Run installer
./install.sh
```

### Manual Install

```bash
# 1. Copy the script
cp lid_monitor.sh ~/lid_monitor.sh
chmod +x ~/lid_monitor.sh

# 2. Install LaunchAgent (fills in your home path)
sed "s|__HOME__|$HOME|g" com.user.lidmonitor.plist > ~/Library/LaunchAgents/com.user.lidmonitor.plist

# 3. Load the service
launchctl unload ~/Library/LaunchAgents/com.user.lidmonitor.plist 2>/dev/null || true
launchctl load ~/Library/LaunchAgents/com.user.lidmonitor.plist
```

### Updating an Existing Install

Re-run the installer so the updated script is picked up:

```bash
git pull
./install.sh
```

The installer stops the old LaunchAgent before installing the updated script.

## Usage

Once installed, **just close your MacBook lid normally**. The script handles everything automatically.

### Clamshell Mode (External Displays)

When an external display is connected, closing the lid no longer puts the Mac to sleep. This is what lets you use the MacBook in clamshell mode.

The monitor asks macOS's display crossbar whether any external display is attached:

- **No external display** — darkness is treated as a closed lid and the Mac sleeps.
- **External display connected** — darkness is treated as clamshell use and sleep is suppressed.

This uses the kernel's live display map rather than `system_profiler`, because `system_profiler` can report no displays at all when it runs outside the GUI session (for example, from a LaunchAgent or SSH).

While the lid is dark, the display check runs about every 5 seconds. When the last external display is disconnected, the monitor confirms it is gone and then resumes normal lid-close sleeping, typically within about 10 seconds.

Check what the monitor sees at any time:

```bash
~/lid_monitor.sh --status
```

You can also inspect the display crossbar directly:

```bash
ioreg -r -c AppleDisplayConnectionManager -w0 | grep -o '"role"="DCPEXT[0-9]*"'
```

Each match (`DCPEXT0`, `DCPEXT1`, ...) is an attached external display. On Macs without the display crossbar, the monitor falls back to `system_profiler`, where any connection type other than `Internal` is external.

### Verify It's Running

```bash
# Check if service is active
launchctl list | grep lidmonitor

# Watch real-time logs
tail -f /tmp/lid_monitor.log
```

### Temporarily Disable

```bash
launchctl unload ~/Library/LaunchAgents/com.user.lidmonitor.plist
```

### Re-enable

```bash
launchctl load ~/Library/LaunchAgents/com.user.lidmonitor.plist
```

## Configuration

### Adjust Sensitivity

If sleep triggers accidentally in dark rooms, edit `~/lid_monitor.sh`:

```bash
# Default threshold
DARK_THRESHOLD=50000

# For dark environments, increase to:
DARK_THRESHOLD=100000

# For very bright environments, decrease to:
DARK_THRESHOLD=30000
```

### Adjust Response Time

```bash
# Number of dark readings required (default: 4)
# At 0.4s intervals = ~1.6 seconds
REQUIRED_DARK=4

# For faster response:
REQUIRED_DARK=2

# For more reliability (avoid false triggers):
REQUIRED_DARK=6
```

### Adjust Clamshell Detection

While the lid is dark, the script re-checks for external displays every 5 seconds:

```bash
EXTERNAL_RECHECK=5
```

Increase this to reduce display checks; decrease it to notice a disconnected display faster.

After the Mac wakes, it waits before sleeping so external displays have time to be detected:

```bash
WAKE_GRACE=5
```

## Compatibility

| Device                  | Status         |
| ----------------------- | -------------- |
| MacBook Air M1          | ✅ Tested      |
| MacBook Air M2          | ✅ Should work |
| MacBook Pro M1/M2/M3/M4 | ✅ Should work |
| Intel MacBooks          | ⚠️ Untested    |

| macOS Version      | Status        |
| ------------------ | ------------- |
| macOS Ventura (13) | ✅ Compatible |
| macOS Sonoma (14)  | ✅ Compatible |
| macOS Sequoia (15) | ✅ Compatible |
| macOS Tahoe (26)   | ✅ Tested     |

## Troubleshooting

### Script not starting after reboot

```bash
# Reload the LaunchAgent
launchctl unload ~/Library/LaunchAgents/com.user.lidmonitor.plist
launchctl load ~/Library/LaunchAgents/com.user.lidmonitor.plist
```

### False triggers in dark room

Increase `DARK_THRESHOLD` in the script (see Configuration section).

### Check ambient light sensor

```bash
ioreg -l | grep "AmbientBrightness"
```

If this returns nothing, your ambient light sensor may also be broken.

### Mac sleeps even with an external display connected

Run the status check while the display is connected:

```bash
~/lid_monitor.sh --status
```

It should report `External display: yes`. If it does not, check whether the display crossbar sees the monitor:

```bash
ioreg -r -c AppleDisplayConnectionManager -w0 | grep -o '"role"="DCPEXT[0-9]*"'
```

Each match is an attached external display. If this is empty too, macOS is not seeing the monitor as attached — check the cable, hub, or dock.

Note that `system_profiler SPDisplaysDataType` may report no displays at all when run from a background process or SSH session, even though monitors are connected. That is why the monitor uses the kernel's display crossbar instead.

### Mac never sleeps when the lid is closed

Make sure the external display is actually disconnected (or powered off/unplugged). The monitor intentionally keeps the Mac awake while an external display is attached. Check the log:

```bash
tail -f /tmp/lid_monitor.log
```

## How I Diagnosed the Hall Sensor Issue

```bash
# Check clamshell state (should change when lid closes)
ioreg -r -k AppleClamshellState | grep AppleClamshellState

# Monitor lid events in real-time
log stream --predicate 'eventMessage contains "clamshell"' --info

# Check power management logs
pmset -g log | grep "Clamshell Sleep"
```

If `AppleClamshellState` always shows "No" even with lid closed, your Hall sensor is broken.

## Uninstall

```bash
# Stop and remove the service
launchctl unload ~/Library/LaunchAgents/com.user.lidmonitor.plist
rm ~/Library/LaunchAgents/com.user.lidmonitor.plist
rm ~/lid_monitor.sh
```

## Why Not Just Fix the Hardware?

The Hall sensor is embedded in the top case assembly (keyboard + trackpad). Apple charges $300-500 for replacement. Third-party repair shops may fix it for $50-100 if it's just a loose flex cable.

This script is a **free, immediate workaround** while you decide on hardware repair.

## Contributing

Pull requests welcome! Ideas for improvement:

- [ ] Menu bar app with status indicator
- [ ] Preferences UI for threshold adjustment
- [x] Support for external displays (clamshell mode)

## License

MIT License - feel free to use, modify, and distribute.

## Keywords

macbook lid not sleeping, macbook won't sleep when closed, hall sensor broken macbook, clamshell sleep not working, macbook lid sensor fix, AppleClamshellState always no, macbook air m1 lid problem, macbook pro lid sensor broken, macos lid close sleep fix, ambient light sensor sleep trigger

---

Made with frustration and determination after Apple wanted $400 to fix a $2 sensor 🙃
