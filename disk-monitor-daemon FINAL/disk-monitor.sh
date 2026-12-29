#!/bin/bash

LOG_FILE="${LOG_FILE:-/var/log/disk-monitor.log}"
BACKUP_FILE="${BACKUP_FILE:-${LOG_FILE}.1}"
STATE_FILE="${STATE_FILE:-/run/disk-monitor.status}"

INTERVAL="${INTERVAL:-30}"
MAX_BYTES="${MAX_BYTES:-5000000}"

write_log() {
    local MESSAGE="$1"
    local CURRENT_SIZE=0
    local LINE_SIZE

    if [[ -f "$LOG_FILE" ]]; then
        CURRENT_SIZE=$(stat -c '%s' -- "$LOG_FILE") || return 1
    fi

    LINE_SIZE=$(printf '%s\n' "$MESSAGE" | wc -c)

    if (( LINE_SIZE > MAX_BYTES )); then
        return 1
    fi

    if (( CURRENT_SIZE + LINE_SIZE > MAX_BYTES )); then
        rm -f -- "$BACKUP_FILE" || return 1

        if [[ -f "$LOG_FILE" ]]; then
            mv -- "$LOG_FILE" "$BACKUP_FILE" || return 1
        fi
    fi

    printf '%s\n' "$MESSAGE" >> "$LOG_FILE"
}

send_notification() {
    local COLOR="$1"
    local MESSAGE="$2"
    local OUTPUT

    OUTPUT=$(printf '\033[%sm[DISK MONITOR] %s\033[0m' "$COLOR" "$MESSAGE")

    if command -v wall >/dev/null 2>&1; then
        printf '%s\n' "$OUTPUT" | wall 2>/dev/null || true
    fi

    printf '%s\n' "$OUTPUT"
}

if ! touch "$LOG_FILE"; then
    echo "ERROR: Tidak dapat mengakses file log." >&2
    exit 1
fi

while true; do
    TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

    if ! DF_OUTPUT=$(LC_ALL=C df -P -B1 / 2>/dev/null); then
        write_log "[$TIMESTAMP] ERROR: Gagal membaca data disk."
        sleep "$INTERVAL"
        continue
    fi

    DATA=$(awk 'NR==2 {
        gsub("%", "", $5)
        print $2, $3, $4, $5
    }' <<< "$DF_OUTPUT")

    if [[ -z "$DATA" ]]; then
        write_log "[$TIMESTAMP] ERROR: Data disk tidak tersedia."
        sleep "$INTERVAL"
        continue
    fi

    read -r TOTAL_BYTES USED_BYTES AVAILABLE_BYTES USAGE <<< "$DATA"

    if [[ ! "$TOTAL_BYTES" =~ ^[0-9]+$ ||
          ! "$USED_BYTES" =~ ^[0-9]+$ ||
          ! "$AVAILABLE_BYTES" =~ ^[0-9]+$ ||
          ! "$USAGE" =~ ^[0-9]+$ ]]; then
        write_log "[$TIMESTAMP] ERROR: Data penggunaan disk tidak valid."
        sleep "$INTERVAL"
        continue
    fi

    if [[ -n "${SIMULATE_USAGE:-}" ]]; then
        if [[ "$SIMULATE_USAGE" =~ ^[0-9]{1,3}$ ]] &&
           (( SIMULATE_USAGE <= 100 )); then
            USAGE="$SIMULATE_USAGE"
        else
            echo "ERROR: SIMULATE_USAGE harus berupa angka 0-100." >&2
            exit 1
        fi
    fi

    MB_DATA=$(LC_ALL=C awk \
        -v total="$TOTAL_BYTES" \
        -v used="$USED_BYTES" \
        -v available="$AVAILABLE_BYTES" \
        'BEGIN {
            printf "%.2f %.2f %.2f",
            total / 1000000,
            used / 1000000,
            available / 1000000
        }')

    read -r TOTAL USED AVAILABLE <<< "$MB_DATA"

    if (( USAGE <= 65 )); then
        STATUS="NORMAL"
    elif (( USAGE <= 80 )); then
        STATUS="WARNING"
    else
        STATUS="DANGER"
    fi

    LOG_ENTRY="[$TIMESTAMP] Mount=/ | Total=${TOTAL} MB | Used=${USED} MB | Available=${AVAILABLE} MB | Usage=${USAGE}% | Status=${STATUS}"

    if ! write_log "$LOG_ENTRY"; then
        echo "ERROR: Gagal menulis atau melakukan rotasi log." >&2
    fi

    PREVIOUS_STATUS="NORMAL"

    if [[ -r "$STATE_FILE" ]]; then
        read -r PREVIOUS_STATUS < "$STATE_FILE"
    fi

    printf '%s\n' "$STATUS" > "$STATE_FILE"

    if [[ "$STATUS" != "$PREVIOUS_STATUS" ]]; then
        case "$STATUS" in
            WARNING)
                send_notification "1;33" \
                    "WARNING: Penggunaan disk mencapai ${USAGE}%."
                ;;

            DANGER)
                send_notification "1;31" \
                    "DANGER: Penggunaan disk mencapai ${USAGE}%!"
                ;;

            NORMAL)
                if [[ "$PREVIOUS_STATUS" == "WARNING" ||
                      "$PREVIOUS_STATUS" == "DANGER" ]]; then
                    send_notification "1;32" \
                        "NORMAL: Penggunaan disk kembali ke ${USAGE}%."
                fi
                ;;
        esac
    fi

    sleep "$INTERVAL"
done




