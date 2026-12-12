#!/usr/bin/env bash
# Scenariusz 2: utrata bazy i odtworzenie z kopii logicznej pg_dump do nowej bazy
source "$(dirname "$0")/lib.sh"
L=$(cat backups/logiczne/OSTATNIA)

naglowek "1. Sumy kontrolne bazy produkcyjnej w chwili kopii"
psql_admin -d przychodnia -f - < scripts/sumy_kontrolne.sql | tee wyniki/sumy_przed_dump.txt

naglowek "2. Kontrola integralności plików kopii $L"
docker exec "$DB" sh -c "cd /backups/logiczne/$L && sha256sum -c SHA256SUMS"
docker exec "$DB" pg_restore -l "/backups/logiczne/$L/przychodnia.dump" | grep -E '^;.*(TOC Entries|Format|Compression)'

naglowek "3. Odtworzenie do nowej bazy przychodnia_odtworzona"
psql_admin -d postgres -c "DROP DATABASE IF EXISTS przychodnia_odtworzona;" -c "CREATE DATABASE przychodnia_odtworzona;"
docker exec -u postgres "$DB" pg_restore -d przychodnia_odtworzona --exit-on-error "/backups/logiczne/$L/przychodnia.dump"
psql_admin -d przychodnia_odtworzona -c "\dt przychodnia.*"
psql_admin -d przychodnia_odtworzona -At -c "SELECT 'wyzwalacze: ' || count(*) FROM pg_trigger WHERE NOT tgisinternal;" \
  -c "SELECT 'ograniczenia EXCLUDE: ' || count(*) FROM pg_constraint WHERE contype = 'x';" \
  -c "SELECT 'uprawnienia rola_rejestracja do wizyty: ' || string_agg(DISTINCT privilege_type, ',') FROM information_schema.column_privileges WHERE grantee = 'rola_rejestracja' AND table_name = 'wizyty';"

naglowek "4. Weryfikacja: porównanie sum kontrolnych"
psql_admin -d przychodnia_odtworzona -f - < scripts/sumy_kontrolne.sql | tee wyniki/sumy_po_dump.txt
if porownaj_sumy wyniki/sumy_przed_dump.txt wyniki/sumy_po_dump.txt; then
  echo "WYNIK: baza odtworzona z pg_dump jest identyczna z produkcyjną (7/7 tabel)"
else
  echo "WYNIK: różnice po odtworzeniu z pg_dump"; exit 1
fi
