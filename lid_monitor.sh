#!/bin/bash
# Lid Monitor - Sleep when ambient light drops (lid closed)

echo "Lid Monitor avviato - Chiudi il coperchio per sleep automatico"

DARK_THRESHOLD=50000
DARK_COUNT=0
REQUIRED_DARK=4

get_ambient() {
    ioreg -l 2>/dev/null | grep "AmbientBrightness" | head -1 | awk -F'= ' '{print $2}'
}

LAST_LIGHT=$(get_ambient)
echo "Luce attuale: $LAST_LIGHT"

while true; do
    LIGHT=$(get_ambient)
    
    if [ -n "$LIGHT" ] && [ "$LIGHT" -lt "$DARK_THRESHOLD" ]; then
        DARK_COUNT=$((DARK_COUNT + 1))
        echo "Buio rilevato ($LIGHT), conteggio: $DARK_COUNT/$REQUIRED_DARK"
        
        if [ "$DARK_COUNT" -ge "$REQUIRED_DARK" ]; then
            echo "Coperchio chiuso! Sleep in corso..."
            pmset sleepnow
            exit 0
        fi
    else
        if [ "$DARK_COUNT" -gt 0 ]; then
            echo "Luce tornata ($LIGHT), reset conteggio"
        fi
        DARK_COUNT=0
    fi
    
    sleep 0.4
done
