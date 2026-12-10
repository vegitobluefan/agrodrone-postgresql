
BEGIN;
SET LOCAL ROLE agro_admin;
SET LOCAL search_path = agro, pg_catalog;

CREATE FUNCTION guard_flight_changes() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, agro, pg_temp AS $$
BEGIN
    IF NEW.field_id <> OLD.field_id THEN
        RAISE EXCEPTION 'Поле зарегистрированного рейса неизменно'
            USING ERRCODE = '23514', CONSTRAINT = 'flight_field_fixed';
    END IF;
    IF EXISTS (
        SELECT 1 FROM image_record i WHERE i.flight_id = OLD.flight_id
        AND (NEW.status <> 'выполнен' OR NEW.end_ts IS NULL
             OR i.captured_at NOT BETWEEN NEW.start_ts AND NEW.end_ts)
    ) THEN
        RAISE EXCEPTION 'Рейс со снимками должен оставаться выполненным, а его окно включать все снимки'
            USING ERRCODE = '23514', CONSTRAINT = 'flight_existing_frames';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER validate_flight_changes
BEFORE UPDATE OF field_id,start_ts,end_ts,status ON flight FOR EACH ROW
WHEN ((NEW.field_id,NEW.start_ts,NEW.end_ts,NEW.status)
      IS DISTINCT FROM (OLD.field_id,OLD.start_ts,OLD.end_ts,OLD.status))
EXECUTE FUNCTION guard_flight_changes();

CREATE FUNCTION guard_image_window() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, agro, pg_temp AS $$
DECLARE
    parent flight%ROWTYPE;
BEGIN
    IF NEW.flight_id IS NULL THEN RETURN NEW; END IF;
    IF TG_OP = 'UPDATE' AND NEW.flight_id <> OLD.flight_id THEN
        RAISE EXCEPTION 'Снимок сохраняет исходный рейс'
            USING ERRCODE = '23514', CONSTRAINT = 'image_flight_fixed';
    END IF;
    -- Изменение версии строки сериализует запись кадра с изменением окна
    -- рейса и вынуждает конфликтующий REPEATABLE READ повторить транзакцию.
    UPDATE flight SET start_ts = start_ts WHERE flight_id = NEW.flight_id RETURNING * INTO parent;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Рейс % отсутствует', NEW.flight_id USING ERRCODE = '23503';
    END IF;
    IF parent.status <> 'выполнен' OR NEW.captured_at NOT BETWEEN parent.start_ts AND parent.end_ts THEN
        RAISE EXCEPTION 'Снимок допустим только внутри окна выполненного рейса'
            USING ERRCODE = '23514', CONSTRAINT = 'image_in_flight_window';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER validate_image_window
BEFORE INSERT OR UPDATE OF flight_id,captured_at ON image_record FOR EACH ROW EXECUTE FUNCTION guard_image_window();

CREATE FUNCTION guard_zone_field() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, agro, pg_temp AS $$
BEGIN
    RAISE EXCEPTION 'Зона сохраняет исходное поле'
        USING ERRCODE = '23514', CONSTRAINT = 'zone_field_fixed';
END $$;
CREATE TRIGGER validate_zone_field
BEFORE UPDATE OF field_id ON field_zone FOR EACH ROW
WHEN (NEW.field_id IS NOT NULL AND NEW.field_id IS DISTINCT FROM OLD.field_id) EXECUTE FUNCTION guard_zone_field();

CREATE FUNCTION guard_observation_field() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, agro, pg_temp AS $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM image_record i JOIN flight f USING (flight_id)
        CROSS JOIN field_zone z
        WHERE i.image_id=NEW.image_id AND z.zone_id=NEW.zone_id
          AND (f.field_id<>z.field_id OR f.status<>'выполнен')
    ) THEN
        RAISE EXCEPTION 'Зона должна быть на поле выполненного рейса'
            USING ERRCODE = '23514', CONSTRAINT = 'observation_same_field';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER validate_observation_field
BEFORE INSERT OR UPDATE OF image_id,zone_id ON observation FOR EACH ROW EXECUTE FUNCTION guard_observation_field();

CREATE FUNCTION guard_inspection_field() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, agro, pg_temp AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM flight f WHERE f.flight_id=NEW.related_flight_id AND f.field_id<>NEW.field_id) THEN
        RAISE EXCEPTION 'Связанный рейс должен быть на поле наземного акта'
            USING ERRCODE = '23514', CONSTRAINT = 'inspection_same_field';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER validate_inspection_field
BEFORE INSERT OR UPDATE OF related_flight_id,field_id ON ground_inspection FOR EACH ROW EXECUTE FUNCTION guard_inspection_field();

CREATE FUNCTION guard_task_transition() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, agro, pg_temp AS $$
BEGIN
    IF NEW.status IS NULL THEN RETURN NEW; END IF;
    IF (OLD.status = 'назначено' AND NEW.status IN ('выполняется','отменено'))
       OR (OLD.status = 'выполняется' AND NEW.status IN ('закрыто','отменено')) THEN
        RETURN NEW;
    END IF;
    RAISE EXCEPTION 'Недопустимый переход поручения: % → %', OLD.status, NEW.status
        USING ERRCODE = '23514', CONSTRAINT = 'task_transition';
END $$;
CREATE TRIGGER validate_task_transition
BEFORE UPDATE OF status ON action_task FOR EACH ROW
WHEN (NEW.status IS DISTINCT FROM OLD.status) EXECUTE FUNCTION guard_task_transition();

CREATE FUNCTION log_task_status() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, agro, pg_temp AS $$
BEGIN
    INSERT INTO task_status_history(task_id,old_status,new_status,changed_at,changed_by)
    VALUES (NEW.task_id,OLD.status,NEW.status,clock_timestamp(),
            coalesce(nullif(current_setting('role', true),'none'),session_user));
    RETURN NEW;
END $$;
CREATE TRIGGER log_task_creation AFTER INSERT ON action_task
FOR EACH ROW EXECUTE FUNCTION log_task_status();
CREATE TRIGGER log_task_transition AFTER UPDATE OF status ON action_task
FOR EACH ROW WHEN (NEW.status IS DISTINCT FROM OLD.status) EXECUTE FUNCTION log_task_status();
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA agro FROM PUBLIC;
COMMIT;
