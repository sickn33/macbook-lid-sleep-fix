#!/bin/bash
# Lid Monitor - Sleep when ambient light drops (lid closed), unless an
# external display is connected (clamshell mode).

# --- Configuration ---------------------------------------------------------

# Ambient light below this value is treated as "lid closed / dark".
DARK_THRESHOLD=50000

# Consecutive dark readings required before acting. At POLL_INTERVAL
# seconds each, 4 readings is roughly 1.6 seconds.
REQUIRED_DARK=4
POLL_INTERVAL=0.4

# How often to re-check for an external display while the lid is dark.
# While one is connected the Mac stays awake (clamshell mode).
EXTERNAL_RECHECK=5

# Grace period after the Mac wakes before it may be put back to sleep.
# Gives external displays time to be detected after wake.
WAKE_GRACE=5

# --- Helpers ---------------------------------------------------------------

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $*"
}

get_ambient() {
    local light

    # Fast path: the ambient brightness lives on the framebuffer service.
    # Avoid dumping the whole IORegistry every poll, especially while the
    # Mac runs for hours in clamshell mode.
    light=$(ioreg -r -c IOMobileFramebufferShim -d 0 -w0 2>/dev/null \
        | grep "AmbientBrightness" \
        | head -1 \
        | awk -F'= ' '{print $2}')

    # Fallback for Macs that expose it on a different service (e.g. Intel).
    if [ -z "$light" ]; then
        light=$(ioreg -l -w0 2>/dev/null \
            | grep "AmbientBrightness" \
            | head -1 \
            | awk -F'= ' '{print $2}')
    fi

    echo "$light"
}

# Last system wake time as a Unix timestamp. This keeps the post-wake grace
# period correct even though wall-clock time advances while the Mac sleeps.
get_wake_time() {
    local wake
    wake=$(sysctl -n kern.waketime 2>/dev/null \
        | awk '/sec =/ {gsub(/,/, "", $4); print $4; exit}')

    if [ -n "$wake" ] && [ "$wake" -gt 0 ] 2>/dev/null; then
        echo "$wake"
    else
        # Unknown wake time: don't block sleeping indefinitely.
        echo 0
    fi
}

# Return 0 when a display other than the built-in panel is connected.
has_external_display() {
    local mapping json connections

    # Preferred: the display crossbar keeps a live map of attached external
    # displays (roles like DCPEXT0, DCPEXT1). This works from a background
    # LaunchAgent, where system_profiler may not reach the window server and
    # can report no displays at all even when monitors are connected.
    mapping=$(ioreg -r -c AppleDisplayConnectionManager -w0 2>/dev/null)
    if [ -n "$mapping" ]; then
        printf '%s\n' "$mapping" | grep -q '"role"="DCPEXT'
        return $?
    fi

    # Fallback for hardware without the display crossbar: ask the window
    # server. macOS reports built-in panels with the connection type
    # "spdisplays_internal"; anything else is an external display.
    json=$(system_profiler -json SPDisplaysDataType 2>/dev/null) || return 1

    connections=$(printf '%s\n' "$json" \
        | grep -o '"spdisplays_connection_type"[[:space:]]*:[[:space:]]*"[^"]*"')

    [ -n "$connections" ] || return 1

    printf '%s\n' "$connections" | grep -vq '"spdisplays_internal"'
}

# --- Diagnostics -----------------------------------------------------------

case "${1:-}" in
    --status|--check)
        LIGHT=$(get_ambient)
        echo "Ambient brightness: ${LIGHT:-unknown} (sleep threshold: $DARK_THRESHOLD)"

        if has_external_display; then
            echo "External display: yes (lid-close sleep is suppressed in clamshell mode)"
        else
            echo "External display: no (lid-close darkness will sleep the Mac)"
        fi
        exit 0
        ;;
    --help|-h)
        echo "Usage: $0 [--status]"
        echo "  --status   Print the current ambient light reading and display state"
        exit 0
        ;;
esac

# --- Main loop -------------------------------------------------------------

LAST_EXTERNAL_CHECK=0
EXTERNAL_ACTIVE=0
DARK_COUNT=0

log "Lid Monitor started - close the lid to sleep automatically"

LAST_LIGHT=$(get_ambient)
log "Current ambient light: ${LAST_LIGHT:-unknown}"

while true; do
    LIGHT=$(get_ambient)
    NOW=$(date +%s)

    if [ -n "$LIGHT" ] && [ "$LIGHT" -lt "$DARK_THRESHOLD" ]; then
        DARK_COUNT=$((DARK_COUNT + 1))

        if [ "$DARK_COUNT" -ge "$REQUIRED_DARK" ]; then
            WAKE_TIME=$(get_wake_time)

            if [ $((NOW - WAKE_TIME)) -lt "$WAKE_GRACE" ]; then
                # Just woke up. Wait for external displays to be enumerated.
                DARK_COUNT=0
            elif [ $((NOW - LAST_EXTERNAL_CHECK)) -lt "$EXTERNAL_RECHECK" ]; then
                # The crossbar query is cheap, but polling it only every few
                # seconds is plenty for display hot-plug events.
                DARK_COUNT=0
            else
                LAST_EXTERNAL_CHECK=$NOW

                if has_external_display; then
                    if [ "$EXTERNAL_ACTIVE" -eq 0 ]; then
                        log "Darkness detected, but an external display is connected - staying awake in clamshell mode"
                        EXTERNAL_ACTIVE=1
                    fi
                    DARK_COUNT=0
                elif [ "$EXTERNAL_ACTIVE" -eq 1 ]; then
                    # Confirm the display is really gone before sleeping, so a
                    # brief renegotiation does not put the Mac to sleep.
                    log "External display no longer detected - confirming before sleeping"
                    EXTERNAL_ACTIVE=0
                    DARK_COUNT=0
                else
                    log "Lid closed with no external display - sleeping"
                    pmset sleepnow
                    exit 0
                fi
            fi
        fi
    else
        if [ "$DARK_COUNT" -gt 0 ] || [ "$EXTERNAL_ACTIVE" -eq 1 ]; then
            log "Light is back (${LIGHT:-unknown}) - resetting"
        fi
        DARK_COUNT=0
        EXTERNAL_ACTIVE=0
        # Let the next dark period check for displays immediately.
        LAST_EXTERNAL_CHECK=0
    fi

    sleep "$POLL_INTERVAL"
done
