
BEGIN;
SET LOCAL ROLE agro_admin;
SET LOCAL search_path = agro, pg_catalog;
CREATE VIEW v_observation_full AS
SELECT o.observation_id, f.field_id, f.field_code, f.name AS field_name, f.contour_name,
       z.zone_id, z.zone_code, z.area_ha AS zone_area_ha, fl.flight_id, fl.flight_code,
       d.drone_code, p.full_name AS pilot, i.image_id, i.file_path, i.captured_at,
       o.quality, o.ndvi, it.name AS issue, it.is_problem, o.control_priority
FROM observation o
JOIN field_zone z USING (zone_id)
JOIN field f USING (field_id)
JOIN image_record i USING (image_id)
JOIN flight fl USING (flight_id)
JOIN drone d USING (drone_id)
JOIN pilot p USING (pilot_id)
JOIN issue_type it USING (issue_type_id);
CREATE VIEW v_open_tasks AS
SELECT * FROM action_task WHERE status IN ('назначено','выполняется');
CREATE VIEW v_open_problems AS
SELECT v.* FROM v_observation_full v
WHERE v.is_problem AND NOT EXISTS (
    SELECT 1 FROM task_observation l JOIN action_task t USING (task_id)
    WHERE l.observation_id=v.observation_id AND t.status='закрыто'
);
COMMIT;
