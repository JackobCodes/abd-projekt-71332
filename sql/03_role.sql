-- 03_role.sql: role grupowe, użytkownicy i uprawnienia
-- Hasła poniżej są wartościami testowymi środowiska projektowego.

REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON DATABASE przychodnia FROM PUBLIC;

-- role grupowe (bez logowania)
CREATE ROLE rola_rejestracja NOLOGIN;
CREATE ROLE rola_lekarz      NOLOGIN;
CREATE ROLE rola_audytor     NOLOGIN;

GRANT CONNECT ON DATABASE przychodnia TO rola_rejestracja, rola_lekarz, rola_audytor;
GRANT USAGE ON SCHEMA przychodnia TO rola_rejestracja, rola_lekarz, rola_audytor;

-- rejestracja: pacjenci i terminarz, bez rozpoznań i recept
GRANT SELECT, INSERT, UPDATE ON przychodnia.pacjenci TO rola_rejestracja;
GRANT SELECT ON przychodnia.lekarze, przychodnia.specjalizacje, przychodnia.gabinety TO rola_rejestracja;
GRANT SELECT (id, pacjent_id, lekarz_id, gabinet_id, termin, status, utworzono)
    ON przychodnia.wizyty TO rola_rejestracja;
GRANT INSERT (pacjent_id, lekarz_id, gabinet_id, termin) ON przychodnia.wizyty TO rola_rejestracja;
GRANT UPDATE (termin, status) ON przychodnia.wizyty TO rola_rejestracja;
GRANT USAGE ON SEQUENCE przychodnia.pacjenci_id_seq, przychodnia.wizyty_id_seq TO rola_rejestracja;
GRANT EXECUTE ON FUNCTION przychodnia.umow_wizyte(INT, INT, INT, TIMESTAMPTZ, INT) TO rola_rejestracja;

-- lekarz: odczyt pacjentów, rozpoznania i recepty
GRANT SELECT ON przychodnia.pacjenci, przychodnia.lekarze, przychodnia.specjalizacje,
    przychodnia.gabinety, przychodnia.wizyty, przychodnia.recepty TO rola_lekarz;
GRANT UPDATE (status, rozpoznanie) ON przychodnia.wizyty TO rola_lekarz;
GRANT INSERT ON przychodnia.recepty TO rola_lekarz;
GRANT USAGE ON SEQUENCE przychodnia.recepty_id_seq TO rola_lekarz;

-- audytor: tylko odczyt, bez PESEL i danych kontaktowych
GRANT SELECT ON przychodnia.audyt, przychodnia.wizyty, przychodnia.recepty,
    przychodnia.lekarze TO rola_audytor;
GRANT SELECT (id, imie, nazwisko, data_urodzenia, utworzono) ON przychodnia.pacjenci TO rola_audytor;

REVOKE EXECUTE ON FUNCTION przychodnia.zapisz_audyt() FROM PUBLIC;

-- konta użytkowników
CREATE ROLE ewa_rejestracja LOGIN PASSWORD 'Rejestracja#2026' IN ROLE rola_rejestracja CONNECTION LIMIT 5;
CREATE ROLE dr_nowak        LOGIN PASSWORD 'Lekarz#2026'      IN ROLE rola_lekarz      CONNECTION LIMIT 5;
CREATE ROLE kontrola_jakosci LOGIN PASSWORD 'Audyt#2026'      IN ROLE rola_audytor     VALID UNTIL '2027-06-30';

-- konto do kopii fizycznych (pg_basebackup) i logicznych (pg_dump)
CREATE ROLE kopia_zapasowa LOGIN REPLICATION PASSWORD 'Kopia#2026' IN ROLE pg_read_all_data;
GRANT CONNECT ON DATABASE przychodnia TO kopia_zapasowa;
