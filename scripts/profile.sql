
\pset pager off
SELECT count(*) reports, count(DISTINCT flight_code) flights, count(DISTINCT log_no) logs,
       min(calendar_date), max(calendar_date),
       count(*) FILTER (WHERE calendar_date::date <> started::timestamp::date) bad_day,
       count(*) FILTER (WHERE status_label='вылет отменён' AND (ended <> '—' OR frame_count <> '0')) bad_cancel,
       count(*) FILTER (WHERE status_label='вылет выполнен' AND
         (frame_count <> '4' OR ended='—' OR nullif(ended,'—')::timestamp <= started::timestamp)) bad_completed
FROM stg.rapport;
SELECT status_label,count(*) FROM stg.rapport GROUP BY 1 ORDER BY 1;
SELECT farm,count(DISTINCT field_label) FROM stg.rapport GROUP BY 1 ORDER BY 1;
SELECT count(DISTINCT field_label) fields, count(DISTINCT (field_label,farm,crop,field_area)) field_variants,
       count(DISTINCT crop) crops, count(DISTINCT drone_label) drones, count(DISTINCT pilot) pilots FROM stg.rapport;
WITH frames AS (
    SELECT file_path,count(*) n,count(DISTINCT (flight_code,captured,quality)) variants,count(DISTINCT zone_label) zones
    FROM stg.interpretation GROUP BY file_path
)
SELECT count(*) frames, count(*) FILTER (WHERE n<>2 OR zones<>2) bad_pair,
       count(*) FILTER (WHERE variants<>1) conflicting_frame_metadata FROM frames;
WITH counts AS (SELECT flight_code,count(DISTINCT file_path) n FROM stg.interpretation GROUP BY 1)
SELECT count(*) FILTER (WHERE coalesce(n,0)<>frame_count::int) bad_frame_counts FROM stg.rapport LEFT JOIN counts USING(flight_code);
SELECT count(*) observations,count(DISTINCT (i.field_label,i.zone_label)) zones,
       count(*) FILTER (WHERE i.fragment_area::numeric <> r.field_area::numeric/8) bad_area,
       count(*) FILTER (WHERE i.zone_label !~ ('^контур-' || substring(i.file_path FROM 'MS_0([1-4])[.]tif$') || '[АБ]$')) bad_frame_zone,
       count(*) FILTER (WHERE (i.farm,i.field_label,i.crop,i.drone_code,i.pilot,i.archive_folder)
           IS DISTINCT FROM (r.farm,r.field_label,r.crop,split_part(r.drone_label,' / ',1),r.pilot,r.flight_code)) bad_metadata,
       count(*) FILTER (WHERE r.status_label IS DISTINCT FROM 'вылет выполнен'
           OR NOT (i.captured::timestamp BETWEEN r.started::timestamp AND nullif(r.ended,'—')::timestamp)) bad_window,
       min(i.ndvi::numeric),max(i.ndvi::numeric),count(*) FILTER (WHERE i.ndvi::numeric<0) negative,
       count(*) FILTER (WHERE i.ndvi::numeric<.3) below_03,count(*) FILTER (WHERE i.ndvi::numeric<.4) below_04
FROM stg.interpretation i LEFT JOIN stg.rapport r USING(flight_code);
SELECT quality,count(*) observations,count(DISTINCT file_path) frames FROM stg.interpretation GROUP BY 1 ORDER BY 1;
SELECT issue,count(*) FROM stg.interpretation GROUP BY 1 ORDER BY 1;
SELECT count(*) tasks,count(DISTINCT a.task_code) codes,count(DISTINCT (a.file_path,a.zone_label)) pairs,
       count(DISTINCT a.action) actions,
       count(*) FILTER (WHERE (a.field_label,a.flight_code,a.issue) IS DISTINCT FROM (i.field_label,i.flight_code,i.issue)) bad_reference,
       count(*) FILTER (WHERE (a.closed_on<>'—')<>(a.status_label='закрыто')) bad_close_status,
       count(*) FILTER (WHERE nullif(a.closed_on,'—')::date<a.created::timestamp::date OR a.due_date::date<a.created::timestamp::date) bad_date,
       max(a.due_date) max_due
FROM stg.assignment a LEFT JOIN stg.interpretation i USING(file_path,zone_label);
SELECT status_label,count(*) FROM stg.assignment GROUP BY 1 ORDER BY 1;
SELECT count(*) urgent,count(*) FILTER (WHERE a.task_code IS NULL) urgent_without_task
FROM stg.interpretation i LEFT JOIN stg.assignment a USING(file_path,zone_label) WHERE i.priority='срочно';
WITH a AS (SELECT DISTINCT agronomist FROM stg.assignment), g AS (SELECT DISTINCT agronomist FROM stg.inspection)
SELECT count(a.agronomist) in_assignments,count(g.agronomist) in_inspections,
       count(*) FILTER (WHERE a.agronomist IS NULL OR g.agronomist IS NULL) differences FROM a FULL JOIN g USING(agronomist);
WITH f AS (SELECT DISTINCT field_label,farm,crop FROM stg.rapport)
SELECT count(*) acts,count(DISTINCT g.act_code) codes,count(r.flight_code) with_flight,
       count(*) FILTER (WHERE g.air_survey<>'—' AND r.field_label IS DISTINCT FROM g.field_label) bad_flight,
       count(*) FILTER (WHERE (g.farm,g.crop) IS DISTINCT FROM (f.farm,f.crop)) bad_field,
       min(g.moisture::numeric),max(g.moisture::numeric)
FROM stg.inspection g LEFT JOIN stg.rapport r ON r.flight_code=g.air_survey LEFT JOIN f ON f.field_label=g.field_label;

SELECT count(*) FILTER (WHERE i.fragment_area::numeric <> round(r.field_area::numeric/8,2)) AS bad_rounded_area,
       max(abs(i.fragment_area::numeric - r.field_area::numeric/8)) AS max_area_delta
FROM stg.interpretation i JOIN stg.rapport r USING(flight_code);
SELECT count(*) AS zones_with_multiple_areas FROM (
    SELECT field_label,zone_label FROM stg.interpretation GROUP BY 1,2 HAVING count(DISTINCT fragment_area)>1
) q;
SELECT count(*) AS frames_with_conflicting_flight_or_time FROM (
    SELECT file_path FROM stg.interpretation GROUP BY 1 HAVING count(DISTINCT (flight_code,captured))>1
) q;
SELECT count(*) FILTER (WHERE r.status_label='вылет отменён') AS linked_cancelled_flights
FROM stg.inspection g LEFT JOIN stg.rapport r ON r.flight_code=g.air_survey;
