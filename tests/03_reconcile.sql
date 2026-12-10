
DO $$
DECLARE
    item record;
    actual bigint;
BEGIN
    FOR item IN SELECT * FROM (VALUES
        ('farm',3),('crop',6),('field',18),('field_zone',144),('drone',9),('pilot',7),
        ('agronomist',6),('flight',252),('image_record',960),('observation',1920),
        ('issue_type',6),('action_type',5),('action_task',410),('task_observation',410),('ground_inspection',216)
    ) AS expected(relation,quantity)
    LOOP
        EXECUTE format('SELECT count(*) FROM agro.%I',item.relation) INTO actual;
        IF actual <> item.quantity THEN
            RAISE EXCEPTION 'Сверка %: ожидалось %, получено %',item.relation,item.quantity,actual;
        END IF;
    END LOOP;

    IF (SELECT count(*) FROM stg.rapport)<>252 OR (SELECT count(*) FROM stg.interpretation)<>1920
       OR (SELECT count(*) FROM stg.assignment)<>410 OR (SELECT count(*) FROM stg.inspection)<>216
       OR (SELECT count(*) FROM agro.flight WHERE status='выполнен')<>240
       OR (SELECT count(*) FROM agro.flight WHERE status='отменён')<>12
       OR (SELECT count(*) FROM agro.action_task WHERE status='закрыто')<>176
       OR (SELECT count(*) FROM agro.action_task WHERE status='назначено')<>125
       OR (SELECT count(*) FROM agro.action_task WHERE status='выполняется')<>89
       OR (SELECT count(*) FROM agro.action_task WHERE status='отменено')<>20
       OR (SELECT (min(ndvi),max(ndvi)) FROM agro.observation) IS DISTINCT FROM
          (SELECT (min(ndvi::numeric),max(ndvi::numeric)) FROM stg.interpretation)
       OR (SELECT (min(ndvi),max(ndvi)) FROM agro.observation) IS DISTINCT FROM ROW(-0.064,0.928) THEN
        RAISE EXCEPTION 'Сверка объёмов, статусов или границ NDVI не прошла';
    END IF;

    IF EXISTS (
        SELECT 1 FROM stg.rapport s
        LEFT JOIN agro.flight f USING(flight_code)
        LEFT JOIN agro.field fi USING(field_id)
        LEFT JOIN agro.farm fa USING(farm_id)
        LEFT JOIN agro.crop c USING(crop_id)
        LEFT JOIN agro.drone d ON d.drone_id=f.drone_id
        LEFT JOIN agro.pilot p ON p.pilot_id=f.pilot_id
        WHERE (s.log_no,s.calendar_date::date,s.farm,s.field_label,s.crop,s.field_area::numeric,
               s.shift_label,s.drone_label,s.pilot,s.route_code,s.started::timestamp,
               nullif(s.ended,'—')::timestamp,s.status_label,s.frame_count::bigint,nullif(s.note,'—'))
          IS DISTINCT FROM
              (f.log_no,(f.start_ts AT TIME ZONE 'UTC')::date,fa.name,
               fi.field_code||' / '||fi.name||', '||fi.contour_name,c.name,fi.area_ha,
               'Смена '||f.shift_no,d.drone_code||' / '||d.model_name,p.full_name,f.route_code,
               f.start_ts AT TIME ZONE 'UTC',f.end_ts AT TIME ZONE 'UTC','вылет '||f.status,
               (SELECT count(*) FROM agro.image_record i WHERE i.flight_id=f.flight_id),f.dispatcher_note)
    ) THEN RAISE EXCEPTION 'Сверка реквизитов рапортов не прошла'; END IF;

    IF EXISTS (
        SELECT 1 FROM stg.interpretation s
        LEFT JOIN agro.v_observation_full o ON o.file_path=s.file_path AND 'контур-'||o.zone_code=s.zone_label
        LEFT JOIN agro.image_record i USING(image_id)
        LEFT JOIN agro.field f USING(field_id)
        LEFT JOIN agro.farm fa USING(farm_id)
        LEFT JOIN agro.crop c USING(crop_id)
        WHERE (s.flight_code,s.archive_folder,s.captured::timestamp,s.farm,s.field_label,s.crop,s.drone_code,
               s.pilot,s.fragment_area::numeric,s.ndvi::numeric,s.quality,s.issue,s.priority,
               substring(s.file_path FROM '/MS_0([1-4])[.]tif$')::smallint)
         IS DISTINCT FROM
              (o.flight_code,o.flight_code,o.captured_at AT TIME ZONE 'UTC',fa.name,
               f.field_code||' / '||f.name||', '||f.contour_name,c.name,o.drone_code,o.pilot,
               o.zone_area_ha,o.ndvi,o.quality,o.issue,o.control_priority,i.frame_no)
    ) THEN RAISE EXCEPTION 'Сверка реквизитов дешифровки не прошла'; END IF;

    IF EXISTS (
        SELECT 1 FROM stg.assignment s
        LEFT JOIN agro.action_task t USING(task_code)
        LEFT JOIN agro.agronomist ag ON ag.agronomist_id=t.created_by
        LEFT JOIN agro.action_type a USING(action_type_id)
        LEFT JOIN agro.task_observation l USING(task_id)
        LEFT JOIN agro.v_observation_full o USING(observation_id)
        WHERE (s.created::timestamp,s.field_label,s.agronomist,s.flight_code,s.file_path,s.zone_label,s.issue,
               s.action,s.urgency,s.due_date::date,s.status_label,nullif(s.closed_on,'—')::date,nullif(s.note,'—'))
         IS DISTINCT FROM
              (t.created_at AT TIME ZONE 'UTC',o.field_code||' / '||o.field_name||', '||o.contour_name,
               ag.full_name,o.flight_code,o.file_path,'контур-'||o.zone_code,o.issue,
               a.name,t.urgency,t.due_date,t.status,t.closed_on,t.result_note)
    ) THEN RAISE EXCEPTION 'Сверка реквизитов поручений не прошла'; END IF;

    IF EXISTS (
        SELECT 1 FROM stg.inspection s LEFT JOIN agro.ground_inspection g USING(act_code)
        LEFT JOIN agro.agronomist a USING(agronomist_id) LEFT JOIN agro.field f USING(field_id)
        LEFT JOIN agro.farm fa USING(farm_id) LEFT JOIN agro.crop c USING(crop_id)
        LEFT JOIN agro.flight fl ON fl.flight_id=g.related_flight_id
        WHERE (s.inspected::date,s.farm,s.field_label,s.crop,s.growth_phase,s.agronomist,s.moisture::numeric,
               s.condition,nullif(s.air_survey,'—'),s.recommendation)
         IS DISTINCT FROM
              (g.inspection_date,fa.name,f.field_code||' / '||f.name||', '||f.contour_name,c.name,
               g.growth_phase,a.full_name,g.soil_moisture_pct,g.condition,fl.flight_code,g.recommendation)
    ) THEN RAISE EXCEPTION 'Сверка реквизитов наземных актов не прошла'; END IF;

    RAISE NOTICE 'PASS: все 4 CSV, 2798 исходных записей, реквизиты и связи совпадают';
END $$;
