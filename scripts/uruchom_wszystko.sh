#!/usr/bin/env bash
# pełny przebieg: start bazy, kopia fizyczna, testy, awaria + PITR, kopia logiczna + odtworzenie
source "$(dirname "$0")/lib.sh"
# katalogi zapisywane przez procesy w kontenerze (postgres, root), na Linuksie inny UID niż użytkownik hosta
mkdir -p backups/base backups/logiczne wyniki
chmod 777 archive backups backups/base backups/logiczne

naglowek "Start środowiska"
docker compose up -d
czekaj_na_baze
psql_admin -d przychodnia -At -c "SELECT version();"
psql_admin -d przychodnia -c "SELECT (SELECT count(*) FROM przychodnia.pacjenci) AS pacjenci,
  (SELECT count(*) FROM przychodnia.wizyty) AS wizyty, (SELECT count(*) FROM przychodnia.recepty) AS recepty;"

scripts/kopia_fizyczna.sh
tests/testy.sh          # zmiany po kopii bazowej istnieją tylko w WAL
scripts/scenariusz_pitr.sh
TERMIN='2027-02-02 07:00+01' tests/testy.sh   # baza po PITR działa i egzekwuje uprawnienia
scripts/kopia_logiczna.sh
scripts/scenariusz_dump.sh
naglowek "Koniec: wszystkie etapy zakończone powodzeniem"
