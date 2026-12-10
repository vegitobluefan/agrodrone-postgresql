-- Сколько поручений зарегистрировал каждый агроном и как быстро они закрываются? Распределение нагрузки.
-- Без параметров. Ожидаются 6 агрономов; суммарные значения совпадают с 410 поручениями.
SELECT a.full_name,count(t.task_id) AS tasks,
       count(*) FILTER (WHERE t.status='назначено') AS assigned,
       count(*) FILTER (WHERE t.status='выполняется') AS in_progress,
       count(*) FILTER (WHERE t.status='закрыто') AS closed,
       count(*) FILTER (WHERE t.status='отменено') AS cancelled,
       round(avg(t.closed_on-(t.created_at AT TIME ZONE 'UTC')::date),1) AS avg_close_days
FROM agro.agronomist a LEFT JOIN agro.action_task t ON t.created_by=a.agronomist_id
GROUP BY a.agronomist_id ORDER BY tasks DESC,a.full_name;
