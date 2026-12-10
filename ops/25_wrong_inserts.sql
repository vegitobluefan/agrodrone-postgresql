
-- Пять ошибочных вставок и попытка записать наблюдение через кадр отменённого рейса.
BEGIN;
SET LOCAL search_path = agro, public, pg_catalog;
\ir ../tests/expect_changes.sql

SELECT pg_temp.try_change('Конец раньше начала', $change$
    INSERT INTO flight(flight_code,log_no,field_id,drone_id,pilot_id,route_code,shift_no,start_ts,end_ts,status)
    SELECT 'TEST-BAD-FLIGHT','TEST-BAD-LOG',field_id,drone_id,pilot_id,route_code,shift_no,
           start_ts,start_ts-interval '1 second','выполнен'
    FROM flight ORDER BY flight_id LIMIT 1
$change$, '23514','flight_time_order');

SELECT pg_temp.try_change('NDVI больше единицы', $change$
    INSERT INTO observation(image_id,zone_id,issue_type_id,ndvi,quality,control_priority)
    SELECT o.image_id,z.zone_id,o.issue_type_id,1.5,o.quality,o.control_priority
    FROM observation o JOIN image_record i USING(image_id) JOIN flight f USING(flight_id)
    JOIN field_zone z USING(field_id)
    WHERE NOT EXISTS (SELECT 1 FROM observation a WHERE (a.image_id,a.zone_id)=(o.image_id,z.zone_id))
    ORDER BY o.observation_id,z.zone_id LIMIT 1
$change$, '23514','ndvi_valid');

SELECT pg_temp.try_change('Дубликат пути', $change$
    WITH f AS (
        INSERT INTO flight(flight_code,log_no,field_id,drone_id,pilot_id,route_code,shift_no,start_ts,end_ts,status)
        SELECT 'TEST-DUP-FLIGHT','TEST-DUP-LOG',field_id,drone_id,pilot_id,route_code,shift_no,start_ts,end_ts,status
        FROM flight WHERE status='выполнен' ORDER BY flight_id LIMIT 1
        RETURNING flight_id,start_ts
    )
    INSERT INTO image_record(flight_id,frame_no,file_path,captured_at)
    SELECT f.flight_id,1,(SELECT min(file_path) FROM image_record),f.start_ts FROM f
$change$, '23505','image_record_file_path_key');

SELECT pg_temp.try_change('Зона другого поля', $change$
    INSERT INTO observation(image_id,zone_id,issue_type_id,ndvi,quality,control_priority)
    SELECT o.image_id,z.zone_id,o.issue_type_id,o.ndvi,o.quality,o.control_priority
    FROM observation o JOIN image_record i USING(image_id) JOIN flight f USING(flight_id)
    JOIN field_zone z ON z.field_id<>f.field_id
    ORDER BY o.observation_id,z.zone_id LIMIT 1
$change$, '23514','observation_same_field');

SELECT pg_temp.try_change('Закрыто без даты', $change$
    INSERT INTO action_task(task_code,created_at,created_by,action_type_id,urgency,due_date,status)
    SELECT 'TEST-NULL-CLOSE',created_at,created_by,action_type_id,urgency,due_date,'закрыто'
    FROM action_task ORDER BY task_id LIMIT 1
$change$, '23514','task_closed_status');

SELECT pg_temp.try_change('Попытка наблюдения через новый кадр отменённого рейса', $change$
    WITH bad_frame AS (
        INSERT INTO image_record(flight_id,frame_no,file_path,captured_at)
        SELECT flight_id,1,'test/cancelled',start_ts FROM flight WHERE status='отменён' ORDER BY flight_id LIMIT 1
        RETURNING image_id,flight_id
    )
    INSERT INTO observation(image_id,zone_id,issue_type_id,ndvi,quality,control_priority)
    SELECT i.image_id,z.zone_id,it.issue_type_id,.2,'пригоден для анализа','срочно'
    FROM bad_frame i JOIN flight f USING(flight_id) JOIN field_zone z ON z.field_id=f.field_id AND z.zone_code='1А'
    JOIN issue_type it ON it.name='вероятный водный стресс'
$change$, '23514','image_in_flight_window');

\ir ../tests/report_changes.sql
ROLLBACK;
