#!/bin/bash
# MacBook Lid Sleep Fix - Uninstaller

echo "🗑️  Uninstalling MacBook Lid Sleep Fix..."

# Stop service
launchctl unload ~/Library/LaunchAgents/com.user.lidmonitor.plist 2>/dev/null || true
echo "✅ Service stopped"

# Remove files
rm -f ~/Library/LaunchAgents/com.user.lidmonitor.plist
rm -f ~/lid_monitor.sh
rm -f /tmp/lid_monitor.log
echo "✅ Files removed"

echo ""
echo "🎉 Uninstallation complete!"
