# Baza danych przychodni: kopie zapasowe i odtwarzanie po awarii

Projekt indywidualny z przedmiotu Administrowanie systemami baz danych (WSIiZ, nr albumu 71332).

PostgreSQL 16 w Dockerze z ciągłą archiwizacją WAL. Repozytorium zawiera schemat bazy przychodni,
role i uprawnienia, wyzwalacze, skrypty kopii (pg_basebackup, pg_dump) i dwa scenariusze awarii
sprawdzane automatycznie w GitHub Actions.

| Katalog | Zawartość |
|---|---|
| `sql/` | schemat, logika (wyzwalacze, funkcje), role, dane przykładowe |
| `config/` | `postgresql.conf` (archiwizacja WAL) i `pg_hba.conf` |
| `scripts/` | kopie, scenariusze awarii, sumy kontrolne, harmonogram cron |
| `tests/` | testy uprawnień i logiki |

Uruchomienie całego przebiegu:

```bash
scripts/uruchom_wszystko.sh
```

Hasła w `docker-compose.yml` i `sql/03_role.sql` są wartościami testowymi środowiska projektowego.
