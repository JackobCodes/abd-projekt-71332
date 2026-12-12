#!/usr/bin/env bash
# pełna kopia fizyczna klastra (pg_basebackup) z WAL potrzebnym do spójności
source "$(dirname "$0")/lib.sh"
TS=$(date +%Y%m%d_%H%M%S)
naglowek "Kopia fizyczna pg_basebackup -> backups/base/$TS"
docker exec -e PGPASSWORD='Kopia#2026' "$DB" \
  pg_basebackup -h 127.0.0.1 -U kopia_zapasowa -D "/backups/base/$TS" \
  -Ft -z -X stream -c fast -l "kopia_$TS" -v 2>&1 | grep -v '^$'
# kopia powstaje jako root z prawami 700; odczyt dla użytkownika hosta (ls, archiwizacja poza serwerem)
docker exec "$DB" chmod -R a+rX "/backups/base/$TS"
ls -lh "backups/base/$TS"
echo "$TS" > backups/base/OSTATNIA
# kontrola kopii względem manifestu (sumy kontrolne plików)
docker exec -u root "$DB" sh -c "mkdir -p /tmp/weryfikacja && tar xzf /backups/base/$TS/base.tar.gz -C /tmp/weryfikacja && \
  tar xzf /backups/base/$TS/pg_wal.tar.gz -C /tmp/weryfikacja/pg_wal && \
  pg_verifybackup -m /backups/base/$TS/backup_manifest /tmp/weryfikacja; rm -rf /tmp/weryfikacja"
