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
USE_DISPLAY_SLEEP=true

IS_SLEEPING=false

get_ambient() {
    ioreg -l 2>/dev/null | grep "AmbientBrightness" | head -1 | awk -F'= ' '{print $2}'
}

LAST_LIGHT=$(get_ambient)
echo "Luce attuale: $LAST_LIGHT"

while true; do
    LIGHT=$(get_ambient)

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
        fi
    elif [ -n "$LIGHT" ] && [ "$LIGHT" -gt "$LIGHT_THRESHOLD" ]; then
        LIGHT_COUNT=$((LIGHT_COUNT + 1))
        DARK_COUNT=0
        echo "Luce rilevata ($LIGHT), conteggio: $LIGHT_COUNT/$REQUIRED_LIGHT"

        if [ "$LIGHT_COUNT" -ge "$REQUIRED_LIGHT" ] && [ "$IS_SLEEPING" = true ] && [ "$WAKE_ON_LIGHT" = true ]; then
            echo "Coperchio aperto! Wake display..."
            caffeinate -u -t 1
            IS_SLEEPING=false
        fi
    else
        DARK_COUNT=0
        LIGHT_COUNT=0
    fi

    sleep 0.4
done
