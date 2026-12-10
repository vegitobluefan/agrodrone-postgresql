-- Какие поля имеют больше всего открытых проблем? Очерёдность наземных проверок.
-- Параметр limit (10). Ожидается до limit строк, ни у одной учтённой проблемы нет закрытого поручения.
\if :{?explain}
EXPLAIN (ANALYZE, BUFFERS)
\endif
WITH resolved AS (
    SELECT DISTINCT l.observation_id FROM agro.task_observation l
    JOIN agro.action_task t USING(task_id) WHERE t.status='закрыто'
)
SELECT f.field_code,f.name AS field,count(*) AS open_problems
FROM agro.field f JOIN agro.field_zone z USING(field_id)
JOIN agro.observation o USING(zone_id) JOIN agro.issue_type it USING(issue_type_id)
LEFT JOIN resolved r USING(observation_id)
WHERE it.is_problem AND r.observation_id IS NULL
GROUP BY f.field_id
ORDER BY open_problems DESC,f.field_code
LIMIT :'limit'::integer;
