BEGIN;
SET LOCAL ROLE agro_admin;
SET LOCAL search_path = agro, pg_catalog;

CREATE TABLE farm (
    farm_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL UNIQUE
);
COMMENT ON TABLE farm IS 'Хозяйство';
COMMENT ON COLUMN farm.farm_id IS 'Идентификатор хозяйства';
COMMENT ON COLUMN farm.name IS 'Название хозяйства';

CREATE TABLE crop (
    crop_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL UNIQUE
);
COMMENT ON TABLE crop IS 'Справочник культур';
COMMENT ON COLUMN crop.crop_id IS 'Идентификатор культуры';
COMMENT ON COLUMN crop.name IS 'Название культуры';

CREATE TABLE field (
    field_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    field_code text NOT NULL UNIQUE CONSTRAINT field_code_present CHECK (field_code !~ '^[[:space:]]*$'),
    name text NOT NULL,
    contour_name text NOT NULL,
    farm_id bigint NOT NULL REFERENCES farm ON DELETE RESTRICT ON UPDATE RESTRICT,
    crop_id bigint NOT NULL REFERENCES crop ON DELETE RESTRICT ON UPDATE RESTRICT,
    area_ha numeric(8,2) NOT NULL CONSTRAINT field_area_positive CHECK (area_ha > 0 AND area_ha <> 'NaN'::numeric)
);
COMMENT ON TABLE field IS 'Поле в границах одного сезона';
COMMENT ON COLUMN field.field_id IS 'Идентификатор поля';
COMMENT ON COLUMN field.field_code IS 'Код поля в первичных документах';
COMMENT ON COLUMN field.name IS 'Название поля';
COMMENT ON COLUMN field.contour_name IS 'Наименование контура поля';
COMMENT ON COLUMN field.farm_id IS 'Хозяйство';
COMMENT ON COLUMN field.crop_id IS 'Культура сезона';
COMMENT ON COLUMN field.area_ha IS 'Площадь поля в гектарах';

CREATE TABLE field_zone (
    zone_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    field_id bigint NOT NULL REFERENCES field ON DELETE RESTRICT ON UPDATE RESTRICT,
    zone_code text NOT NULL CONSTRAINT zone_code_valid CHECK (zone_code ~ '^[1-4][АБ]$'),
    area_ha numeric(8,2) NOT NULL CONSTRAINT zone_area_positive CHECK (area_ha > 0 AND area_ha <> 'NaN'::numeric),
    CONSTRAINT zone_per_field UNIQUE (field_id,zone_code)
);
COMMENT ON TABLE field_zone IS 'Постоянная зона наблюдения на поле';
COMMENT ON COLUMN field_zone.zone_id IS 'Идентификатор зоны';
COMMENT ON COLUMN field_zone.field_id IS 'Поле зоны';
COMMENT ON COLUMN field_zone.zone_code IS 'Код зоны внутри поля';
COMMENT ON COLUMN field_zone.area_ha IS 'Площадь зоны по дешифровке, га';

CREATE TABLE drone (
    drone_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    drone_code text NOT NULL UNIQUE CONSTRAINT drone_code_present CHECK (drone_code !~ '^[[:space:]]*$'),
    model_name text NOT NULL,
    status text NOT NULL DEFAULT 'в эксплуатации' CONSTRAINT drone_status_valid CHECK (status IN ('в эксплуатации','на обслуживании','списан'))
);
COMMENT ON TABLE drone IS 'Беспилотный аппарат';
COMMENT ON COLUMN drone.drone_id IS 'Идентификатор беспилотника';
COMMENT ON COLUMN drone.drone_code IS 'Бортовой код';
COMMENT ON COLUMN drone.model_name IS 'Модель аппарата';
COMMENT ON COLUMN drone.status IS 'Текущее состояние техники';

CREATE TABLE pilot (
    pilot_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name text NOT NULL UNIQUE
);
COMMENT ON TABLE pilot IS 'Пилот по оперативному рапорту';
COMMENT ON COLUMN pilot.pilot_id IS 'Идентификатор пилота';
COMMENT ON COLUMN pilot.full_name IS 'Фамилия и инициалы как в рапорте';

CREATE TABLE agronomist (
    agronomist_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name text NOT NULL UNIQUE
);
COMMENT ON TABLE agronomist IS 'Агроном по поручениям и актам';
COMMENT ON COLUMN agronomist.agronomist_id IS 'Идентификатор агронома';
COMMENT ON COLUMN agronomist.full_name IS 'Фамилия и инициалы как в поручениях и актах';

