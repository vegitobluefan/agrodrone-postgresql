
SELECT CASE WHEN passed THEN 'PASS' ELSE 'FAIL' END AS result,label,
       CASE WHEN NOT passed THEN detail END AS detail
FROM verification ORDER BY passed,label;
SELECT format('%s passed / %s failed',count(*) FILTER (WHERE passed),count(*) FILTER (WHERE NOT passed)) AS summary
FROM verification;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM verification WHERE NOT passed) THEN
        RAISE EXCEPTION 'Обнаружены проваленные проверки';
    END IF;
END $$;
