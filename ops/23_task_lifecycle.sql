
-- Поручение проходит рабочие статусы. Закрытое поручение повторно открыть нельзя.
BEGIN;
SET LOCAL search_path = agro, pg_catalog;
SET LOCAL TIME ZONE 'UTC';
SET LOCAL ROLE agro_agronomist;
SELECT EXISTS (SELECT 1 FROM action_task WHERE task_code='ДЕМО-АП-22') AS has_demo_task \gset
\if :has_demo_task
\else
INSERT INTO action_task(task_code,created_at,created_by,action_type_id,urgency,due_date)
SELECT 'ДЕМО-АП-22',timestamptz '2026-08-21 09:00+00',created_by,action_type_id,'высокий',date '2026-08-25'
FROM action_task ORDER BY task_id LIMIT 1;
\endif
SELECT 'до' AS stage,task_code,status FROM action_task WHERE task_code='ДЕМО-АП-22';
UPDATE action_task SET status='выполняется' WHERE task_code='ДЕМО-АП-22';
UPDATE action_task SET status='закрыто',closed_on=date '2026-08-23',result_note='ДЕМО: обход завершён'
WHERE task_code='ДЕМО-АП-22';
DO $$
DECLARE rule text;
BEGIN
    BEGIN
        UPDATE action_task SET status='назначено',closed_on=NULL WHERE task_code='ДЕМО-АП-22';
        RAISE EXCEPTION 'FAIL: закрытое поручение переоткрыто';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS rule = CONSTRAINT_NAME;
        IF rule IS DISTINCT FROM 'task_transition' THEN RAISE; END IF;
        RAISE NOTICE 'PASS: обратный переход отклонён';
    END;
END $$;
SELECT 'после' AS stage,t.task_code,h.old_status,h.new_status,h.changed_by,h.changed_at
FROM action_task t JOIN task_status_history h USING(task_id)
WHERE t.task_code='ДЕМО-АП-22' ORDER BY h.history_id;

\if :{?keep}
  \if :keep
    COMMIT;
  \else
    ROLLBACK;
  \endif
\else
  ROLLBACK;
\endif
