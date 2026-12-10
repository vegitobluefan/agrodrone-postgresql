# Планы запросов

Планы получены на PostgreSQL 16.16 после `ANALYZE`. Для повторения выполните `bash scripts/run_all.sh query q02 -v explain=1`. Для других планов замените идентификатор на `q01` или `q04`.

- **q01.** Рейтинг обрабатывает 1 920 наблюдений через последовательное чтение. Хеш-антисоединение исключает наблюдения с закрытыми поручениями. Индекс `task_link_by_observation` поддерживает поиск оснований отдельного наблюдения и каскадное удаление.
- **q02.** Для порога 0,3 используется `Bitmap Index Scan on obs_by_ndvi`. Чтение таблицы возвращает 191 подходящую строку.
- **q04.** Последовательное чтение 410 поручений возвращает 200 строк. Частичный индекс `open_task_by_due` предназначен для отбора активных поручений по селективному сроку.

## Выдержки из EXPLAIN (ANALYZE, BUFFERS)

### q01

```text
Limit  (cost=134.84..134.86 rows=10 width=34) (actual time=1.521..1.525 rows=10 loops=1)
->  Hash Anti Join  (cost=30.03..111.73 rows=1453 width=8) (actual time=0.319..1.069 rows=435 loops=1)
->  Seq Scan on observation o  (cost=0.00..54.20 rows=1920 width=24) (actual time=0.007..0.255 rows=1920 loops=1)
```

### q02

```text
->  Bitmap Heap Scan on observation o  (cost=9.73..47.06 rows=187 width=75) (actual time=0.043..0.216 rows=191 loops=1)
->  Bitmap Index Scan on obs_by_ndvi  (cost=0.00..9.68 rows=187 width=0) (actual time=0.031..0.031 rows=191 loops=1)
Index Cond: (ndvi < 0.3)
```

### q04

```text
->  Seq Scan on action_task  (cost=0.00..18.23 rows=71 width=64) (actual time=0.025..0.170 rows=200 loops=1)
Filter: ((status = ANY ('{назначено,выполняется}'::text[])) AND (due_date < '2026-08-31'::date) AND (((created_at AT TIME ZONE 'UTC'::text))::date < '2026-08-17'::date))
Rows Removed by Filter: 210
```
