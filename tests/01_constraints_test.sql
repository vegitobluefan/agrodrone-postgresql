
BEGIN;
SET LOCAL search_path = agro, public, pg_catalog;
SET LOCAL TIME ZONE 'Pacific/Honolulu';
\ir expect_changes.sql
SELECT pg_temp.try_change('Конец раньше начала', $change$UPDATE flight SET status='выполнен',end_ts=start_ts-interval '1 second' WHERE flight_id=(SELECT min(flight_id) FROM flight WHERE status='отменён')$change$, '23514', 'flight_time_order');
SELECT pg_temp.try_change('NDVI больше единицы', $change$UPDATE observation SET ndvi=1.5 WHERE observation_id=(SELECT min(observation_id) FROM observation)$change$, '23514', 'ndvi_valid');
SELECT pg_temp.try_change('Дубликат пути', $change$UPDATE image_record SET file_path=(SELECT max(file_path) FROM image_record) WHERE image_id=(SELECT min(image_id) FROM image_record)$change$, '23505', 'image_record_file_path_key');
SELECT pg_temp.try_change('Зона другого поля', $change$UPDATE observation SET zone_id=(SELECT z.zone_id FROM field_zone z WHERE z.field_id<>
    (SELECT field_id FROM v_observation_full ORDER BY observation_id LIMIT 1) ORDER BY z.zone_id LIMIT 1) WHERE observation_id=(SELECT min(observation_id) FROM observation)$change$, '23514', 'observation_same_field');
