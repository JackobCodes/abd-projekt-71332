-- 01_schemat.sql: baza przychodni, schemat i tabele
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE SCHEMA przychodnia;

CREATE TABLE przychodnia.specjalizacje (
    id      SERIAL PRIMARY KEY,
    nazwa   VARCHAR(60) NOT NULL UNIQUE
);

CREATE TABLE przychodnia.lekarze (
    id                SERIAL PRIMARY KEY,
    imie              VARCHAR(40) NOT NULL,
    nazwisko          VARCHAR(60) NOT NULL,
    nr_pwz            CHAR(7)     NOT NULL UNIQUE CHECK (nr_pwz ~ '^[0-9]{7}$'),
    specjalizacja_id  INT         NOT NULL REFERENCES przychodnia.specjalizacje(id),
    aktywny           BOOLEAN     NOT NULL DEFAULT true
);

CREATE TABLE przychodnia.gabinety (
    id      SERIAL PRIMARY KEY,
    numer   VARCHAR(10) NOT NULL UNIQUE,
    pietro  SMALLINT    NOT NULL CHECK (pietro BETWEEN 0 AND 5)
);

CREATE TABLE przychodnia.pacjenci (
    id              SERIAL PRIMARY KEY,
    imie            VARCHAR(40) NOT NULL,
    nazwisko        VARCHAR(60) NOT NULL,
    pesel           CHAR(11)    NOT NULL UNIQUE CHECK (pesel ~ '^[0-9]{11}$'),
    data_urodzenia  DATE        NOT NULL,
    telefon         VARCHAR(15),
    email           VARCHAR(100),
    utworzono       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE przychodnia.wizyty (
    id          SERIAL PRIMARY KEY,
    pacjent_id  INT         NOT NULL REFERENCES przychodnia.pacjenci(id),
    lekarz_id   INT         NOT NULL REFERENCES przychodnia.lekarze(id),
    gabinet_id  INT         NOT NULL REFERENCES przychodnia.gabinety(id),
    termin      TSTZRANGE   NOT NULL,
    status      VARCHAR(12) NOT NULL DEFAULT 'zaplanowana'
                CHECK (status IN ('zaplanowana', 'odbyta', 'odwolana')),
    rozpoznanie TEXT,
    utworzono   TIMESTAMPTZ NOT NULL DEFAULT now(),
    -- lekarz i gabinet nie mogą mieć dwóch nakładających się wizyt (poza odwołanymi)
    CONSTRAINT wizyty_lekarz_bez_kolizji EXCLUDE USING gist
        (lekarz_id WITH =, termin WITH &&) WHERE (status <> 'odwolana'),
    CONSTRAINT wizyty_gabinet_bez_kolizji EXCLUDE USING gist
        (gabinet_id WITH =, termin WITH &&) WHERE (status <> 'odwolana')
);

CREATE TABLE przychodnia.recepty (
    id          SERIAL PRIMARY KEY,
    wizyta_id   INT          NOT NULL REFERENCES przychodnia.wizyty(id),
    lek         VARCHAR(100) NOT NULL,
    dawkowanie  VARCHAR(100) NOT NULL,
    wystawiono  TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE TABLE przychodnia.audyt (
    id          BIGSERIAL PRIMARY KEY,
    tabela      TEXT        NOT NULL,
    operacja    TEXT        NOT NULL,
    uzytkownik  TEXT        NOT NULL DEFAULT current_user,
    kiedy       TIMESTAMPTZ NOT NULL DEFAULT now(),
    rekord_id   INT,
    stare       JSONB,
    nowe        JSONB
);

-- indeksy pod najczęstsze zapytania
CREATE INDEX wizyty_pacjent_idx ON przychodnia.wizyty (pacjent_id);
CREATE INDEX recepty_wizyta_idx ON przychodnia.recepty (wizyta_id);
CREATE INDEX pacjenci_nazwisko_idx ON przychodnia.pacjenci (nazwisko);
CREATE INDEX audyt_kiedy_idx ON przychodnia.audyt (kiedy);
