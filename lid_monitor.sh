#!/bin/bash
# Lid Monitor - Sleep/wake based on ambient light (lid closed/open)

echo "Lid Monitor avviato - Chiudi il coperchio per sleep automatico"

DARK_THRESHOLD=50000
LIGHT_THRESHOLD=60000
DARK_COUNT=0
LIGHT_COUNT=0
REQUIRED_DARK=4
REQUIRED_LIGHT=2
WAKE_ON_LIGHT=true
# Display sleep keeps the Mac awake while the lid is closed (battery drain,
# heat risk). It is only required for wake-on-lid-open, so system sleep stays
# the default; set it to true only if you want the wake feature.
USE_DISPLAY_SLEEP=false
# Re-arm the sleep trigger after this many seconds: if the display is woken
# by another input while the lid stays closed, IS_SLEEPING would otherwise
# stay true forever and block any later sleep.
REARM_TIMEOUT=60

IS_SLEEPING=false
SLEEP_TS=0

get_ambient() {
    ioreg -l 2>/dev/null | grep "AmbientBrightness" | head -1 | awk -F'= ' '{print $2}'
}

LAST_LIGHT=$(get_ambient)
echo "Luce attuale: $LAST_LIGHT"

if [ "$WAKE_ON_LIGHT" = true ] && [ "$USE_DISPLAY_SLEEP" = false ]; then
    echo "Nota: wake-on-light richiede USE_DISPLAY_SLEEP=true (lo sleep di sistema ferma lo script)"
fi

while true; do
    LIGHT=$(get_ambient)

    if [ "$IS_SLEEPING" = true ] && [ $((SECONDS - SLEEP_TS)) -ge "$REARM_TIMEOUT" ]; then
        echo "Re-arm del trigger di sleep dopo ${REARM_TIMEOUT}s"
        IS_SLEEPING=false
    fi

    if [ -n "$LIGHT" ] && [ "$LIGHT" -lt "$DARK_THRESHOLD" ]; then
        DARK_COUNT=$((DARK_COUNT + 1))
        LIGHT_COUNT=0
        echo "Buio rilevato ($LIGHT), conteggio: $DARK_COUNT/$REQUIRED_DARK"

        if [ "$DARK_COUNT" -ge "$REQUIRED_DARK" ] && [ "$IS_SLEEPING" = false ]; then
            if [ "$USE_DISPLAY_SLEEP" = true ]; then
                echo "Coperchio chiuso! Display sleep in corso..."
                pmset displaysleepnow
            else
                echo "Coperchio chiuso! System sleep in corso..."
                pmset sleepnow
            fi
            IS_SLEEPING=true
            SLEEP_TS=$SECONDS
        fi
    elif [ -n "$LIGHT" ] && [ "$LIGHT" -gt "$LIGHT_THRESHOLD" ]; then
        LIGHT_COUNT=$((LIGHT_COUNT + 1))
        DARK_COUNT=0
        echo "Luce rilevata ($LIGHT), conteggio: $LIGHT_COUNT/$REQUIRED_LIGHT"

        if [ "$LIGHT_COUNT" -ge "$REQUIRED_LIGHT" ] && [ "$IS_SLEEPING" = true ]; then
            if [ "$WAKE_ON_LIGHT" = true ]; then
                echo "Coperchio aperto! Wake display..."
                caffeinate -u -t 1
            fi
            IS_SLEEPING=false
        fi
    else
        DARK_COUNT=0
        LIGHT_COUNT=0
    fi

    sleep 0.4
done
