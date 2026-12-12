-- liczba wierszy i skrót MD5 zawartości każdej tabeli (wiersze w kolejności id)
SELECT 'specjalizacje' AS tabela, count(*) AS wiersze, md5(string_agg(t::text, '|' ORDER BY id)) AS md5 FROM przychodnia.specjalizacje t
UNION ALL SELECT 'lekarze',  count(*), md5(string_agg(t::text, '|' ORDER BY id)) FROM przychodnia.lekarze t
UNION ALL SELECT 'gabinety', count(*), md5(string_agg(t::text, '|' ORDER BY id)) FROM przychodnia.gabinety t
UNION ALL SELECT 'pacjenci', count(*), md5(string_agg(t::text, '|' ORDER BY id)) FROM przychodnia.pacjenci t
UNION ALL SELECT 'wizyty',   count(*), md5(string_agg(t::text, '|' ORDER BY id)) FROM przychodnia.wizyty t
UNION ALL SELECT 'recepty',  count(*), md5(string_agg(t::text, '|' ORDER BY id)) FROM przychodnia.recepty t
UNION ALL SELECT 'audyt',    count(*), md5(string_agg(t::text, '|' ORDER BY id)) FROM przychodnia.audyt t
ORDER BY 1;
