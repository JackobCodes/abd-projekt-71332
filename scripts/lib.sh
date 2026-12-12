#!/usr/bin/env bash
# wspólne funkcje skryptów projektu
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p wyniki

DB=przychodnia-db

# psql jako administrator przez gniazdo lokalne (uwierzytelnianie peer)
psql_admin() { docker exec -i -u postgres "$DB" psql -X -v ON_ERROR_STOP=1 "$@"; }

# psql jako wskazany użytkownik przez TCP (scram-sha-256); hasła testowe z sql/03_role.sql
psql_as() {
  local user=$1 pass=$2; shift 2
  docker exec -e PGPASSWORD="$pass" "$DB" psql -X -h 127.0.0.1 -U "$user" -d przychodnia "$@"
}

czekaj_na_baze() {
  for _ in $(seq 1 60); do
    # TCP, bo serwer tymczasowy z etapu inicjalizacji (skrypty sql/) słucha tylko na gnieździe
    if docker exec -u postgres "$DB" pg_isready -q -h 127.0.0.1 -d przychodnia 2>/dev/null; then return 0; fi
    sleep 2
  done
  echo "Baza nie wystartowała" >&2; docker logs --tail 50 "$DB" >&2; return 1
}

naglowek() { printf '\n=== %s ===\n' "$*"; }

# porównanie dwóch plików z sumami kontrolnymi; pusty plik oznacza błąd, a nie zgodność
porownaj_sumy() {
  local a=$1 b=$2
  if [ "$(grep -c '|' "$a")" -lt 8 ] || [ "$(grep -c '|' "$b")" -lt 8 ]; then
    echo "WYNIK: brak sum kontrolnych do porównania"; return 1
  fi
  diff -u "$a" "$b"
}
