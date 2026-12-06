#!/bin/bash
# ==============================================================================
# System & Docker Container Health Summary
# Usage: ./stats-pull.sh
# ==============================================================================

HOSTNAME=$(hostname)
UPTIME=$(uptime -p)
LOAD=$(awk '{print $1", "$2", "$3}' /proc/loadavg)

# CPU Temperature (with fallback if sensor isn't exposed)
if [ -f /sys/class/thermal/thermal_zone0/temp ]; then
    RAW_TEMP=$(cat /sys/class/thermal/thermal_zone0/temp)
    TEMP=$(awk "BEGIN {printf \"%.1f°C\", $RAW_TEMP / 1000}")
else
    TEMP="N/A"
fi

# Memory & Root Disk Usage
MEM=$(free -h | awk '/^Mem:/ {printf "%s / %s (%.0f%%)", $3, $2, ($3/$2)*100}')
DISK=$(df -h / | awk 'NR==2 {printf "%s / %s (%s used)", $3, $2, $5}')

echo "========================================"
echo "  HOST TELEMETRY // ${HOSTNAME}"
echo "========================================"
echo "[UPTIME]  ${UPTIME}"
echo "[CPU]     Load: ${LOAD} | Temp: ${TEMP}"
echo "[MEMORY]  ${MEM}"
echo "[DISK /]  ${DISK}"
echo "----------------------------------------"

if command -v docker >/dev/null 2>&1; then
    RUNNING=$(docker ps -q | wc -l)
    STOPPED=$(docker ps -a --filter "status=exited" -q | wc -l)
    echo "[DOCKER]  ${RUNNING} Running / ${STOPPED} Stopped"
    docker ps --format "  ● {{.Names}}\t{{.Status}}" | column -t -s $'\t'
else
    echo "[DOCKER]  Not installed"
fi

echo "========================================"
