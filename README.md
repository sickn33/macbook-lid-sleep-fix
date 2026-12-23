# MacBook Lid Sleep Fix 💤

> **Automatic sleep when closing MacBook lid — workaround for broken Hall sensor**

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

### How It Works

1. Script monitors ambient light levels every 0.4 seconds
2. When light drops below threshold (lid closing = darkness)
3. After ~1.5 seconds of sustained darkness → triggers sleep (system sleep by default)
4. When light returns above threshold (lid opening = brightness) → wakes the display (only when display sleep is enabled)
5. Runs silently in background via LaunchAgent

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

# 2. Copy LaunchAgent
cp com.user.lidmonitor.plist ~/Library/LaunchAgents/

# 3. Load the service
launchctl load ~/Library/LaunchAgents/com.user.lidmonitor.plist
```

## Usage

Once installed, **just close your MacBook lid normally**. The script handles everything automatically.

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
# Default dark threshold (lid closed)
DARK_THRESHOLD=50000

# Default light threshold (lid open)
LIGHT_THRESHOLD=60000

# For dark environments, increase both:
DARK_THRESHOLD=100000
LIGHT_THRESHOLD=110000

# For very bright environments, decrease both:
DARK_THRESHOLD=30000
LIGHT_THRESHOLD=40000
```

### Adjust Response Time

```bash
# Number of dark readings required to sleep (default: 4)
# At 0.4s intervals = ~1.6 seconds
REQUIRED_DARK=4

# Number of light readings required to wake (default: 2)
REQUIRED_LIGHT=2

# For faster response:
REQUIRED_DARK=2
REQUIRED_LIGHT=1

# For more reliability (avoid false triggers):
REQUIRED_DARK=6
REQUIRED_LIGHT=4
```

### Wake Behavior

```bash
# Wake the display when the lid reopens (default: true)
WAKE_ON_LIGHT=true

# Use display sleep instead of system sleep (default: false)
# Only needed for wake-on-open: system sleep stops the script, so it cannot
# detect light return. Display sleep keeps the Mac awake while the lid is
# closed, which drains the battery and can build up heat in a bag.
USE_DISPLAY_SLEEP=true
```

By default the script uses full system sleep (`pmset sleepnow`). Wake-on-open is opt-in: set `USE_DISPLAY_SLEEP=true` (and keep `WAKE_ON_LIGHT=true`). With display sleep (`pmset displaysleepnow`) the Mac keeps running while the lid is closed, so only enable it when you really need the lid-open wake.

### Sleep Re-arm

```bash
# Re-arm the sleep trigger after this many seconds (default: 60)
REARM_TIMEOUT=60
```

If the display is woken by another input (keyboard, trackpad) while the lid stays closed, or if a sleep request is refused, the script re-arms itself after `REARM_TIMEOUT` seconds and will sleep again on the next dark reading.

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

### Mac won't wake when opening lid (Issue #1)

If your Mac doesn't wake when you open the lid after the display has gone to sleep:

1. **Opt in to display sleep: set `USE_DISPLAY_SLEEP=true`** in `~/lid_monitor.sh`. Full system sleep (`pmset sleepnow`) stops the script, so it cannot detect light return to wake the display. Display sleep (`pmset displaysleepnow`) keeps the script running so it can wake on light return. Be aware that with display sleep the Mac stays awake while the lid is closed (battery drain and heat risk), so only enable it if you need wake-on-open.

2. **Make sure `WAKE_ON_LIGHT=true`** in `~/lid_monitor.sh`.

3. **Adjust `LIGHT_THRESHOLD`** if your ambient light sensor reports high values even with the lid open:
   ```bash
   ioreg -l | grep "AmbientBrightness"
   ```
   Set `LIGHT_THRESHOLD` slightly above the value reported with the lid open.

4. **Reduce `REQUIRED_LIGHT`** for faster wake response:
   ```bash
   REQUIRED_LIGHT=1
   ```

5. **If the ambient light sensor is also broken**, wake-on-open won't work. In that case, use an external keyboard keypress or the power button to wake the Mac.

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
- [ ] Support for external displays (clamshell mode)

## License

MIT License - feel free to use, modify, and distribute.

## Keywords

macbook lid not sleeping, macbook won't sleep when closed, hall sensor broken macbook, clamshell sleep not working, macbook lid sensor fix, AppleClamshellState always no, macbook air m1 lid problem, macbook pro lid sensor broken, macos lid close sleep fix, ambient light sensor sleep trigger

---

Made with frustration and determination after Apple wanted $400 to fix a $2 sensor 🙃
