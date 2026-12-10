
-- ВНИМАНИЕ: синтетические данные, не из первичных документов.
BEGIN;
SET LOCAL search_path = agro, pg_catalog;
WITH flown AS (
    SELECT drone_id,min((start_ts AT TIME ZONE 'UTC')::date) AS first_day,
           max((start_ts AT TIME ZONE 'UTC')::date) AS last_day FROM flight GROUP BY drone_id
)
INSERT INTO drone_maintenance(drone_id,performed_on,work_type,notes,performed_by)
SELECT d.drone_id,w.work_day,w.work_type,'ДЕМО: запись сгенерирована','Демонстрационная инженерная служба'
FROM flown d CROSS JOIN LATERAL (
    VALUES (d.first_day-2,'Плановое ТО'),(d.last_day+2,'Калибровка камеры')
) AS w(work_day,work_type)
UNION ALL
SELECT drone_id,last_day+3,'Замена винтов','ДЕМО: запись сгенерирована','Демонстрационная инженерная служба'
FROM flown JOIN drone USING(drone_id) WHERE drone_code IN ('AS-02','AS-08');
UPDATE drone SET status='на обслуживании' WHERE drone_code IN ('AS-02','AS-08');
COMMIT;
