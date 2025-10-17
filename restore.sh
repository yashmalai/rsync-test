#!/bin/bash

# Конфигурация
BACKUP_DIR="/backups"
DATA_DIR="/var/lib/postgresql/data"
WAL_ARCHIVE_DIR="/wal_archive"

# Логирование
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a /var/log/restore.log
}

# Восстановление из указанного бэкапа
restore_from_backup() {
    local BACKUP_SOURCE=$1
    local RESTORE_TIMESTAMP=$2
    
    log "Начало восстановления из: $BACKUP_SOURCE"
    
    # Останавливаем PostgreSQL
    pg_ctl stop -D $DATA_DIR -m fast
    
    # Очищаем текущие данные
    rm -rf $DATA_DIR/*
    
    # Восстанавливаем данные
    if [ -d "$BACKUP_SOURCE" ]; then
        log "Восстановление из директории: $BACKUP_SOURCE"
        rsync -av $BACKUP_SOURCE/ $DATA_DIR/
    else
        log "Бэкап не найден: $BACKUP_SOURCE"
        exit 1
    fi
    
    # Настраиваем права
    chown -R postgres:postgres $DATA_DIR
    chmod 700 $DATA_DIR
    
    # Запускаем PostgreSQL
    if pg_ctl start -D $DATA_DIR; then
        log "Восстановление успешно завершено"
    else
        log "Ошибка при запуске PostgreSQL после восстановления"
        exit 1
    fi
}

# Восстановление на определенную временную метку
restore_to_timestamp() {
    local TARGET_TIMESTAMP=$1
    
    log "Попытка восстановления на временную метку: $TARGET_TIMESTAMP"
    
    # Находим подходящий полный бэкап
    LATEST_FULL_BACKUP=$(find $BACKUP_DIR -name "full_backup_*" -type d | sort -r | head -n 1)
    
    if [ -z "$LATEST_FULL_BACKUP" ]; then
        log "Полный бэкап не найден"
        exit 1
    fi
    
    # Восстанавливаем из полного бэкапа
    restore_from_backup "$LATEST_FULL_BACKUP"
    
    # Применяем инкрементные бэкапы до нужной временной метки
    find $BACKUP_DIR -name "backup_*" -type d | sort | while read incremental_backup; do
        BACKUP_TIMESTAMP=$(echo $incremental_backup | grep -o '[0-9]\{8\}_[0-9]\{4\}')
        if [ "$BACKUP_TIMESTAMP" \< "$TARGET_TIMESTAMP" ] || [ "$BACKUP_TIMESTAMP" = "$TARGET_TIMESTAMP" ]; then
            log "Применение инкрементного бэкапа: $incremental_backup"
            rsync -av $incremental_backup/ $DATA_DIR/
        fi
    done
}

# Основная логика
case "$1" in
    "latest")
        # Восстановление из последнего бэкапа
        LATEST_BACKUP=$(find $BACKUP_DIR -name "*backup_*" -type d | sort -r | head -n 1)
        if [ -n "$LATEST_BACKUP" ]; then
            restore_from_backup "$LATEST_BACKUP"
        else
            log "Бэкапы не найдены"
            exit 1
        fi
        ;;
    "full")
        # Восстановление из последнего полного бэкапа
        LATEST_FULL_BACKUP=$(find $BACKUP_DIR -name "full_backup_*" -type d | sort -r | head -n 1)
        if [ -n "$LATEST_FULL_BACKUP" ]; then
            restore_from_backup "$LATEST_FULL_BACKUP"
        else
            log "Полный бэкап не найден"
            exit 1
        fi
        ;;
    "timestamp")
        if [ -z "$2" ]; then
            echo "Использование: $0 timestamp YYYYMMDD_HHMM"
            exit 1
        fi
        restore_to_timestamp "$2"
        ;;
    *)
        echo "Использование: $0 {latest|full|timestamp YYYYMMDD_HHMM}"
        exit 1
        ;;
esac

log "Процесс восстановления завершен"