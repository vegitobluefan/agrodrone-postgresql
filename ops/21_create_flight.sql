
-- Оператор оформляет завершённый демонстрационный рейс и загружает 4 кадра и 8 наблюдений.
BEGIN;
SET LOCAL search_path = agro, pg_catalog;
SET LOCAL TIME ZONE 'UTC';
SET LOCAL ROLE agro_operator;
SELECT 'до' AS stage,count(*) AS demo_flights FROM flight WHERE flight_code='ДЕМО-РЕЙС-21';
WITH added_flight AS (
    INSERT INTO flight(flight_code,log_no,field_id,drone_id,pilot_id,route_code,shift_no,start_ts,end_ts,status)
    SELECT 'ДЕМО-РЕЙС-21','ДЕМО-ВЛ-21',f.field_id,d.drone_id,p.pilot_id,'МШ-ДЕМО',1,
           timestamptz '2026-08-20 07:00+00',timestamptz '2026-08-20 07:40+00','выполнен'
    FROM field f CROSS JOIN drone d CROSS JOIN (SELECT pilot_id FROM pilot ORDER BY full_name LIMIT 1) p
    WHERE f.field_code='П-08' AND d.drone_code='AS-06'
    RETURNING flight_id,field_id,start_ts
), added_images AS (
    INSERT INTO image_record(flight_id,frame_no,file_path,captured_at)
    SELECT f.flight_id,n,'media/demo/flight-21/MS_0'||n||'.tif',f.start_ts+n*interval '5 minutes'
    FROM added_flight f CROSS JOIN generate_series(1,4) n
    RETURNING image_id,flight_id,frame_no
)
INSERT INTO observation(image_id,zone_id,issue_type_id,ndvi,quality,control_priority)
SELECT i.image_id,z.zone_id,it.issue_type_id,
       CASE z.zone_code WHEN '1А' THEN 0.21 WHEN '2Б' THEN 0.34 ELSE 0.59 END,'пригоден для анализа',
       CASE z.zone_code WHEN '1А' THEN 'срочно' WHEN '2Б' THEN 'проверить при обходе' ELSE 'не требует действий' END
FROM added_images i JOIN added_flight f USING(flight_id)
JOIN field_zone z ON z.field_id=f.field_id AND left(z.zone_code,1)=i.frame_no::text
JOIN issue_type it ON it.name=CASE z.zone_code WHEN '1А' THEN 'вероятный водный стресс'
                                              WHEN '2Б' THEN 'неоднородность растительности'
                                              ELSE 'визуальных аномалий не отмечено' END;
SELECT 'после' AS stage,current_user AS db_role,flight_code,field_code,drone_code,pilot,
       min((captured_at AT TIME ZONE 'UTC')::date) AS flight_day,
       count(DISTINCT image_id) AS frames,count(*) AS observations
FROM v_observation_full WHERE flight_code='ДЕМО-РЕЙС-21'
GROUP BY flight_code,field_code,drone_code,pilot;
SELECT zone_code,issue,ndvi,control_priority FROM v_observation_full
WHERE flight_code='ДЕМО-РЕЙС-21' AND is_problem ORDER BY zone_code;

\if :{?keep}
  \if :keep
    COMMIT;
  \else
    ROLLBACK;
  \endif
\else
  ROLLBACK;
\endif