SELECT pg_temp.try_change('Закрыто без даты', $change$INSERT INTO action_task(task_code,created_at,created_by,action_type_id,urgency,due_date,status)
SELECT 'TEST-NULL-CLOSE',created_at,created_by,action_type_id,urgency,due_date,'закрыто' FROM action_task ORDER BY task_id LIMIT 1$change$, '23514', 'task_closed_status');
SELECT pg_temp.try_change('Попытка наблюдения через новый кадр отменённого рейса', $change$WITH bad_frame AS (INSERT INTO image_record(flight_id,frame_no,file_path,captured_at)
SELECT flight_id,1,'test/cancelled',start_ts FROM flight WHERE status='отменён' ORDER BY flight_id LIMIT 1 RETURNING image_id,flight_id)
INSERT INTO observation(image_id,zone_id,issue_type_id,ndvi,quality,control_priority)
SELECT i.image_id,z.zone_id,it.issue_type_id,.2,'пригоден для анализа','срочно'
FROM bad_frame i JOIN flight f USING(flight_id)
JOIN field_zone z ON z.field_id=f.field_id AND z.zone_code='1А'
JOIN issue_type it ON it.name='вероятный водный стресс'$change$, '23514', 'image_in_flight_window');
SELECT pg_temp.try_change('Равные начало и конец', $change$UPDATE flight SET status='выполнен',end_ts=start_ts WHERE flight_id=(SELECT min(flight_id) FROM flight WHERE status='отменён')$change$, '23514', 'flight_time_order');
SELECT pg_temp.try_change('Площадь поля больше нуля', $change$UPDATE field SET area_ha=0 WHERE field_id=(SELECT min(field_id) FROM field)$change$, '23514', 'field_area_positive');
SELECT pg_temp.try_change('Площадь зоны больше нуля', $change$UPDATE field_zone SET area_ha=-1 WHERE zone_id=(SELECT min(zone_id) FROM field_zone)$change$, '23514', 'zone_area_positive');
SELECT pg_temp.try_change('Код зоны', $change$UPDATE field_zone SET zone_code='5В' WHERE zone_id=(SELECT min(zone_id) FROM field_zone)$change$, '23514', 'zone_code_valid');
SELECT pg_temp.try_change('Статус дрона', $change$UPDATE drone SET status='неизвестно' WHERE drone_id=(SELECT min(drone_id) FROM drone)$change$, '23514', 'drone_status_valid');
SELECT pg_temp.try_change('Смена', $change$UPDATE flight SET shift_no=4 WHERE flight_id=(SELECT min(flight_id) FROM flight)$change$, '23514', 'flight_shift_valid');
SELECT pg_temp.try_change('Статус рейса', $change$UPDATE flight SET status='статус вне справочника',end_ts=NULL WHERE flight_id=(SELECT min(flight_id) FROM flight)$change$, '23514', 'flight_existing_frames');
SELECT pg_temp.try_change('Статус рейса вне списка без кадров', $change$UPDATE flight SET status='статус вне справочника' WHERE flight_code=(SELECT min(flight_code) FROM flight WHERE status='отменён')$change$, '23514', 'flight_status_valid');
SELECT pg_temp.try_change('Выполненный рейс без даты окончания', $change$UPDATE flight SET status='выполнен' WHERE flight_code=(SELECT min(flight_code) FROM flight WHERE status='отменён')$change$, '23514', 'flight_end_status');
SELECT pg_temp.try_change('Отменённый рейс с датой окончания', $change$UPDATE flight SET end_ts=start_ts+interval '1 hour' WHERE flight_code=(SELECT min(flight_code) FROM flight WHERE status='отменён')$change$, '23514', 'flight_end_status');
SELECT pg_temp.try_change('Отмена рейса, к которому привязаны снимки', $change$UPDATE flight SET status='отменён',end_ts=NULL WHERE flight_id=(SELECT min(flight_id) FROM flight)$change$, '23514', 'flight_existing_frames');
SELECT pg_temp.try_change('Сужение окна рейса с кадровыми отметками', $change$UPDATE flight SET end_ts=start_ts+interval '1 second' WHERE flight_id=(SELECT min(flight_id) FROM flight)$change$, '23514', 'flight_existing_frames');
SELECT pg_temp.try_change('Номер кадра', $change$UPDATE image_record SET frame_no=5 WHERE image_id=(SELECT min(image_id) FROM image_record)$change$, '23514', 'frame_number_valid');
SELECT pg_temp.try_change('Выход кадра за окно', $change$UPDATE image_record SET captured_at=timestamptz '2026-01-01+00' WHERE image_id=(SELECT min(image_id) FROM image_record)$change$, '23514', 'image_in_flight_window');
SELECT pg_temp.try_change('Хронология кадра принимает левую границу', $change$UPDATE image_record SET captured_at=(SELECT f.start_ts FROM flight f WHERE f.flight_id=image_record.flight_id) WHERE image_id=(SELECT min(image_id) FROM image_record)$change$, NULL, NULL);
SELECT pg_temp.try_change('Хронология кадра принимает правую границу', $change$UPDATE image_record SET captured_at=(SELECT f.end_ts FROM flight f WHERE f.flight_id=image_record.flight_id) WHERE image_id=(SELECT min(image_id) FROM image_record)$change$, NULL, NULL);
SELECT pg_temp.try_change('Поле рейса неизменно', $change$UPDATE flight SET field_id=(SELECT max(field_id) FROM field) WHERE flight_id=(SELECT min(flight_id) FROM flight)$change$, '23514', 'flight_field_fixed');
SELECT pg_temp.try_change('Рейс кадра неизменен', $change$UPDATE image_record SET flight_id=(SELECT max(flight_id) FROM flight) WHERE image_id=(SELECT min(image_id) FROM image_record)$change$, '23514', 'image_flight_fixed');
SELECT pg_temp.try_change('Поле зоны неизменно', $change$UPDATE field_zone SET field_id=(SELECT max(field_id) FROM field) WHERE zone_id=(SELECT min(zone_id) FROM field_zone)$change$, '23514', 'zone_field_fixed');
SELECT pg_temp.try_change('NDVI меньше минус единицы', $change$UPDATE observation SET ndvi=-1.0001 WHERE observation_id=(SELECT min(observation_id) FROM observation)$change$, '23514', 'ndvi_valid');
SELECT pg_temp.try_change('NDVI дополнительно проверен сразу за границей, без округления', $change$UPDATE observation SET ndvi=1.0001 WHERE observation_id=(SELECT min(observation_id) FROM observation)$change$, '23514', 'ndvi_valid');
SELECT pg_temp.try_change('NDVI принимает минус единицу', $change$UPDATE observation SET ndvi=-1 WHERE observation_id=(SELECT min(observation_id) FROM observation)$change$, NULL, NULL);
SELECT pg_temp.try_change('NDVI принимает единицу', $change$UPDATE observation SET ndvi=1 WHERE observation_id=(SELECT min(observation_id) FROM observation)$change$, NULL, NULL);
SELECT pg_temp.try_change('Категория качества', $change$UPDATE observation SET quality='неизвестно' WHERE observation_id=(SELECT min(observation_id) FROM observation)$change$, '23514', 'quality_valid');
SELECT pg_temp.try_change('Приоритет контроля', $change$UPDATE observation SET control_priority='неизвестно' WHERE observation_id=(SELECT min(observation_id) FROM observation)$change$, '23514', 'control_priority_valid');
SELECT pg_temp.try_change('Срочность поручения', $change$UPDATE action_task SET urgency='неизвестно' WHERE task_id=(SELECT min(task_id) FROM action_task)$change$, '23514', 'task_urgency_valid');
SELECT pg_temp.try_change('Статус поручения при изменении', $change$INSERT INTO action_task(task_code,created_at,created_by,action_type_id,urgency,due_date,status)
SELECT 'TEST-NO-STATUS',created_at,created_by,action_type_id,urgency,due_date,'неизвестно' FROM action_task ORDER BY task_id LIMIT 1$change$, '23514', 'task_status_valid');
SELECT pg_temp.try_change('План раньше регистрации', $change$UPDATE action_task SET due_date=(created_at AT TIME ZONE 'UTC')::date-1 WHERE task_id=(SELECT min(task_id) FROM action_task)$change$, '23514', 'task_due_order');
SELECT pg_temp.try_change('Закрытие раньше регистрации', $change$UPDATE action_task SET closed_on=(created_at AT TIME ZONE 'UTC')::date-1 WHERE task_code=(SELECT min(task_code) FROM action_task WHERE status='закрыто')$change$, '23514', 'task_closed_order');
SELECT pg_temp.try_change('Дата закрытия у активной задачи', $change$UPDATE action_task SET closed_on=due_date WHERE task_id=(SELECT min(task_id) FROM action_task)$change$, '23514', 'task_closed_status');
SELECT pg_temp.try_change('Закрытие из назначено пропускает этап', $change$UPDATE action_task SET status='закрыто',closed_on=due_date WHERE task_code=(SELECT min(task_code) FROM action_task WHERE status='назначено')$change$, '23514', 'task_transition');
SELECT pg_temp.try_change('Возврат из отменено', $change$UPDATE action_task SET status='назначено' WHERE task_code=(SELECT min(task_code) FROM action_task WHERE status='отменено')$change$, '23514', 'task_transition');
SELECT pg_temp.try_change('Возврат из закрыто', $change$UPDATE action_task SET status='назначено',closed_on=NULL WHERE task_code=(SELECT min(task_code) FROM action_task WHERE status='закрыто')$change$, '23514', 'task_transition');
SELECT pg_temp.try_change('Назначено → выполняется', $change$UPDATE action_task SET status='выполняется' WHERE task_code=(SELECT min(task_code) FROM action_task WHERE status='назначено')$change$, NULL, NULL);
SELECT pg_temp.try_change('Назначено → отменено', $change$UPDATE action_task SET status='отменено' WHERE task_code=(SELECT min(task_code) FROM action_task WHERE status='назначено')$change$, NULL, NULL);
SELECT pg_temp.try_change('Выполняется → отменено', $change$UPDATE action_task SET status='отменено' WHERE task_code=(SELECT min(task_code) FROM action_task WHERE status='выполняется')$change$, NULL, NULL);
SELECT pg_temp.try_change('Выполняется → закрыто', $change$UPDATE action_task SET status='закрыто',closed_on=due_date WHERE task_code=(SELECT min(task_code) FROM action_task WHERE status='выполняется')$change$, NULL, NULL);
SELECT pg_temp.try_change('Фаза роста', $change$UPDATE ground_inspection SET growth_phase='неизвестно' WHERE inspection_id=(SELECT min(inspection_id) FROM ground_inspection)$change$, '23514', 'growth_phase_valid');
SELECT pg_temp.try_change('Внешняя оценка', $change$UPDATE ground_inspection SET condition='неизвестно' WHERE inspection_id=(SELECT min(inspection_id) FROM ground_inspection)$change$, '23514', 'inspection_condition_valid');
SELECT pg_temp.try_change('Рекомендация', $change$UPDATE ground_inspection SET recommendation='неизвестно' WHERE inspection_id=(SELECT min(inspection_id) FROM ground_inspection)$change$, '23514', 'recommendation_valid');
SELECT pg_temp.try_change('Влажность ниже 0', $change$UPDATE ground_inspection SET soil_moisture_pct=-.01 WHERE inspection_id=(SELECT min(inspection_id) FROM ground_inspection)$change$, '23514', 'moisture_valid');
SELECT pg_temp.try_change('Влажность выше 100', $change$UPDATE ground_inspection SET soil_moisture_pct=100.01 WHERE inspection_id=(SELECT min(inspection_id) FROM ground_inspection)$change$, '23514', 'moisture_valid');
SELECT pg_temp.try_change('Нулевая влажность', $change$UPDATE ground_inspection SET soil_moisture_pct=0 WHERE inspection_id=(SELECT min(inspection_id) FROM ground_inspection)$change$, NULL, NULL);
SELECT pg_temp.try_change('Влажность 100%', $change$UPDATE ground_inspection SET soil_moisture_pct=100 WHERE inspection_id=(SELECT min(inspection_id) FROM ground_inspection)$change$, NULL, NULL);
SELECT pg_temp.try_change('Рейс акта с другого поля', $change$UPDATE ground_inspection SET related_flight_id=(SELECT min(f.flight_id) FROM flight f WHERE f.field_id<>ground_inspection.field_id) WHERE inspection_id=(SELECT min(inspection_id) FROM ground_inspection)$change$, '23514', 'inspection_same_field');
SELECT pg_temp.try_change('У акта необязательный рейс', $change$UPDATE ground_inspection SET related_flight_id=NULL WHERE inspection_id=(SELECT min(inspection_id) FROM ground_inspection)$change$, NULL, NULL);
SELECT pg_temp.try_change('Пропущенный обязательный NDVI', $change$UPDATE observation SET ndvi=NULL WHERE observation_id=(SELECT min(observation_id) FROM observation)$change$, '23502', NULL);
SELECT pg_temp.try_change('Дублирование зоны кадра', $change$INSERT INTO observation(image_id,zone_id,issue_type_id,ndvi,quality,control_priority) SELECT image_id,zone_id,issue_type_id,ndvi,quality,control_priority FROM observation LIMIT 1$change$, '23505', 'observation_per_zone');
SELECT pg_temp.try_change('Дублирование зоны поля', $change$INSERT INTO field_zone(field_id,zone_code,area_ha) SELECT field_id,zone_code,area_ha FROM field_zone LIMIT 1$change$, '23505', 'zone_per_field');
SELECT pg_temp.try_change('Дублирование номера кадра', $change$INSERT INTO image_record(flight_id,frame_no,file_path,captured_at) SELECT flight_id,frame_no,'test/unique-frame',captured_at FROM image_record LIMIT 1$change$, '23505', 'frame_per_flight');
SELECT pg_temp.try_change('Дублирование пары M:N', $change$INSERT INTO task_observation SELECT * FROM task_observation LIMIT 1$change$, '23505', 'task_observation_pkey');
SELECT pg_temp.try_change('Можно добавить второе наблюдение к поручению', $change$INSERT INTO task_observation SELECT t.task_id,o.observation_id FROM action_task t CROSS JOIN observation o WHERE NOT EXISTS (SELECT 1 FROM task_observation l WHERE l.task_id=t.task_id AND l.observation_id=o.observation_id) LIMIT 1$change$, NULL, NULL);
SELECT pg_temp.try_change('Ссылка на отсутствующий тип проблемы', $change$UPDATE observation SET issue_type_id=-1 WHERE observation_id=(SELECT min(observation_id) FROM observation)$change$, '23503', 'observation_issue_type_id_fkey');
SELECT pg_temp.try_change('Удаление использованного пилота', $change$DELETE FROM pilot WHERE pilot_id=(SELECT min(pilot_id) FROM flight)$change$, '23503', 'flight_pilot_id_fkey');
SELECT pg_temp.try_change('Удаление использованного рейса из акта', $change$DELETE FROM flight WHERE flight_id=(SELECT min(related_flight_id) FROM ground_inspection)$change$, '23503', 'ground_inspection_related_flight_id_fkey');
SELECT pg_temp.try_change('Бизнес-ключ farm.name', $change$UPDATE farm SET name=(SELECT name FROM farm ORDER BY farm_id DESC LIMIT 1) WHERE farm_id=(SELECT min(farm_id) FROM farm)$change$, '23505', 'farm_name_key');
SELECT pg_temp.try_change('Бизнес-ключ crop.name', $change$UPDATE crop SET name=(SELECT name FROM crop ORDER BY crop_id DESC LIMIT 1) WHERE crop_id=(SELECT min(crop_id) FROM crop)$change$, '23505', 'crop_name_key');
SELECT pg_temp.try_change('Бизнес-ключ field.field_code', $change$UPDATE field SET field_code=(SELECT field_code FROM field ORDER BY field_id DESC LIMIT 1) WHERE field_id=(SELECT min(field_id) FROM field)$change$, '23505', 'field_field_code_key');
SELECT pg_temp.try_change('Бизнес-ключ drone.drone_code', $change$UPDATE drone SET drone_code=(SELECT drone_code FROM drone ORDER BY drone_id DESC LIMIT 1) WHERE drone_id=(SELECT min(drone_id) FROM drone)$change$, '23505', 'drone_drone_code_key');
SELECT pg_temp.try_change('Бизнес-ключ pilot.full_name', $change$UPDATE pilot SET full_name=(SELECT full_name FROM pilot ORDER BY pilot_id DESC LIMIT 1) WHERE pilot_id=(SELECT min(pilot_id) FROM pilot)$change$, '23505', 'pilot_full_name_key');
SELECT pg_temp.try_change('Бизнес-ключ agronomist.full_name', $change$UPDATE agronomist SET full_name=(SELECT full_name FROM agronomist ORDER BY agronomist_id DESC LIMIT 1) WHERE agronomist_id=(SELECT min(agronomist_id) FROM agronomist)$change$, '23505', 'agronomist_full_name_key');
SELECT pg_temp.try_change('Бизнес-ключ flight.flight_code', $change$UPDATE flight SET flight_code=(SELECT flight_code FROM flight ORDER BY flight_id DESC LIMIT 1) WHERE flight_id=(SELECT min(flight_id) FROM flight)$change$, '23505', 'flight_flight_code_key');
SELECT pg_temp.try_change('Бизнес-ключ flight.log_no', $change$UPDATE flight SET log_no=(SELECT log_no FROM flight ORDER BY flight_id DESC LIMIT 1) WHERE flight_id=(SELECT min(flight_id) FROM flight)$change$, '23505', 'flight_log_no_key');
SELECT pg_temp.try_change('Бизнес-ключ issue_type.name', $change$UPDATE issue_type SET name=(SELECT name FROM issue_type ORDER BY issue_type_id DESC LIMIT 1) WHERE issue_type_id=(SELECT min(issue_type_id) FROM issue_type)$change$, '23505', 'issue_type_name_key');
SELECT pg_temp.try_change('Бизнес-ключ action_type.name', $change$UPDATE action_type SET name=(SELECT name FROM action_type ORDER BY action_type_id DESC LIMIT 1) WHERE action_type_id=(SELECT min(action_type_id) FROM action_type)$change$, '23505', 'action_type_name_key');
SELECT pg_temp.try_change('Бизнес-ключ action_task.task_code', $change$UPDATE action_task SET task_code=(SELECT task_code FROM action_task ORDER BY task_id DESC LIMIT 1) WHERE task_id=(SELECT min(task_id) FROM action_task)$change$, '23505', 'action_task_task_code_key');
SELECT pg_temp.try_change('Бизнес-ключ ground_inspection.act_code', $change$UPDATE ground_inspection SET act_code=(SELECT act_code FROM ground_inspection ORDER BY inspection_id DESC LIMIT 1) WHERE inspection_id=(SELECT min(inspection_id) FROM ground_inspection)$change$, '23505', 'ground_inspection_act_code_key');
SELECT pg_temp.try_change('Пустой field.field_code', $change$UPDATE field SET field_code=chr(9)||' ' WHERE field_id=(SELECT min(field_id) FROM field)$change$, '23514', 'field_code_present');
SELECT pg_temp.try_change('Пустой drone.drone_code', $change$UPDATE drone SET drone_code=chr(9)||' ' WHERE drone_id=(SELECT min(drone_id) FROM drone)$change$, '23514', 'drone_code_present');
SELECT pg_temp.try_change('Пустой flight.flight_code', $change$UPDATE flight SET flight_code=chr(9)||' ' WHERE flight_id=(SELECT min(flight_id) FROM flight)$change$, '23514', 'flight_code_present');
SELECT pg_temp.try_change('Пустой flight.log_no', $change$UPDATE flight SET log_no=chr(9)||' ' WHERE flight_id=(SELECT min(flight_id) FROM flight)$change$, '23514', 'flight_log_present');
SELECT pg_temp.try_change('Пустой action_task.task_code', $change$UPDATE action_task SET task_code=chr(9)||' ' WHERE task_id=(SELECT min(task_id) FROM action_task)$change$, '23514', 'task_code_present');
SELECT pg_temp.try_change('Пустой ground_inspection.act_code', $change$UPDATE ground_inspection SET act_code=chr(9)||' ' WHERE inspection_id=(SELECT min(inspection_id) FROM ground_inspection)$change$, '23514', 'act_code_present');
SELECT pg_temp.try_change('NaN площади поля', $change$UPDATE field SET area_ha='NaN' WHERE field_id=(SELECT min(field_id) FROM field)$change$, '23514', 'field_area_positive');
SELECT pg_temp.try_change('NaN площади зоны', $change$UPDATE field_zone SET area_ha='NaN' WHERE zone_id=(SELECT min(zone_id) FROM field_zone)$change$, '23514', 'zone_area_positive');
SELECT pg_temp.try_change('Пустой путь к снимку', $change$UPDATE image_record SET file_path='  ' WHERE image_id=(SELECT min(image_id) FROM image_record)$change$, '23514', 'image_path_valid');
SELECT pg_temp.try_change('Двоичный литерал как путь к снимку', $change$UPDATE image_record SET file_path=decode('49492a00','hex') WHERE image_id=(SELECT min(image_id) FROM image_record)$change$, '23514', 'image_path_valid');
SELECT pg_temp.try_change('NDVI = −1,001', $change$UPDATE observation SET ndvi=-1.001 WHERE observation_id=(SELECT min(observation_id) FROM observation)$change$, '23514', 'ndvi_valid');
SELECT pg_temp.try_change('NDVI = 1,001', $change$UPDATE observation SET ndvi=1.001 WHERE observation_id=(SELECT min(observation_id) FROM observation)$change$, '23514', 'ndvi_valid');
SELECT pg_temp.try_change('NDVI = −1,5', $change$UPDATE observation SET ndvi=-1.5 WHERE observation_id=(SELECT min(observation_id) FROM observation)$change$, '23514', 'ndvi_valid');
SELECT pg_temp.try_change('Закрыто → выполняется', $change$UPDATE action_task SET status='выполняется',closed_on=NULL WHERE task_code=(SELECT min(task_code) FROM action_task WHERE status='закрыто')$change$, '23514', 'task_transition');
SELECT pg_temp.try_change('RESTRICT дрона', $change$DELETE FROM drone WHERE drone_id=(SELECT min(drone_id) FROM flight)$change$, '23503', 'flight_drone_id_fkey');
SELECT pg_temp.try_change('RESTRICT поля', $change$DELETE FROM field WHERE field_id=(SELECT min(field_id) FROM field_zone)$change$, '23503', 'field_zone_field_id_fkey');
SELECT pg_temp.try_change('RESTRICT типа проблемы', $change$DELETE FROM issue_type WHERE issue_type_id=(SELECT min(issue_type_id) FROM observation)$change$, '23503', 'observation_issue_type_id_fkey');

INSERT INTO verification VALUES
    ('Положительные образцы: все декларативные ограничения схемы пройдены первичными строками',
     (SELECT count(*)=1920 FROM observation) AND (SELECT count(*)=410 FROM action_task),NULL),
    ('Каждая загруженная задача имеет запись аудита',
     (SELECT count(*)=410 FROM task_status_history WHERE old_status IS NULL),NULL);

-- Проверяем NOT NULL обновлением одной строки каждого обязательного не-identity столбца.
DO $$
DECLARE item record;
BEGIN
    FOR item IN
        SELECT table_name,column_name FROM information_schema.columns c
        JOIN information_schema.tables t USING(table_catalog,table_schema,table_name)
        WHERE c.table_schema='agro' AND t.table_type='BASE TABLE' AND c.is_nullable='NO'
          AND c.is_identity='NO'
    LOOP
        PERFORM pg_temp.try_change('NOT NULL '||item.table_name||'.'||item.column_name,
            format('UPDATE agro.%I SET %I=NULL WHERE ctid=(SELECT ctid FROM agro.%I ORDER BY ctid LIMIT 1)',
                   item.table_name,item.column_name,item.table_name),'23502');
    END LOOP;
END $$;
\ir report_changes.sql
ROLLBACK;
