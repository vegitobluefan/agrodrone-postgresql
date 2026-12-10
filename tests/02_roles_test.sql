
BEGIN;
SET LOCAL search_path = agro, public, pg_catalog;
\ir expect_changes.sql
GRANT INSERT ON verification TO agro_admin, agro_agronomist, agro_engineer, agro_operator;

SET LOCAL ROLE agro_operator;
SELECT pg_temp.try_change('Оператор правит заметку рейса',
    'UPDATE flight SET dispatcher_note = dispatcher_note WHERE flight_id=(SELECT min(flight_id) FROM flight)');
SELECT pg_temp.try_change('Оператор правит наблюдение',
    'UPDATE observation SET ndvi=ndvi WHERE observation_id=(SELECT min(observation_id) FROM observation)');
SELECT pg_temp.try_change('Оператор не читает поручения','SELECT task_id FROM action_task LIMIT 1','42501');
SELECT pg_temp.try_change('Оператор не создаёт поручения',
    'INSERT INTO agro.action_task DEFAULT VALUES','42501');
SELECT pg_temp.try_change('Оператор не удаляет снимки','DELETE FROM image_record WHERE false','42501');
RESET ROLE;

SET LOCAL ROLE agro_agronomist;
SELECT pg_temp.try_change('Агроном видит всю рабочую схему','SELECT * FROM v_open_problems LIMIT 1');
SELECT pg_temp.try_change('Агроном создаёт поручение и срабатывает аудит',
    $stmt$INSERT INTO action_task(task_code,created_at,created_by,action_type_id,urgency,due_date)
    SELECT 'TEST-ROLE-AG',created_at,created_by,action_type_id,urgency,due_date FROM action_task LIMIT 1$stmt$);
SELECT pg_temp.try_change('Агроном правит акт','UPDATE ground_inspection SET recommendation=recommendation WHERE inspection_id=(SELECT min(inspection_id) FROM ground_inspection)');
SELECT pg_temp.try_change('Агроном не создаёт рейсы',
    'INSERT INTO agro.flight DEFAULT VALUES','42501');
SELECT pg_temp.try_change('Агроном не изменяет рейсы','UPDATE flight SET end_ts=NULL WHERE false','42501');
SELECT pg_temp.try_change('Агроном не правит аудит','DELETE FROM task_status_history WHERE false','42501');
RESET ROLE;

SET LOCAL ROLE agro_engineer;
SELECT pg_temp.try_change('Инженер изменяет статус аппарата',
    $stmt$UPDATE drone SET status='на обслуживании' WHERE drone_code='AS-01'$stmt$);
SELECT pg_temp.try_change('Инженер записывает обслуживание',
    $stmt$INSERT INTO drone_maintenance(drone_id,performed_on,work_type,performed_by)
    SELECT drone_id,date '2026-08-31','Тест прав','Тестовый исполнитель' FROM drone LIMIT 1$stmt$);
SELECT pg_temp.try_change('Инженер не меняет модель аппарата','UPDATE drone SET model_name=NULL WHERE false','42501');
SELECT pg_temp.try_change('Инженер не меняет рейсы','UPDATE flight SET route_code=NULL WHERE false','42501');
SELECT pg_temp.try_change('Инженер не меняет наблюдения','UPDATE agro.observation SET ndvi=.3 WHERE false','42501');
SELECT pg_temp.try_change('Инженер не читает наблюдения','SELECT * FROM observation LIMIT 1','42501');
RESET ROLE;

SET LOCAL ROLE agro_admin;
SELECT pg_temp.try_change('Администратор управляет структурой схемы',
    'CREATE TABLE agro.permission_probe(id int)', require_rows => false);
SELECT pg_temp.try_change('Администратор рабочей схемы не читает staging','SELECT * FROM stg.rapport LIMIT 1','42501');
RESET ROLE;

CREATE ROLE agro_public_probe NOLOGIN;
GRANT INSERT ON verification TO agro_public_probe;
SET LOCAL ROLE agro_public_probe;
SELECT pg_temp.try_change('Гость с правами PUBLIC не читает рейсы','SELECT * FROM agro.flight LIMIT 1','42501');
RESET ROLE;

INSERT INTO verification
SELECT 'Триггеры ищут рабочие таблицы до временных',
       count(*)=7 AND bool_and(proconfig @> ARRAY['search_path=pg_catalog, agro, pg_temp']),NULL
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname='agro' AND p.prorettype='trigger'::regtype;

-- Проверка матрицы по всем объектам, включая VIEW и выдачу прав PUBLIC.
WITH subjects AS (
    SELECT * FROM (VALUES ('agro_agronomist'),('agro_engineer'),('agro_operator')) AS r(role_name)
), objects AS (
    SELECT c.oid,c.relname FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='agro' AND c.relkind IN ('r','v')
), privileges AS (
    SELECT unnest(ARRAY['SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER']) AS verb
), matrix AS (
    SELECT role_name,relname,verb,has_table_privilege(role_name,oid,verb) AS actual,
       CASE
         WHEN role_name='agro_agronomist' AND verb='SELECT' THEN true
         WHEN role_name='agro_agronomist' AND verb IN ('INSERT','UPDATE')
            AND relname IN ('action_task','task_observation','ground_inspection') THEN true
         WHEN role_name='agro_engineer' AND verb='SELECT'
            AND relname IN ('flight','drone','drone_maintenance') THEN true
         WHEN role_name='agro_engineer' AND verb IN ('INSERT','UPDATE')
            AND relname='drone_maintenance' THEN true
         WHEN role_name='agro_operator' AND verb='SELECT'
            AND relname IN ('farm','crop','field','field_zone','drone','pilot','issue_type','flight',
                            'image_record','observation','v_observation_full') THEN true
         WHEN role_name='agro_operator' AND verb IN ('INSERT','UPDATE')
            AND relname IN ('flight','image_record','observation') THEN true
         ELSE false
       END AS expected
    FROM subjects CROSS JOIN objects CROSS JOIN privileges
)
INSERT INTO verification
SELECT concat_ws(' / ',role_name,relname,verb),actual=expected,
       format('actual=%s expected=%s',actual,expected) FROM matrix;

INSERT INTO verification
SELECT 'Инженер UPDATE drone.'||attname,
       has_column_privilege('agro_engineer','agro.drone',attname,'UPDATE')=(attname='status'),NULL
FROM pg_attribute WHERE attrelid='agro.drone'::regclass AND attnum>0 AND NOT attisdropped;

INSERT INTO verification
SELECT 'PUBLIC не имеет доступа к схемам и рабочим таблицам',NOT EXISTS (
    SELECT 1 FROM pg_namespace n CROSS JOIN LATERAL aclexplode(n.nspacl) a
    WHERE n.nspname IN ('agro','stg') AND a.grantee=0
    UNION ALL
    SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    CROSS JOIN LATERAL aclexplode(c.relacl) a WHERE n.nspname='agro' AND a.grantee=0
),NULL;

INSERT INTO verification
SELECT 'Участник '||demo||' получает группу '||group_role,
       pg_has_role(demo,group_role,'USAGE') AND EXISTS (
           SELECT 1 FROM pg_roles WHERE rolname=demo AND rolcanlogin AND NOT rolsuper
       ),NULL
FROM (VALUES ('agro_demo_admin','agro_admin'),('agro_demo_agronomist','agro_agronomist'),
             ('agro_demo_operator','agro_operator'),('agro_demo_engineer','agro_engineer')) AS roles(demo,group_role);

\ir report_changes.sql
ROLLBACK;
