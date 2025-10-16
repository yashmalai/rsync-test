#!/bin/bash
set -e

CONTAINER="rsync-postgres"

echo "Stopping DB container..."
docker stop $CONTAINER

echo "Clearing PG data..."
docker run --rm -v pgdata:/data alpine sh -c "rm -rf /data/* /data/.*"

echo "Restoring from last backup..."
docker run --rm -v pgdata:/data -v backups:/backups alpine rsync -a /backups/base_last/ /data/

echo "Setting ownership (UID/GID 999)..."
docker run --rm -v pgdata:/data alpine chown -R 999:999 /data

echo "Starting DB container..."
docker start $CONTAINER

echo "Restore completed. Wait for DB to start (check logs: docker logs -f $CONTAINER)"