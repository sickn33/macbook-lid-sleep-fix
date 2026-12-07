#!/bin/bash
# MacBook Lid Sleep Fix - Installer
# https://github.com/sickn33/macbook-lid-sleep-fix

set -e

echo "🔧 Installing MacBook Lid Sleep Fix..."

# Stop any existing service so the updated script is picked up
launchctl unload ~/Library/LaunchAgents/com.user.lidmonitor.plist 2>/dev/null || true

# Copy script
cp lid_monitor.sh ~/lid_monitor.sh
chmod +x ~/lid_monitor.sh
echo "✅ Script installed to ~/lid_monitor.sh"

# Create LaunchAgent with correct home path
mkdir -p ~/Library/LaunchAgents
sed "s|__HOME__|$HOME|g" com.user.lidmonitor.plist > ~/Library/LaunchAgents/com.user.lidmonitor.plist
echo "✅ LaunchAgent installed"

# Load service
launchctl load ~/Library/LaunchAgents/com.user.lidmonitor.plist 2>/dev/null || true

if launchctl list 2>/dev/null | grep -q com.user.lidmonitor; then
    echo "✅ Service started"
else
    echo "⚠️  Could not start the service automatically."
    echo "   Run this from your Terminal:"
    echo "     launchctl load ~/Library/LaunchAgents/com.user.lidmonitor.plist"
fi

echo ""
echo "🎉 Installation complete!"
echo ""
echo "Close your MacBook lid to test. Check logs with:"
echo "  tail -f /tmp/lid_monitor.log"
