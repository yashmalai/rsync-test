#!/bin/bash
set -e

if [ $# -ne 1 ]; then
    echo "Usage: $0 /path/to/project"
    exit 1
fi

PROJECT_DIR="$1"
CRON_JOB="*/10 * * * cd $PROJECT_DIR && ./backup.sh >> /var/log/backup.log 2>&1"

# Добавляем в crontab (сохраняем существующие)
(crontab -l 2>/dev/null | grep -v "backup.sh" || true; echo "$CRON_JOB") | crontab -

echo "Cron job added: $CRON_JOB"
echo "Check crontab: crontab -l"
echo "Log: tail -f /var/log/backup.log"