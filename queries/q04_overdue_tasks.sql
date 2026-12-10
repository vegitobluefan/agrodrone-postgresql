-- Какие незавершённые мероприятия просрочены и старше заданного возраста? Контроль обещанных сроков.
-- Параметры as_of (2026-08-31) и days (14). Ожидается непустая выборка при значениях по умолчанию.
\if :{?explain}
EXPLAIN (ANALYZE, BUFFERS)
\endif
SELECT t.task_code,a.full_name,t.status,(t.created_at AT TIME ZONE 'UTC')::date AS created_date,
       t.due_date,:'as_of'::date-(t.created_at AT TIME ZONE 'UTC')::date AS age_days,
       :'as_of'::date-t.due_date AS overdue_days,t.urgency
FROM agro.v_open_tasks t JOIN agro.agronomist a ON a.agronomist_id=t.created_by
WHERE t.due_date < :'as_of'::date
  AND (t.created_at AT TIME ZONE 'UTC')::date < :'as_of'::date-:'days'::int
ORDER BY overdue_days DESC,age_days DESC,t.task_code;
