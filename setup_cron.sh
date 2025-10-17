#!/bin/bash

# Скрипт для настройки автоматических бэкапов через cron

BACKUP_SCRIPT="/backup.sh"
CRON_LOG="/var/log/cron_backup.log"

# Проверяем существование скрипта бэкапа
if [ ! -f "$BACKUP_SCRIPT" ]; then
    echo "Скрипт бэкапа не найден: $BACKUP_SCRIPT"
    exit 1
fi

# Создаем файлы логов если их нет
touch $CRON_LOG
touch /var/log/backup.log
touch /var/log/restore.log

# Настраиваем права для логов
chmod 666 $CRON_LOG /var/log/backup.log /var/log/restore.log

# Создаем cron задание для инкрементных бэкапов (каждый час)
echo "*/10 * * * * /bin/bash $BACKUP_SCRIPT incremental >> $CRON_LOG 2>&1" | crontab -

# Создаем cron задание для полных бэкапов (ежедневно в 2:00)
(crontab -l ; echo "0 2 * * * /bin/bash $BACKUP_SCRIPT full >> $CRON_LOG 2>&1") | crontab -

# Создаем cron задание для очистки (ежедневно в 3:00)
(crontab -l ; echo "0 3 * * * /bin/bash $BACKUP_SCRIPT cleanup >> $CRON_LOG 2>&1") | crontab -

echo "Настройка cron завершена. Задания:"
echo " - Инкрементные бэкапы: каждый час"
echo " - Полные бэкапы: ежедневно в 2:00"
echo " - Очистка: ежедневно в 3:00"
echo ""
echo "Логи будут сохраняться в: $CRON_LOG"
echo "Текущие cron задания:"
crontab -l

# Запускаем cron в foreground
sudo -u postgres cron -f