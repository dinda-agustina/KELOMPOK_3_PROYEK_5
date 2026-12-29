#!/bin/bash

LOG_FILE="/var/log/disk-monitor.log"
INTERVAL=30

while true; do
    TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')
    USAGE=$(df -P / | awk 'NR==2 {gsub("%", "", $5); print $5}')

    if [[ -z "$USAGE" ]]; then
        echo "[$TIMESTAMP] ERROR: Gagal membaca penggunaan disk" >> "$LOG_FILE"
    else
        if (( USAGE <= 65 )); then
            STATUS="NORMAL"
        elif (( USAGE <= 80 )); then
            STATUS="WARNING"
        else
            STATUS="DANGER"
        fi

        echo "[$TIMESTAMP] Mount=/ Usage=${USAGE}% Status=$STATUS" >> "$LOG_FILE"
    fi

    sleep "$INTERVAL"
done
