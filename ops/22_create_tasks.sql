
-- Агроном назначает контрольный обход по срочному наблюдению.
-- При самостоятельном запуске используется реальное срочное наблюдение без поручения.
BEGIN;
SET LOCAL search_path = agro, pg_catalog;
SET LOCAL TIME ZONE 'UTC';
SET LOCAL ROLE agro_agronomist;
SELECT 'до' AS stage,count(*) AS demo_tasks FROM action_task WHERE task_code='ДЕМО-АП-22';
WITH candidate AS (
    SELECT v.observation_id FROM v_open_problems v WHERE v.control_priority='срочно'
    AND NOT EXISTS (SELECT 1 FROM task_observation l WHERE l.observation_id=v.observation_id)
    ORDER BY (v.flight_code='ДЕМО-РЕЙС-21') DESC,v.ndvi,v.observation_id LIMIT 1
), added_task AS (
    INSERT INTO action_task(task_code,created_at,created_by,action_type_id,urgency,due_date)
    SELECT 'ДЕМО-АП-22',timestamptz '2026-08-21 09:00+00',a.agronomist_id,t.action_type_id,
           'высокий',date '2026-08-25'
    FROM candidate,action_type t CROSS JOIN (SELECT agronomist_id FROM agronomist ORDER BY full_name LIMIT 1) a
    WHERE t.name='контрольный обход'
    RETURNING task_id
)
INSERT INTO task_observation(task_id,observation_id)
SELECT task_id,observation_id FROM added_task CROSS JOIN candidate;
SELECT 'после' AS stage,t.task_code,t.status,v.flight_code,v.field_code,v.zone_code,v.ndvi
FROM action_task t JOIN task_observation l USING(task_id)
JOIN v_observation_full v USING(observation_id) WHERE t.task_code='ДЕМО-АП-22';

\if :{?keep}
  \if :keep
    COMMIT;
  \else
    ROLLBACK;
  \endif
\else
  ROLLBACK;
\endif
