#!/bin/bash
set -e

CONTAINER="rsync-postgres"
DATE=$(date +%Y%m%d_%H%M%S)
BACKUP_DIR="base_$DATE"
PREV_DIR="base_last"

echo "Starting incremental backup at $DATE..."

# Проверяем наличие предыдущего бэкапа
HAS_PREV=$(docker run --rm -v backups:/backups alpine test -d /backups/$PREV_DIR && echo "yes" || echo "no")
if [ "$HAS_PREV" = "yes" ]; then
    LINK_OPT="--link-dest=/backups/$PREV_DIR"
else
    LINK_OPT=""
fi

# Создаём директорию бэкапа
docker run --rm -v backups:/backups alpine mkdir -p /backups/$BACKUP_DIR

# Начинаем бэкап в БД (pg_start_backup)
docker exec -u postgres $CONTAINER psql -d postgres -c "SELECT pg_start_backup('backup_$DATE');"

# Rsync данных (инкрементально через hard links)
docker exec $CONTAINER rsync -a --delete $LINK_OPT /var/lib/postgresql/data/ /backups/$BACKUP_DIR/

# Останавливаем бэкап и сохраняем label (WAL file и LSN)
docker exec -u postgres $CONTAINER bash -c "
    pg_stop_backup > /tmp/stop_backup.txt 2>&1
    cp /tmp/stop_backup.txt /backups/${DATE}.stop_backup
    rm /tmp/stop_backup.txt
"

# Обновляем ссылку на последний бэкап
docker run --rm -v backups:/backups alpine ln -snf /backups/$BACKUP_DIR /backups/$PREV_DIR

echo "Backup completed: /backups/$BACKUP_DIR"