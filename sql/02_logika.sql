-- 02_logika.sql: wyzwalacze i funkcje

-- audyt zmian w tabelach z danymi medycznymi
CREATE OR REPLACE FUNCTION przychodnia.zapisz_audyt()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = przychodnia, pg_temp
AS $$
BEGIN
    INSERT INTO przychodnia.audyt (tabela, operacja, uzytkownik, rekord_id, stare, nowe)
    VALUES (TG_TABLE_NAME, TG_OP, session_user,
            COALESCE(NEW.id, OLD.id),
            CASE WHEN TG_OP IN ('UPDATE', 'DELETE') THEN to_jsonb(OLD) END,
            CASE WHEN TG_OP IN ('INSERT', 'UPDATE') THEN to_jsonb(NEW) END);
    RETURN COALESCE(NEW, OLD);
END;
$$;

CREATE TRIGGER trg_audyt_pacjenci AFTER INSERT OR UPDATE OR DELETE ON przychodnia.pacjenci
    FOR EACH ROW EXECUTE FUNCTION przychodnia.zapisz_audyt();
CREATE TRIGGER trg_audyt_wizyty AFTER INSERT OR UPDATE OR DELETE ON przychodnia.wizyty
    FOR EACH ROW EXECUTE FUNCTION przychodnia.zapisz_audyt();
CREATE TRIGGER trg_audyt_recepty AFTER INSERT OR UPDATE OR DELETE ON przychodnia.recepty
    FOR EACH ROW EXECUTE FUNCTION przychodnia.zapisz_audyt();

-- recepta może być wystawiona tylko do wizyty, która się odbyła
CREATE OR REPLACE FUNCTION przychodnia.sprawdz_recepte()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_status TEXT;
BEGIN
    SELECT status INTO v_status FROM przychodnia.wizyty WHERE id = NEW.wizyta_id;
    IF v_status IS DISTINCT FROM 'odbyta' THEN
        RAISE EXCEPTION 'Recepta wymaga wizyty o statusie odbyta (wizyta %, status %)',
            NEW.wizyta_id, v_status;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_sprawdz_recepte BEFORE INSERT OR UPDATE OF wizyta_id ON przychodnia.recepty
    FOR EACH ROW EXECUTE FUNCTION przychodnia.sprawdz_recepte();

-- umówienie wizyty w jednej transakcji: sprawdzenie lekarza i zapis
CREATE OR REPLACE FUNCTION przychodnia.umow_wizyte(
    p_pacjent INT, p_lekarz INT, p_gabinet INT, p_od TIMESTAMPTZ, p_minuty INT DEFAULT 30)
RETURNS INT
LANGUAGE plpgsql
AS $$
DECLARE
    v_id INT;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM przychodnia.lekarze WHERE id = p_lekarz AND aktywny) THEN
        RAISE EXCEPTION 'Lekarz % nie przyjmuje pacjentów', p_lekarz;
    END IF;
    INSERT INTO przychodnia.wizyty (pacjent_id, lekarz_id, gabinet_id, termin)
    VALUES (p_pacjent, p_lekarz, p_gabinet,
            tstzrange(p_od, p_od + make_interval(mins => p_minuty), '[)'))
    RETURNING id INTO v_id;
    RETURN v_id;
END;
$$;