CREATE TABLE flight (
    flight_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    flight_code text NOT NULL UNIQUE CONSTRAINT flight_code_present CHECK (flight_code !~ '^[[:space:]]*$'),
    log_no text NOT NULL UNIQUE CONSTRAINT flight_log_present CHECK (log_no !~ '^[[:space:]]*$'),
    field_id bigint NOT NULL REFERENCES field ON DELETE RESTRICT ON UPDATE RESTRICT,
    drone_id bigint NOT NULL REFERENCES drone ON DELETE RESTRICT ON UPDATE RESTRICT,
    pilot_id bigint NOT NULL REFERENCES pilot ON DELETE RESTRICT ON UPDATE RESTRICT,
    route_code text NOT NULL,
    shift_no smallint NOT NULL CONSTRAINT flight_shift_valid CHECK (shift_no BETWEEN 1 AND 3),
    start_ts timestamptz NOT NULL,
    end_ts timestamptz,
    status text NOT NULL CONSTRAINT flight_status_valid CHECK (status IN ('выполнен','отменён')),
    dispatcher_note text,
    CONSTRAINT flight_time_order CHECK (end_ts IS NULL OR end_ts > start_ts),
    CONSTRAINT flight_end_status CHECK ((end_ts IS NOT NULL) = (status = 'выполнен'))
);
COMMENT ON TABLE flight IS 'Вылет или зарегистрированная отмена';
COMMENT ON COLUMN flight.flight_id IS 'Идентификатор вылета';
COMMENT ON COLUMN flight.flight_code IS 'Код вылета для сопоставления документов';
COMMENT ON COLUMN flight.log_no IS 'Номер вахтенного листа';
COMMENT ON COLUMN flight.field_id IS 'Обследуемое поле';
COMMENT ON COLUMN flight.drone_id IS 'Аппарат рейса';
COMMENT ON COLUMN flight.pilot_id IS 'Пилот рейса';
COMMENT ON COLUMN flight.route_code IS 'Код маршрута';
COMMENT ON COLUMN flight.shift_no IS 'Номер смены';
COMMENT ON COLUMN flight.start_ts IS 'Начало вылета или плановое время отменённого, UTC';
COMMENT ON COLUMN flight.end_ts IS 'Окончание выполненного вылета, UTC';
COMMENT ON COLUMN flight.status IS 'Итог диспетчеризации';
COMMENT ON COLUMN flight.dispatcher_note IS 'Заметка дежурного';

CREATE TABLE image_record (
    image_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    flight_id bigint NOT NULL REFERENCES flight ON DELETE CASCADE ON UPDATE RESTRICT,
    frame_no smallint NOT NULL CONSTRAINT frame_number_valid CHECK (frame_no BETWEEN 1 AND 4),
    file_path text NOT NULL UNIQUE CONSTRAINT image_path_valid CHECK (
        file_path !~ '^[[:space:]]*$' AND file_path !~ '[[:cntrl:]]' AND strpos(file_path,chr(92))=0
    ),
    captured_at timestamptz NOT NULL,
    CONSTRAINT frame_per_flight UNIQUE (flight_id,frame_no)
);
COMMENT ON TABLE image_record IS 'Метаданные снимка; изображение хранится вне базы';
COMMENT ON COLUMN image_record.image_id IS 'Идентификатор снимка';
COMMENT ON COLUMN image_record.flight_id IS 'Вылет, в котором сделан снимок';
COMMENT ON COLUMN image_record.frame_no IS 'Номер кадра в вылете';
COMMENT ON COLUMN image_record.file_path IS 'Уникальный путь к файлу снимка';
COMMENT ON COLUMN image_record.captured_at IS 'Время кадра, UTC';

CREATE TABLE issue_type (
    issue_type_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL UNIQUE,
    is_problem boolean NOT NULL
);
COMMENT ON TABLE issue_type IS 'Классификатор выводов по наблюдениям';
COMMENT ON COLUMN issue_type.issue_type_id IS 'Идентификатор типа вывода';
COMMENT ON COLUMN issue_type.name IS 'Формулировка предварительного вывода';
COMMENT ON COLUMN issue_type.is_problem IS 'Требует ли вывод рассмотрения как проблема';

