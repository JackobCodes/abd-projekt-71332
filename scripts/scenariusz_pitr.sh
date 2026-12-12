#!/usr/bin/env bash
# Scenariusz 1: błąd administratora na produkcji i odtworzenie do punktu w czasie (PITR)
# z ostatniej kopii pg_basebackup i archiwum WAL.
source "$(dirname "$0")/lib.sh"
BASE=$(cat backups/base/OSTATNIA)

naglowek "1. Stan przed awarią: sumy kontrolne i punkt przywracania"
psql_admin -d przychodnia -f - < scripts/sumy_kontrolne.sql | tee wyniki/sumy_przed_awaria.txt
psql_admin -d przychodnia -At -c "SELECT 'punkt przywracania przed_awaria, LSN ' || pg_create_restore_point('przed_awaria') || ', ' || now();"

naglowek "2. Awaria: omyłkowe polecenia bez warunku WHERE"
psql_admin -d przychodnia -c "DELETE FROM przychodnia.recepty;" \
                         -c "UPDATE przychodnia.wizyty SET status = 'odwolana' WHERE status = 'zaplanowana';"
psql_admin -d przychodnia -c "SELECT (SELECT count(*) FROM przychodnia.recepty) AS recepty,
  (SELECT count(*) FROM przychodnia.wizyty WHERE status = 'zaplanowana') AS wizyty_zaplanowane;"
# kontrola negatywna: sumy po awarii muszą się różnić od sum sprzed awarii
psql_admin -d przychodnia -f - < scripts/sumy_kontrolne.sql > wyniki/sumy_po_awarii.txt
echo "tabele z innymi sumami niż przed awarią: $(diff wyniki/sumy_przed_awaria.txt wyniki/sumy_po_awarii.txt | grep '^>' | awk '{print $2}' | tr '\n' ' ')"
# domknięcie bieżącego segmentu WAL, żeby trafił do archiwum (normalnie robi to archive_timeout)
SEG=$(psql_admin -d przychodnia -At -c "SELECT pg_walfile_name(pg_switch_wal());")
echo "zamknięty segment WAL: $SEG"
# odtwarzanie ma sens tylko wtedy, gdy segment z punktem przywracania jest w archiwum
for _ in $(seq 1 30); do
  [ "$(psql_admin -d przychodnia -At -c 'SELECT last_archived_wal FROM pg_stat_archiver')" \> "$SEG" ] || \
  [ "$(psql_admin -d przychodnia -At -c 'SELECT last_archived_wal FROM pg_stat_archiver')" = "$SEG" ] && break
  sleep 1
done
psql_admin -d przychodnia -c "SELECT archived_count, last_archived_wal, failed_count FROM pg_stat_archiver;"
[ -f "archive/$SEG" ] || { echo "Segment $SEG nie trafił do archiwum, przerywam"; exit 1; }

naglowek "3. Zatrzymanie serwera i zabezpieczenie uszkodzonego katalogu danych"
docker compose stop db
TS=$(date +%Y%m%d_%H%M%S)
docker compose run --rm --no-deps -u root --entrypoint bash db -c "
  tar czf /backups/uszkodzone_$TS.tar.gz -C /var/lib/postgresql/data . &&
  ls -lh /backups/uszkodzone_$TS.tar.gz"

naglowek "4. Odtworzenie kopii bazowej $BASE i konfiguracja odtwarzania WAL"
docker compose run --rm --no-deps -u root --entrypoint bash db -c "
  set -e
  D=/var/lib/postgresql/data
  rm -rf \$D/*
  tar xzf /backups/base/$BASE/base.tar.gz -C \$D
  tar xzf /backups/base/$BASE/pg_wal.tar.gz -C \$D/pg_wal
  cat >> \$D/postgresql.auto.conf <<CONF
restore_command = 'cp /archive/%f %p'
recovery_target_name = 'przed_awaria'
recovery_target_action = 'promote'
CONF
  touch \$D/recovery.signal
  chown -R postgres:postgres \$D && chmod 700 \$D
  tail -3 \$D/postgresql.auto.conf; ls \$D | tr '\n' ' '; echo"

naglowek "5. Start serwera i odtwarzanie WAL do punktu przed_awaria"
docker compose start db
czekaj_na_baze
for _ in $(seq 1 30); do
  [ "$(psql_admin -d przychodnia -At -c 'SELECT pg_is_in_recovery()')" = f ] && break; sleep 2
done
docker logs przychodnia-db 2>&1 | awk '/starting point-in-time recovery/ {f = 1} f' | \
  grep -E 'starting point-in-time|restored log file|recovery stopping|archive recovery complete|database system is ready' | tail -8
psql_admin -d przychodnia -c "ALTER SYSTEM RESET restore_command;" -c "ALTER SYSTEM RESET recovery_target_name;" \
           -c "ALTER SYSTEM RESET recovery_target_action;" -c "SELECT pg_reload_conf();" >/dev/null

naglowek "6. Weryfikacja: zmiany sprzed punktu przywracania i sumy kontrolne"
psql_admin -d przychodnia -c "SELECT w.id, w.lekarz_id, lower(w.termin) AS termin, w.status, w.rozpoznanie,
  (SELECT count(*) FROM przychodnia.recepty r WHERE r.wizyta_id = w.id) AS recepty
  FROM przychodnia.wizyty w WHERE w.id > 12000 ORDER BY w.id;"
psql_admin -d przychodnia -f - < scripts/sumy_kontrolne.sql | tee wyniki/sumy_po_pitr.txt
if porownaj_sumy wyniki/sumy_przed_awaria.txt wyniki/sumy_po_pitr.txt; then
  echo "WYNIK: dane po odtworzeniu są identyczne jak przed awarią (7/7 tabel)"
else
  echo "WYNIK: różnice w danych po odtworzeniu"; exit 1
fi
