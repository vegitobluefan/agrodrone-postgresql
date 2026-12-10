
-- Отмена сохраняет рейс и поручение. Удаление ошибочного рейса удаляет только его части и связи.
BEGIN;
SET LOCAL search_path = agro, pg_catalog;
SET LOCAL TIME ZONE 'UTC';
SET LOCAL ROLE agro_admin;
INSERT INTO flight(flight_code,log_no,field_id,drone_id,pilot_id,route_code,shift_no,start_ts,end_ts,status)
SELECT 'ДЕМО-РЕЙС-24-'||n,'ДЕМО-ВЛ-24-'||n,f.field_id,f.drone_id,f.pilot_id,f.route_code,
       f.shift_no,f.start_ts,f.end_ts,f.status
FROM (SELECT * FROM flight WHERE status='выполнен' ORDER BY flight_id LIMIT 1) f
CROSS JOIN generate_series(1,2) n;
INSERT INTO image_record(flight_id,frame_no,file_path,captured_at)
SELECT flight_id,1,'media/demo/flight-24/MS_01.tif',start_ts+interval '1 minute'
FROM flight WHERE flight_code='ДЕМО-РЕЙС-24-2';
INSERT INTO observation(image_id,zone_id,issue_type_id,ndvi,quality,control_priority)
SELECT i.image_id,z.zone_id,it.issue_type_id,.20,'пригоден для анализа','срочно'
FROM image_record i JOIN flight f USING(flight_id)
JOIN field_zone z ON z.field_id=f.field_id AND z.zone_code='1А'
JOIN issue_type it ON it.name='вероятный водный стресс'
WHERE i.file_path='media/demo/flight-24/MS_01.tif';
INSERT INTO action_task(task_code,created_at,created_by,action_type_id,urgency,due_date)
SELECT 'ДЕМО-АП-24',created_at,created_by,action_type_id,urgency,due_date
FROM action_task ORDER BY task_id LIMIT 1;
INSERT INTO task_observation(task_id,observation_id)
SELECT t.task_id,o.observation_id FROM action_task t CROSS JOIN v_observation_full o
WHERE t.task_code='ДЕМО-АП-24' AND o.flight_code='ДЕМО-РЕЙС-24-2';

SELECT 'до' AS stage,f.flight_code,f.status,f.end_ts,count(i.image_id) AS frames
FROM flight f LEFT JOIN image_record i USING(flight_id)
WHERE f.flight_code LIKE 'ДЕМО-РЕЙС-24-%' GROUP BY f.flight_id ORDER BY f.flight_code;
SELECT 'до' AS stage,t.task_code,t.status,count(l.observation_id) AS links
FROM action_task t LEFT JOIN task_observation l USING(task_id) WHERE task_code='ДЕМО-АП-24' GROUP BY t.task_id;

UPDATE flight SET status='отменён',end_ts=NULL WHERE flight_code='ДЕМО-РЕЙС-24-1';
UPDATE action_task SET status='отменено' WHERE task_code='ДЕМО-АП-24';
DELETE FROM flight WHERE flight_code='ДЕМО-РЕЙС-24-2';

DO $$
DECLARE used_pilot bigint; used_drone bigint;
BEGIN
    SELECT pilot_id,drone_id INTO STRICT used_pilot,used_drone
    FROM flight WHERE flight_code='ДЕМО-РЕЙС-24-1';
    BEGIN
        DELETE FROM pilot WHERE pilot_id=used_pilot;
        RAISE EXCEPTION 'FAIL: удалён пилот, указанный в рапорте';
    EXCEPTION WHEN foreign_key_violation THEN RAISE NOTICE 'PASS: удаление пилота запрещено'; END;
    BEGIN
        DELETE FROM drone WHERE drone_id=used_drone;
        RAISE EXCEPTION 'FAIL: удалён дрон, указанный в рапорте';
    EXCEPTION WHEN foreign_key_violation THEN RAISE NOTICE 'PASS: удаление дрона запрещено'; END;
    IF EXISTS (SELECT 1 FROM image_record WHERE file_path='media/demo/flight-24/MS_01.tif')
       OR EXISTS (SELECT 1 FROM task_observation l JOIN action_task t USING(task_id) WHERE t.task_code='ДЕМО-АП-24')
       OR EXISTS (SELECT 1 FROM v_observation_full WHERE flight_code='ДЕМО-РЕЙС-24-2') THEN
        RAISE EXCEPTION 'FAIL: каскад не удалил дочерние записи';
    END IF;
END $$;
SELECT 'после' AS stage,flight_code,status,end_ts FROM flight WHERE flight_code LIKE 'ДЕМО-РЕЙС-24-%';
SELECT 'после' AS stage,t.task_code,t.status,count(l.observation_id) AS links
FROM action_task t LEFT JOIN task_observation l USING(task_id) WHERE task_code='ДЕМО-АП-24' GROUP BY t.task_id;

\if :{?keep}
  \if :keep
    COMMIT;
  \else
    ROLLBACK;
  \endif
\else
  ROLLBACK;
\endif
