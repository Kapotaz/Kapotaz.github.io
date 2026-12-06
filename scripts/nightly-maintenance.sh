#!/bin/bash
# ==============================================================================
# Nightly Server Maintenance & Telegram Reporter
# Cron Schedule (Daily at 3:00 AM): 0 3 * * * /usr/local/bin/nightly-maintenance.sh
# ==============================================================================

set -euo pipefail

# --- CONFIGURATION ---
BOT_TOKEN="YOUR_TELEGRAM_BOT_TOKEN"
CHAT_ID="YOUR_TELEGRAM_CHAT_ID"
COMPOSE_DIR="/opt/docker-stacks"
STATE_FILE="/var/tmp/maintenance_reboot.flag"
TIMESTAMP=$(date "+%Y-%m-%d %H:%M:%S")

send_telegram() {
    curl -s -X POST "https://api.telegram.org/bot${BOT_TOKEN}/sendMessage" \
        -d chat_id="${CHAT_ID}" \
        -d parse_mode="HTML" \
        --data-urlencode "text=$1" >/dev/null 2>&1
}

# --- 1. OS PACKAGE UPDATES ---
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
UPGRADABLE=$(apt-get -s upgrade | grep -c "^Inst " || true)

if [ "$UPGRADABLE" -gt 0 ]; then
    apt-get upgrade -y -qq && apt-get autoremove -y -qq
    OS_STATUS="Updated ${UPGRADABLE} package(s)."
else
    OS_STATUS="System already up to date."
fi

# --- 2. DOCKER STACK UPDATES ---
UPDATED_APPS=""
for dir in "${COMPOSE_DIR}"/*/; do
    [ -f "${dir}docker-compose.yml" ] || continue
    APP_NAME=$(basename "$dir")
    cd "$dir"
    if docker compose pull -q | grep -q "Downloaded newer image"; then
        docker compose up -d >/dev/null 2>&1
        UPDATED_APPS+="• ${APP_NAME}\n"
    fi
done

APP_STATUS="${UPDATED_APPS:-All containers up to date.}"

# --- 3. CLEANUP ---
docker image prune -f >/dev/null 2>&1

# --- 4. BUILD FINAL REPORT & REBOOT CHECK ---
REPORT="🛠 <b>NIGHTLY MAINTENANCE</b>
🗓 <i>${TIMESTAMP}</i>
➖➖➖➖➖➖➖➖➖➖➖➖

📦 <b>OS Status:</b>
${OS_STATUS}

🐳 <b>Updated Docker Apps:</b>
${APP_STATUS}
➖➖➖➖➖➖➖➖➖➖➖➖
"

if [ -f /var/run/reboot-required ]; then
    REPORT+="⚠️ <b>ACTION:</b> Rebooting server now..."
    send_telegram "$REPORT"
    touch "$STATE_FILE"
    sleep 5
    /sbin/reboot
else
    REPORT+="✅ <b>ACTION:</b> Complete. No reboot needed."
    send_telegram "$REPORT"
fi