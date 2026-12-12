#!/usr/bin/env bash
# kopia logiczna bazy (pg_dump, format custom) oraz ról i ustawień globalnych
source "$(dirname "$0")/lib.sh"
TS=$(date +%Y%m%d_%H%M%S)
D="backups/logiczne/$TS"; mkdir -p "$D"; chmod 777 "$D"
naglowek "Kopia logiczna pg_dump -> $D"
docker exec -e PGPASSWORD='Kopia#2026' "$DB" \
  pg_dump -h 127.0.0.1 -U kopia_zapasowa -d przychodnia -F c -Z 6 -f "/$D/przychodnia.dump"
docker exec -u postgres "$DB" pg_dumpall --globals-only -f "/$D/globalne.sql"
docker exec "$DB" sh -c "cd /$D && sha256sum przychodnia.dump globalne.sql > SHA256SUMS"
ls -lh "$D"
echo "$TS" > backups/logiczne/OSTATNIA