CREATE TABLE observation (
    observation_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    image_id bigint NOT NULL REFERENCES image_record ON DELETE CASCADE ON UPDATE RESTRICT,
    zone_id bigint NOT NULL REFERENCES field_zone ON DELETE RESTRICT ON UPDATE RESTRICT,
    issue_type_id bigint NOT NULL REFERENCES issue_type ON DELETE RESTRICT ON UPDATE RESTRICT,
    ndvi numeric NOT NULL CONSTRAINT ndvi_valid CHECK (ndvi BETWEEN -1 AND 1),
    quality text NOT NULL CONSTRAINT quality_valid CHECK (quality IN ('пригоден для анализа','частичная облачность','смазан / пересъёмка')),
    control_priority text NOT NULL CONSTRAINT control_priority_valid CHECK (control_priority IN ('не требует действий','проверить при обходе','срочно','повторить обследование')),
    CONSTRAINT observation_per_zone UNIQUE (image_id,zone_id)
);
COMMENT ON TABLE observation IS 'Дешифровка одной зоны на одном снимке';
COMMENT ON COLUMN observation.observation_id IS 'Идентификатор наблюдения';
COMMENT ON COLUMN observation.image_id IS 'Снимок фрагмента';
COMMENT ON COLUMN observation.zone_id IS 'Зона поля';
COMMENT ON COLUMN observation.issue_type_id IS 'Предварительный вывод';
COMMENT ON COLUMN observation.ndvi IS 'Нормализованный индекс растительности';
COMMENT ON COLUMN observation.quality IS 'Качество дешифровки конкретного фрагмента';
COMMENT ON COLUMN observation.control_priority IS 'Приоритет контрольного действия';

CREATE TABLE action_type (
    action_type_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL UNIQUE
);
COMMENT ON TABLE action_type IS 'Справочник указаний полевому подразделению';
COMMENT ON COLUMN action_type.action_type_id IS 'Идентификатор вида действия';
COMMENT ON COLUMN action_type.name IS 'Указание полевому подразделению';

CREATE TABLE action_task (
    task_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    task_code text NOT NULL UNIQUE CONSTRAINT task_code_present CHECK (task_code !~ '^[[:space:]]*$'),
    created_at timestamptz NOT NULL,
    created_by bigint NOT NULL REFERENCES agronomist ON DELETE RESTRICT ON UPDATE RESTRICT,
    action_type_id bigint NOT NULL REFERENCES action_type ON DELETE RESTRICT ON UPDATE RESTRICT,
    urgency text NOT NULL CONSTRAINT task_urgency_valid CHECK (urgency IN ('обычный','высокий')),
    due_date date NOT NULL,
    status text NOT NULL DEFAULT 'назначено' CONSTRAINT task_status_valid CHECK (status IN ('назначено','выполняется','закрыто','отменено')),
    closed_on date,
    result_note text,
    CONSTRAINT task_closed_status CHECK ((closed_on IS NOT NULL) = (status = 'закрыто')),
    CONSTRAINT task_due_order CHECK (due_date >= (created_at AT TIME ZONE 'UTC')::date),
    CONSTRAINT task_closed_order CHECK (closed_on IS NULL OR closed_on >= (created_at AT TIME ZONE 'UTC')::date)
);
COMMENT ON TABLE action_task IS 'Полевое поручение агроному';
COMMENT ON COLUMN action_task.task_id IS 'Идентификатор поручения';
COMMENT ON COLUMN action_task.task_code IS 'Номер поручения отдела';
COMMENT ON COLUMN action_task.created_at IS 'Дата и время регистрации, UTC';
COMMENT ON COLUMN action_task.created_by IS 'Агроном, поставивший задачу';
COMMENT ON COLUMN action_task.action_type_id IS 'Вид назначенного действия';
COMMENT ON COLUMN action_task.urgency IS 'Срочность поручения';
COMMENT ON COLUMN action_task.due_date IS 'Плановая дата выполнения';
COMMENT ON COLUMN action_task.status IS 'Состояние поручения';
COMMENT ON COLUMN action_task.closed_on IS 'Дата закрытия поручения';
COMMENT ON COLUMN action_task.result_note IS 'Итог, причина переноса или отметка';

CREATE TABLE task_observation (
    task_id bigint NOT NULL REFERENCES action_task ON DELETE CASCADE ON UPDATE RESTRICT,
    observation_id bigint NOT NULL REFERENCES observation ON DELETE CASCADE ON UPDATE RESTRICT,
    PRIMARY KEY (task_id,observation_id)
);
COMMENT ON TABLE task_observation IS 'Основания поручения: связь многие ко многим';
COMMENT ON COLUMN task_observation.task_id IS 'Полевое поручение';
COMMENT ON COLUMN task_observation.observation_id IS 'Наблюдение-основание';

