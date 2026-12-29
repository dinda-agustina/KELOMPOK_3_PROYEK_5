#!/bin/bash

LOG_FILE="/var/log/disk-monitor.log"
INTERVAL=30

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
RESET='\033[0m'

while true; do
    TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')
    USAGE=$(df -P / | awk 'NR==2 {gsub("%", "", $5); print $5}')

    if [[ -z "$USAGE" ]]; then
        echo "[$TIMESTAMP] ERROR: Gagal membaca penggunaan disk" >> "$LOG_FILE"
    else
        if (( USAGE <= 65 )); then
            STATUS="${GREEN}NORMAL${RESET}"
        elif (( USAGE <= 80 )); then
            STATUS="${YELLOW}WARNING${RESET}"
        else
            STATUS="${RED}DANGER${RESET}"
        fi

        echo -e "[$TIMESTAMP] Mount=/ Usage=${USAGE}% Status=$STATUS" >> "$LOG_FILE"
    fi

    sleep "$INTERVAL"
done
