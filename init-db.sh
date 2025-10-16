#!/bin/bash
set -e

# Добавляем настройки WAL-архивации только при инициализации (если conf пустой)
if [ ! -s "$PGDATA/postgresql.conf" ] || ! grep -q "archive_mode" "$PGDATA/postgresql.conf"; then
    echo "wal_level = replica" >> "$PGDATA/postgresql.conf"
    echo "archive_mode = on" >> "$PGDATA/postgresql.conf"
    echo "archive_command = 'test ! -f /wal_archive/%f && cp %p /wal_archive/%f'" >> "$PGDATA/postgresql.conf"
    echo "archive_timeout = 60" >> "$PGDATA/postgresql.conf"  # Архивация WAL каждые 60 сек
fi