
BEGIN;
SET LOCAL search_path = agro, pg_catalog;
SET LOCAL TIME ZONE 'UTC';

INSERT INTO farm(name) SELECT DISTINCT farm FROM stg.rapport ORDER BY 1;
INSERT INTO crop(name) SELECT DISTINCT crop FROM stg.rapport ORDER BY 1;
WITH parsed AS (
    SELECT DISTINCT farm,crop,field_area,
           regexp_match(field_label,'^([^ ]+) / ([^,]+), (.+)$') AS parts
    FROM stg.rapport
)
INSERT INTO field(field_code,name,contour_name,farm_id,crop_id,area_ha)
SELECT parts[1],parts[2],parts[3],f.farm_id,c.crop_id,p.field_area::numeric
FROM parsed p JOIN farm f ON f.name=p.farm JOIN crop c ON c.name=p.crop ORDER BY 1;

INSERT INTO field_zone(field_id,zone_code,area_ha)
SELECT DISTINCT f.field_id,substring(i.zone_label FROM '^контур-([1-4][АБ])$'),i.fragment_area::numeric
FROM stg.interpretation i JOIN field f ON f.field_code=split_part(i.field_label,' / ',1)
ORDER BY 1,2;

WITH parsed AS (SELECT DISTINCT regexp_match(drone_label,'^([^ ]+) / (.+)$') AS parts FROM stg.rapport)
INSERT INTO drone(drone_code,model_name) SELECT parts[1],parts[2] FROM parsed ORDER BY 1;
INSERT INTO pilot(full_name) SELECT DISTINCT pilot FROM stg.rapport ORDER BY 1;
INSERT INTO agronomist(full_name)
SELECT agronomist FROM stg.assignment UNION SELECT agronomist FROM stg.inspection ORDER BY 1;
INSERT INTO issue_type(name,is_problem)
SELECT DISTINCT issue,issue<>'визуальных аномалий не отмечено' FROM stg.interpretation ORDER BY 1;
INSERT INTO action_type(name) SELECT DISTINCT action FROM stg.assignment ORDER BY 1;

INSERT INTO flight(flight_code,log_no,field_id,drone_id,pilot_id,route_code,shift_no,start_ts,end_ts,status,dispatcher_note)
SELECT r.flight_code,r.log_no,f.field_id,d.drone_id,p.pilot_id,r.route_code,
       substring(r.shift_label FROM '^Смена ([1-3])$')::smallint,
       r.started::timestamp AT TIME ZONE 'UTC',nullif(r.ended,'—')::timestamp AT TIME ZONE 'UTC',
       CASE r.status_label WHEN 'вылет выполнен' THEN 'выполнен' WHEN 'вылет отменён' THEN 'отменён' END,
       nullif(r.note,'—')
FROM stg.rapport r
JOIN field f ON f.field_code=split_part(r.field_label,' / ',1)
JOIN drone d ON d.drone_code=split_part(r.drone_label,' / ',1)
JOIN pilot p ON p.full_name=r.pilot ORDER BY r.flight_code;

INSERT INTO image_record(flight_id,frame_no,file_path,captured_at)
SELECT DISTINCT f.flight_id,substring(i.file_path FROM '/MS_0([1-4])[.]tif$')::smallint,
       i.file_path,i.captured::timestamp AT TIME ZONE 'UTC'
FROM stg.interpretation i JOIN flight f USING (flight_code) ORDER BY 1,2;

INSERT INTO observation(image_id,zone_id,issue_type_id,ndvi,quality,control_priority)
SELECT im.image_id,z.zone_id,it.issue_type_id,i.ndvi::numeric,i.quality,i.priority
FROM stg.interpretation i JOIN image_record im USING (file_path)
JOIN flight f ON f.flight_id=im.flight_id
JOIN field_zone z ON z.field_id=f.field_id AND i.zone_label='контур-'||z.zone_code
JOIN issue_type it ON it.name=i.issue ORDER BY 1,2;

INSERT INTO action_task(task_code,created_at,created_by,action_type_id,urgency,due_date,status,closed_on,result_note)
SELECT a.task_code,a.created::timestamp AT TIME ZONE 'UTC',ag.agronomist_id,t.action_type_id,
       a.urgency,a.due_date::date,a.status_label,nullif(a.closed_on,'—')::date,nullif(a.note,'—')
FROM stg.assignment a JOIN agronomist ag ON ag.full_name=a.agronomist
JOIN action_type t ON t.name=a.action ORDER BY a.task_code;

INSERT INTO task_observation(task_id,observation_id)
SELECT t.task_id,o.observation_id FROM stg.assignment a JOIN action_task t USING (task_code)
JOIN v_observation_full o ON o.file_path=a.file_path AND 'контур-'||o.zone_code=a.zone_label ORDER BY 1,2;

INSERT INTO ground_inspection(act_code,field_id,agronomist_id,inspection_date,growth_phase,
                              soil_moisture_pct,condition,recommendation,related_flight_id)
SELECT g.act_code,f.field_id,a.agronomist_id,g.inspected::date,g.growth_phase,
       g.moisture::numeric,g.condition,g.recommendation,r.flight_id
FROM stg.inspection g JOIN field f ON f.field_code=split_part(g.field_label,' / ',1)
JOIN agronomist a ON a.full_name=g.agronomist LEFT JOIN flight r ON r.flight_code=nullif(g.air_survey,'—')
ORDER BY g.act_code;

-- При расхождении объёмов или реквизитов вся загрузка откатывается.
\ir ../tests/03_reconcile.sql
COMMIT;
