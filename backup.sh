#!/bin/bash

# Конфигурация
BACKUP_DIR="/backups"
WAL_ARCHIVE_DIR="/wal_archive"
DATA_DIR="/var/lib/postgresql/data"
LOG_FILE="/var/log/backup.log"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
BACKUP_NAME="backup_${TIMESTAMP}"
FULL_BACKUP_NAME="full_backup_${TIMESTAMP}"

# Логирование
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" >> $LOG_FILE
}

# Создание полного бэкапа
create_full_backup() {
    log "Начало создания полного бэкапа: $FULL_BACKUP_NAME"
    
    # Останавливаем PostgreSQL для согласованного бэкапа
    pg_ctl stop -D $DATA_DIR -m fast
    
    # Создаем полный бэкап с rsync
    mkdir -p $BACKUP_DIR/$FULL_BACKUP_NAME
    if rsync -av --delete $DATA_DIR/ $BACKUP_DIR/$FULL_BACKUP_NAME/; then
        log "Полный бэкап успешно создан: $FULL_BACKUP_NAME"
        
        # Создаем файл метаданных
        echo "timestamp=$TIMESTAMP" > $BACKUP_DIR/$FULL_BACKUP_NAME/metadata.txt
        echo "type=full" >> $BACKUP_DIR/$FULL_BACKUP_NAME/metadata.txt
        echo "size=$(du -sh $BACKUP_DIR/$FULL_BACKUP_NAME | cut -f1)" >> $BACKUP_DIR/$FULL_BACKUP_NAME/metadata.txt
    else
        log "Ошибка при создании полного бэкапа"
        pg_ctl start -D $DATA_DIR
        exit 1
    fi
    
    # Запускаем PostgreSQL обратно
    pg_ctl start -D $DATA_DIR
}

# Создание инкрементного бэкапа
create_incremental_backup() {
    log "Начало создания инкрементного бэкапа: $BACKUP_NAME"
    
    # Находим последний полный бэкап
    LATEST_FULL_BACKUP=$(find $BACKUP_DIR -name "full_backup_*" -type d | sort -r | head -n 1)
    
    if [ -z "$LATEST_FULL_BACKUP" ]; then
        log "Полный бэкап не найден, создаем первый полный бэкап"
        create_full_backup
        return
    fi
    
    # Создаем инкрементный бэкап на основе последнего полного
    mkdir -p $BACKUP_DIR/$BACKUP_NAME
    if rsync -av --link-dest=$LATEST_FULL_BACKUP $DATA_DIR/ $BACKUP_DIR/$BACKUP_NAME/; then
        log "Инкрементный бэкап успешно создан: $BACKUP_NAME"
        
        # Создаем файл метаданных
        echo "timestamp=$TIMESTAMP" > $BACKUP_DIR/$BACKUP_NAME/metadata.txt
        echo "type=incremental" >> $BACKUP_DIR/$BACKUP_NAME/metadata.txt
        echo "base_backup=$(basename $LATEST_FULL_BACKUP)" >> $BACKUP_DIR/$BACKUP_NAME/metadata.txt
        echo "size=$(du -sh $BACKUP_DIR/$BACKUP_NAME | cut -f1)" >> $BACKUP_DIR/$BACKUP_NAME/metadata.txt
    else
        log "Ошибка при создании инкрементного бэкапа"
        exit 1
    fi
}

# Очистка старых бэкапов
cleanup_old_backups() {
    log "Очистка старых бэкапов"
    
    # Храним бэкапы за последние 7 дней
    find $BACKUP_DIR -name "backup_*" -type d -mtime +7 -exec rm -rf {} \; 2>/dev/null
    find $BACKUP_DIR -name "full_backup_*" -type d -mtime +30 -exec rm -rf {} \; 2>/dev/null
    
    log "Очистка завершена"
}

# Основная логика
case "$1" in
    "full")
        create_full_backup
        ;;
    "incremental")
        create_incremental_backup
        ;;
    "cleanup")
        cleanup_old_backups
        ;;
    *)
        echo "Использование: $0 {full|incremental|cleanup}"
        exit 1
        ;;
esac

cleanup_old_backups
log "Процесс бэкапа завершен"