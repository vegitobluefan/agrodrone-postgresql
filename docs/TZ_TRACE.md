# Карта требований кейса «Агродрон»

Команды Make выполняются из каталога проекта. Для SQL-фрагментов используйте `bash scripts/run_all.sh psql`. При включённом `ON_ERROR_STOP` ожидаемая ошибка SQL даёт код выхода 3.

| Пункт ТЗ | Реализация | Как проверить |
|---|---|---|
| Кейс и номинация «PostgreSQL для интеллектуальной техники и мониторинга» | `README.md`, `docs/PROCESS.md:3` | `make up` → `PostgreSQL 16.16`; `make query Q=q01` → П-16, 39 открытых проблем |
| Цель: метаданные полётов, результаты обследования, действия агронома | `sql/01_tables.sql:80`, `:110`, `:137`, `:164`, `:200` | `make test` → совпали реквизиты всех 2 798 строк, в том числе 216 наземных актов |
| Ключевые объекты: рейс, наблюдение, мероприятие; история и открытые проблемы | `sql/04_views.sql:4`, `sql/03_triggers.sql:108` | `make query Q=q03` → 13 записей зоны; `make query Q=q01` → 10 полей; `make op OP=23` → три записи аудита |
| Роль команды: данные дистанционного мониторинга | `docs/PROCESS.md:3`, `ops/21_create_flight.sql:6` | `make op OP=21` → работа под `agro_operator`, дата и пилот, 4 кадра и 8 наблюдений |
| Field → `agro.field` | `sql/01_tables.sql:21`, `docs/DICTIONARY.md:5` | `SELECT count(*) FROM agro.field;` → `18` |
| Drone → `agro.drone` | `sql/01_tables.sql:52`, `docs/DICTIONARY.md:5` | `SELECT count(*) FROM agro.drone;` → `9` |
| Pilot → `agro.pilot` | `sql/01_tables.sql:64`, `docs/DICTIONARY.md:5` | `SELECT count(*) FROM agro.pilot;` → `7` |
| Flight → `agro.flight` | `sql/01_tables.sql:80`, `docs/DICTIONARY.md:5` | `SELECT count(*) FROM agro.flight;` → `252` |
| ImageRecord → `agro.image_record` | `sql/01_tables.sql:110`, `docs/DICTIONARY.md:5` | `SELECT count(*) FROM agro.image_record;` → `960` |
| Observation → `agro.observation` | `sql/01_tables.sql:137`, `docs/DICTIONARY.md:5` | `SELECT count(*) FROM agro.observation;` → `1920` |
| IssueType → `agro.issue_type` | `sql/01_tables.sql:127`, `docs/DICTIONARY.md:5` | `SELECT count(*) FROM agro.issue_type;` → `6` |
| ActionTask → `agro.action_task` | `sql/01_tables.sql:164`, `docs/DICTIONARY.md:5` | `SELECT count(*) FROM agro.action_task;` → `410` |
| Администратор | `sql/00_roles_and_schema.sql:24`, `tests/02_roles_test.sql` | `SET ROLE agro_admin`; `CREATE TABLE agro.permission_probe(id int)` → 0; `SELECT * FROM stg.rapport` → `42501`, нет доступа к `stg` |
| Агроном | `sql/05_grants.sql:10`, `tests/02_roles_test.sql` | `SET ROLE agro_agronomist`; вставка поручения → `назначено`; `INSERT INTO agro.flight DEFAULT VALUES` → `42501` |
| Инженер | `sql/05_grants.sql:14`, `tests/02_roles_test.sql` | `SET ROLE agro_engineer`; изменение статуса AS-01 → `на обслуживании`; `UPDATE agro.observation SET ndvi=.3 WHERE false` → `42501` |
| Оператор БПЛА | `sql/05_grants.sql:19`, `ops/21_create_flight.sql:6` | `SET ROLE agro_operator`; вставка рейса → `AUDIT-REIS`; `INSERT INTO agro.action_task DEFAULT VALUES` → `42501` |
| Общедоступные права | `sql/05_grants.sql:4`, `tests/02_roles_test.sql` | `SET ROLE agro_public_probe`; `SELECT * FROM agro.flight` → `42501`, нет доступа к `agro`. Матрица сверена по `information_schema.role_table_grants` и `column_privileges`. |
| С1. Создать вылет с датой, оператором, дроном и полем | `ops/21_create_flight.sql:6`, `:9` | `make op OP=21 KEEP=1` → `ДЕМО-РЕЙС-21`, `2026-08-20`, А. П. Федоров, AS-06, П-08 |
| С2. Внести оценки нескольких участков и категории проблем | `ops/21_create_flight.sql:21` | `make op OP=21 KEEP=1` → 4 кадра, 8 наблюдений; 1А — вероятный водный стресс, 2Б — неоднородность растительности |
| С3. Поставить мероприятие в работу и обновить статус | `ops/22_create_tasks.sql:7`, `ops/23_task_lifecycle.sql:15` | `make op OP=22 KEEP=1`, затем `make op OP=23 KEEP=1` → назначено → выполняется → закрыто; `PASS: обратный переход отклонён` |
| В1. На каких полях больше всего открытых проблем? | `queries/q01_open_problems.sql:7`, `README.md` | `make query Q=q01`; `limit=3`, `limit=18` → 10, 3, 18 строк. П-16 → 39, П-14 → 28. Независимый `NOT EXISTS` совпал. |
| В2. Какие наблюдения имеют NDVI ниже выбранного порога? | `queries/q02_low_ndvi.sql:7` | `make query Q=q02` с `threshold=0.3`, `0.4`, `0.5` → 191, 431, 756. Прямой подсчёт из CSV со строгим `<` совпал. |
| В3. Какие вылеты и снимки относятся к проблемному участку? | `queries/q03_zone_history.sql:3` | `make query Q=q03` → П-08/1А, 13; `bash scripts/run_all.sh query q03 -v field_code=П-16 -v zone_code=2А` → 13; П-11/3Б → 14. Путь кадра уникален в каждой выборке. |
| В4. Какие мероприятия незавершены дольше срока? | `queries/q04_overdue_tasks.sql:7`, `README.md` | `make query Q=q04` с `days=14`, `7`, `30` на `2026-08-31` → 200, 214, 129; поиск `CURRENT_DATE` и `now()` по SQL → совпадений 0 |
| Б1. Конец позже начала | `sql/01_tables.sql:93`, `ops/25_wrong_inserts.sql:7` | `INSERT INTO flight …` с `end_ts=start_ts` и `end_ts<start_ts` → обе `23514 flight_time_order` |
| Б2. Уникальный идентификатор снимка | `sql/01_tables.sql:110`, `ops/25_wrong_inserts.sql` | Повтор пути → `23505 image_record_file_path_key`; повтор номера в том же рейсе → `23505 frame_per_flight` |
| Б3. NDVI в диапазоне от −1 до 1 | `sql/01_tables.sql:142`, `tests/01_constraints_test.sql` | Значения −1 и 1 допустимы; ±1,001, ±1,5 и NaN → `23514 ndvi_valid`; NULL → `23502 observation.ndvi`. В исходной дешифровке показатель есть в каждой строке. |
| Б4. Метаданные и путь без содержимого снимков и ГИС | `sql/01_tables.sql:110`, `README.md`, `tests/01_constraints_test.sql` | Каталожные проверки: `bytea`/OID-колонок, large objects и PostGIS — 0. `SELECT image_data FROM agro.image_record` → `42703`; двоичный TIFF-литерал в `file_path` → `23514 image_path_valid`. |
| Четыре CSV и памятка | `data/`, `sql/10_staging.sql`, `tests/03_reconcile.sql:1` | `make test` → сверены 252 + 1 920 + 410 + 216 строк; сравнение SHA-256 исходных и поставляемых файлов совпало |
| Сдача ZIP до 524 288 000 байт | `scripts/dist.py`, `README.md` | `make dist`, `unzip -t` и сверка списка файлов. Лимит проверяет скрипт сборки. |
