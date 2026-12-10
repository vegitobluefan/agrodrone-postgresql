
CREATE TEMP TABLE verification (label text, passed boolean, detail text);
CREATE FUNCTION pg_temp.try_change(label text, statement text, expected_state text DEFAULT NULL,
                                   expected_constraint text DEFAULT NULL, require_rows boolean DEFAULT true) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE state text; rule text; affected bigint;
BEGIN
    BEGIN
        EXECUTE statement;
        GET DIAGNOSTICS affected = ROW_COUNT;
        RAISE SQLSTATE 'P1234';
    EXCEPTION
        WHEN SQLSTATE 'P1234' THEN
            INSERT INTO verification VALUES (label,expected_state IS NULL AND (affected>0 OR NOT require_rows),
                format('выполнено, строк: %s; ожидался SQLSTATE %s',affected,expected_state));
        WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS state=RETURNED_SQLSTATE,rule=CONSTRAINT_NAME;
            INSERT INTO verification VALUES (label,
                coalesce(state=expected_state AND (expected_constraint IS NULL OR rule=expected_constraint),false),
                format('получено %s (%s); ожидалось %s (%s)',state,rule,expected_state,expected_constraint));
    END;
END $$;
