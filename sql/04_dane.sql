-- 04_dane.sql: dane przykładowe (powtarzalne dzięki setseed)
SELECT setseed(0.71332);

-- przy wczytywaniu danych startowych audyt nie jest potrzebny
SET session_replication_role = replica;

INSERT INTO przychodnia.specjalizacje (nazwa) VALUES
    ('Medycyna rodzinna'), ('Pediatria'), ('Kardiologia'),
    ('Dermatologia'), ('Okulistyka'), ('Ortopedia');

INSERT INTO przychodnia.lekarze (imie, nazwisko, nr_pwz, specjalizacja_id) VALUES
    ('Anna',      'Nowak',       '1234561', 1),
    ('Piotr',     'Wiśniewski',  '2345672', 1),
    ('Katarzyna', 'Wójcik',      '3456783', 2),
    ('Tomasz',    'Kamiński',    '4567894', 3),
    ('Magdalena', 'Lewandowska', '5678905', 4),
    ('Marcin',    'Zieliński',   '6789016', 5),
    ('Agnieszka', 'Szymańska',   '7890127', 6),
    ('Paweł',     'Dąbrowski',   '8901238', 1);

INSERT INTO przychodnia.gabinety (numer, pietro)
SELECT 'G' || lpad(i::text, 2, '0'), (i - 1) / 4 FROM generate_series(1, 8) i;

INSERT INTO przychodnia.pacjenci (imie, nazwisko, pesel, data_urodzenia, telefon, email)
SELECT (ARRAY['Jan','Maria','Adam','Zofia','Michał','Julia','Krzysztof','Natalia','Łukasz','Oliwia'])[1 + i % 10],
       (ARRAY['Kowalski','Mazur','Krawczyk','Piotrowski','Grabowski','Pawłowski','Michalski','Król','Wieczorek','Jabłoński'])[1 + (i / 10) % 10],
       to_char(d, 'YYMMDD') || lpad((i % 100000)::text, 5, '0'),
       d,
       '+48 5' || lpad((i * 7919 % 100000000)::text, 8, '0'),
       'pacjent' || i || '@poczta.example'
FROM generate_series(1, 2000) i,
     LATERAL (SELECT date '1940-01-01' + (random() * 30000 + i * 0)::int AS d) x;

-- terminarz: każdy lekarz ma stały gabinet i wizyty co 30 minut, 16 dziennie, w dni robocze
INSERT INTO przychodnia.wizyty (pacjent_id, lekarz_id, gabinet_id, termin, status, rozpoznanie)
SELECT 1 + (random() * 1999)::int,
       l,
       l,
       tstzrange(t, t + interval '30 minutes', '[)'),
       CASE WHEN t >= timestamptz '2026-12-14 00:00+01' THEN 'zaplanowana'
            WHEN random() < 0.06 THEN 'odwolana'
            ELSE 'odbyta' END,
       NULL
FROM generate_series(1, 8) l,
     generate_series(0, 1499) n,
     LATERAL (SELECT d FROM (
                 SELECT d, row_number() OVER (ORDER BY d) - 1 AS k
                 FROM generate_series(date '2026-09-01', date '2027-03-31', interval '1 day') d
                 WHERE extract(isodow FROM d) < 6) dni
              WHERE k = n / 16) dzien,
     LATERAL (SELECT (dzien.d::date + time '08:00' + (n % 16) * interval '30 minutes') AT TIME ZONE 'Europe/Warsaw' AS t) slot;

UPDATE przychodnia.wizyty
SET rozpoznanie = (ARRAY['Infekcja górnych dróg oddechowych','Nadciśnienie tętnicze','Kontrola okresowa',
                         'Zapalenie spojówek','Ból kręgosłupa lędźwiowego','Atopowe zapalenie skóry'])[1 + id % 6]
WHERE status = 'odbyta';

INSERT INTO przychodnia.recepty (wizyta_id, lek, dawkowanie, wystawiono)
SELECT w.id,
       (ARRAY['Amoksycylina 500 mg','Ramipril 5 mg','Ibuprofen 400 mg','Tobramycyna krople','Emolient krem'])[1 + w.id % 5],
       (ARRAY['1 tabl. 2x dziennie','1 tabl. rano','1 tabl. do 3x dziennie','2 krople 3x dziennie','2x dziennie na skórę'])[1 + w.id % 5],
       upper(w.termin)
FROM przychodnia.wizyty w
WHERE w.status = 'odbyta' AND random() < 0.55;

SET session_replication_role = origin;
ANALYZE;
