#!/usr/bin/env bash
# testy uprawnień i logiki bazy; każdy test wypisuje OK albo BŁĄD
source "$(dirname "$0")/../scripts/lib.sh"

REJ=(ewa_rejestracja 'Rejestracja#2026')
LEK=(dr_nowak 'Lekarz#2026')
AUD=(kontrola_jakosci 'Audyt#2026')
WYNIK=0; NR=0
TERMIN=${TERMIN:-2027-02-01 07:00+01}   # wolny termin u lekarza 1 (poza terminarzem z danych startowych)

# test <opis> <oczekiwane: ok|blad:<fragment komunikatu>> <użytkownik> <hasło> <sql>
test_sql() {
  local opis=$1 oczek=$2 user=$3 pass=$4 sql=$5 out
  NR=$((NR + 1))
  if out=$(psql_as "$user" "$pass" -v ON_ERROR_STOP=1 -At -c "$sql" 2>&1); then
    if [ "$oczek" = ok ]; then printf 'OK    %2d. %s -> %s\n' $NR "$opis" "$(echo "$out" | tail -1)"; return; fi
  else
    case "$oczek" in blad:*)
      if echo "$out" | grep -q "${oczek#blad:}"; then
        printf 'OK    %2d. %s -> %s\n' $NR "$opis" "$(echo "$out" | grep -m1 ERROR | cut -c1-90)"; return
      fi;;
    esac
  fi
  printf 'BŁĄD  %2d. %s\n      %s\n' $NR "$opis" "$out"; WYNIK=1
}

naglowek "Testy uprawnień i logiki (termin testowy $TERMIN)"
test_sql "rejestracja umawia wizytę funkcją umow_wizyte" ok "${REJ[@]}" \
  "SELECT przychodnia.umow_wizyte(15, 1, 1, '$TERMIN', 30);"
test_sql "druga wizyta u tego samego lekarza w tym czasie" "blad:wizyty_lekarz_bez_kolizji" "${REJ[@]}" \
  "SELECT przychodnia.umow_wizyte(16, 1, 2, timestamptz '$TERMIN' + interval '15 minutes', 30);"
test_sql "rejestracja nie widzi rozpoznań" "blad:permission denied" "${REJ[@]}" \
  "SELECT rozpoznanie FROM przychodnia.wizyty LIMIT 1;"
test_sql "rejestracja nie widzi recept" "blad:permission denied" "${REJ[@]}" \
  "SELECT count(*) FROM przychodnia.recepty;"
test_sql "lekarz nie wystawi recepty do wizyty zaplanowanej" "blad:Recepta wymaga" "${LEK[@]}" \
  "INSERT INTO przychodnia.recepty (wizyta_id, lek, dawkowanie)
   SELECT max(id), 'Paracetamol 500 mg', '1 tabl.' FROM przychodnia.wizyty WHERE status = 'zaplanowana';"
test_sql "lekarz zamyka wizytę i wystawia receptę (transakcja)" ok "${LEK[@]}" \
  "BEGIN;
   UPDATE przychodnia.wizyty SET status = 'odbyta', rozpoznanie = 'Angina'
    WHERE id = (SELECT max(id) FROM przychodnia.wizyty);
   INSERT INTO przychodnia.recepty (wizyta_id, lek, dawkowanie)
    SELECT max(id), 'Amoksycylina 1000 mg', '1 tabl. 2x dziennie' FROM przychodnia.wizyty RETURNING id;
   COMMIT;"
test_sql "lekarz nie usunie wizyty" "blad:permission denied" "${LEK[@]}" \
  "DELETE FROM przychodnia.wizyty WHERE id = 1;"
test_sql "audytor nie widzi numerów PESEL" "blad:permission denied" "${AUD[@]}" \
  "SELECT pesel FROM przychodnia.pacjenci LIMIT 1;"
test_sql "audytor widzi dziennik zmian" ok "${AUD[@]}" \
  "SELECT string_agg(DISTINCT uzytkownik || ':' || tabela || ':' || operacja, ', ') FROM przychodnia.audyt;"
NR=$((NR + 1))
if out=$(docker exec -e PGPASSWORD='Rejestracja#2026' "$DB" psql -X -h 127.0.0.1 -U ewa_rejestracja -d postgres -c 'SELECT 1' 2>&1); then
  printf 'BŁĄD  %2d. rejestracja połączyła się z bazą postgres\n' $NR; WYNIK=1
else
  printf 'OK    %2d. rejestracja nie połączy się z bazą postgres -> %s\n' $NR "$(echo "$out" | grep -o 'no pg_hba.conf entry.*' | cut -c1-80)"
fi
echo; [ $WYNIK -eq 0 ] && echo "Wszystkie testy zaliczone ($NR)" || echo "Niektóre testy nie przeszły"
exit $WYNIK