CREATE TABLE ground_inspection (
    inspection_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    act_code text NOT NULL UNIQUE CONSTRAINT act_code_present CHECK (act_code !~ '^[[:space:]]*$'),
    field_id bigint NOT NULL REFERENCES field ON DELETE RESTRICT ON UPDATE RESTRICT,
    agronomist_id bigint NOT NULL REFERENCES agronomist ON DELETE RESTRICT ON UPDATE RESTRICT,
    inspection_date date NOT NULL,
    growth_phase text NOT NULL CONSTRAINT growth_phase_valid CHECK (growth_phase IN ('активный рост','вегетация','формирование урожая')),
    soil_moisture_pct numeric NOT NULL CONSTRAINT moisture_valid CHECK (soil_moisture_pct BETWEEN 0 AND 100),
    condition text NOT NULL CONSTRAINT inspection_condition_valid CHECK (condition IN ('внешние признаки водного стресса','местами выражена неоднородность','развитие соответствует фазе')),
    recommendation text NOT NULL CONSTRAINT recommendation_valid CHECK (recommendation IN ('наблюдение по графику','провести повторный осмотр','усилить контроль участка')),
    related_flight_id bigint REFERENCES flight ON DELETE RESTRICT ON UPDATE RESTRICT
);
COMMENT ON TABLE ground_inspection IS 'Акт наземного обследования';
COMMENT ON COLUMN ground_inspection.inspection_id IS 'Идентификатор наземного обследования';
COMMENT ON COLUMN ground_inspection.act_code IS 'Номер акта наземного обхода';
COMMENT ON COLUMN ground_inspection.field_id IS 'Обследуемое поле';
COMMENT ON COLUMN ground_inspection.agronomist_id IS 'Агроном на выезде';
COMMENT ON COLUMN ground_inspection.inspection_date IS 'Дата выезда';
COMMENT ON COLUMN ground_inspection.growth_phase IS 'Фаза развития культуры по акту';
COMMENT ON COLUMN ground_inspection.soil_moisture_pct IS 'Влажность верхнего слоя почвы, %';
COMMENT ON COLUMN ground_inspection.condition IS 'Внешняя оценка состояния';
COMMENT ON COLUMN ground_inspection.recommendation IS 'Рекомендация инспектора';
COMMENT ON COLUMN ground_inspection.related_flight_id IS 'Упомянутый рейс, если указан';

CREATE TABLE drone_maintenance (
    maintenance_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    drone_id bigint NOT NULL REFERENCES drone ON DELETE RESTRICT ON UPDATE RESTRICT,
    performed_on date NOT NULL,
    work_type text NOT NULL,
    notes text,
    performed_by text NOT NULL
);
COMMENT ON TABLE drone_maintenance IS 'Журнал обслуживания техники';
COMMENT ON COLUMN drone_maintenance.maintenance_id IS 'Идентификатор записи обслуживания';
COMMENT ON COLUMN drone_maintenance.drone_id IS 'Обслуженный аппарат';
COMMENT ON COLUMN drone_maintenance.performed_on IS 'Дата выполнения работы';
COMMENT ON COLUMN drone_maintenance.work_type IS 'Вид работы';
COMMENT ON COLUMN drone_maintenance.notes IS 'Примечание инженера';
COMMENT ON COLUMN drone_maintenance.performed_by IS 'Исполнитель или обозначение службы';

CREATE TABLE task_status_history (
    history_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    task_id bigint NOT NULL REFERENCES action_task ON DELETE CASCADE ON UPDATE RESTRICT,
    old_status text,
    new_status text NOT NULL,
    changed_at timestamptz NOT NULL,
    changed_by text NOT NULL
);
COMMENT ON TABLE task_status_history IS 'Аудит начального состояния и переходов поручений';
COMMENT ON COLUMN task_status_history.history_id IS 'Идентификатор записи аудита';
COMMENT ON COLUMN task_status_history.task_id IS 'Изменённое поручение';
COMMENT ON COLUMN task_status_history.old_status IS 'Предыдущий статус; NULL для исходного состояния';
COMMENT ON COLUMN task_status_history.new_status IS 'Новый статус';
COMMENT ON COLUMN task_status_history.changed_at IS 'Момент записи события аудита';
COMMENT ON COLUMN task_status_history.changed_by IS 'Роль операции или отметка импорта';

COMMIT;
