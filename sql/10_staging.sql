
-- Порядок колонок соответствует исходным CSV. Заголовки читаются позиционно.
BEGIN;
CREATE SCHEMA stg;
REVOKE ALL ON SCHEMA stg FROM PUBLIC;
CREATE TABLE stg.rapport (
    log_no text,
    calendar_date text,
    farm text,
    field_label text,
    crop text,
    field_area text,
    shift_label text,
    drone_label text,
    pilot text,
    route_code text,
    flight_code text,
    started text,
    ended text,
    status_label text,
    frame_count text,
    note text
);
CREATE TABLE stg.interpretation (
    flight_code text,
    archive_folder text,
    file_path text,
    zone_label text,
    captured text,
    farm text,
    field_label text,
    crop text,
    drone_code text,
    pilot text,
    fragment_area text,
    ndvi text,
    quality text,
    issue text,
    priority text
);
CREATE TABLE stg.assignment (
    task_code text,
    created text,
    field_label text,
    agronomist text,
    flight_code text,
    file_path text,
    zone_label text,
    issue text,
    action text,
    urgency text,
    due_date text,
    status_label text,
    closed_on text,
    note text
);
CREATE TABLE stg.inspection (
    act_code text,
    inspected text,
    farm text,
    field_label text,
    crop text,
    growth_phase text,
    agronomist text,
    moisture text,
    condition text,
    air_survey text,
    recommendation text
);
\copy stg.rapport FROM '.work/01.csv' WITH (FORMAT csv, DELIMITER ';', HEADER true, ENCODING 'UTF8')
\copy stg.interpretation FROM '.work/02.csv' WITH (FORMAT csv, DELIMITER ';', HEADER true, ENCODING 'UTF8')
\copy stg.assignment FROM '.work/03.csv' WITH (FORMAT csv, DELIMITER ';', HEADER true, ENCODING 'UTF8')
\copy stg.inspection FROM '.work/04.csv' WITH (FORMAT csv, DELIMITER ';', HEADER true, ENCODING 'UTF8')
COMMIT;
