#!/bin/bash
set -e

if [ $# -ne 1 ]; then
    echo "Usage: $0 'YYYY-MM-DD HH:MM:SS'"
    exit 1
fi

TARGET_TIME="$1"
TARGET_DATE=$(date -d "$TARGET_TIME" +%Y%m%d_%H%M%S 2>/dev/null || { echo "Invalid date format"; exit 1; })
CONTAINER="rsync-postgres"

echo "Stopping DB container..."
docker stop $CONTAINER

echo "Finding latest base backup before $TARGET_TIME..."

# Получаем список base_* и сортируем
BASES=$(docker run --rm -v backups:/backups alpine ls /backups | grep '^base_' | sort -r)
CHOSEN_BASE=""

for base in $BASES; do
    base_date="${base#base_}"
    if [[ "$base_date" < "$TARGET_DATE" ]]; then
        CHOSEN_BASE="$base"
        break
    fi
done

if [ -z "$CHOSEN_BASE" ]; then
    echo "No suitable base backup found before $TARGET_TIME"
    exit 1
fi

echo "Using base: $CHOSEN_BASE"

echo "Clearing PG data..."
docker run --rm -v pgdata:/data alpine sh -c "rm -rf /data/* /data/.*"

echo "Restoring base backup..."
docker run --rm -v pgdata:/data -v backups:/backups alpine rsync -a /backups/$CHOSEN_BASE/ /data/

echo "Setting ownership..."
docker run --rm -v pgdata:/data alpine chown -R 999:999 /data

echo "Configuring PITR recovery..."
docker run --rm -v pgdata:/data alpine sh -c "
    cat >> /data/postgresql.conf << EOF
restore_command = 'cp /wal_archive/%f %p'
recovery_target_time = '$TARGET_TIME'
recovery_target_action = 'promote'
EOF
"

echo "Starting DB container for recovery..."
docker start $CONTAINER

echo "Recovery started. Monitor logs: docker logs -f $CONTAINER"
echo "DB will recover WALs until $TARGET_TIME, then promote to normal mode."