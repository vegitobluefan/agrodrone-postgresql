
BEGIN;
SET LOCAL ROLE agro_admin;
SET LOCAL search_path = agro, pg_catalog;
REVOKE ALL ON SCHEMA agro FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA agro FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA agro FROM PUBLIC;
GRANT USAGE ON SCHEMA agro TO agro_agronomist, agro_engineer, agro_operator;

GRANT SELECT ON ALL TABLES IN SCHEMA agro TO agro_agronomist;
GRANT INSERT, UPDATE ON action_task,task_observation,ground_inspection TO agro_agronomist;
GRANT USAGE ON SEQUENCE action_task_task_id_seq,ground_inspection_inspection_id_seq TO agro_agronomist;

GRANT SELECT ON flight,drone,drone_maintenance TO agro_engineer;
GRANT UPDATE (status) ON drone TO agro_engineer;
GRANT INSERT, UPDATE ON drone_maintenance TO agro_engineer;
GRANT USAGE ON SEQUENCE drone_maintenance_maintenance_id_seq TO agro_engineer;

GRANT SELECT ON farm,crop,field,field_zone,drone,pilot,issue_type,flight,image_record,observation,v_observation_full TO agro_operator;
GRANT INSERT, UPDATE ON flight,image_record,observation TO agro_operator;
GRANT USAGE ON SEQUENCE flight_flight_id_seq,image_record_image_id_seq,observation_observation_id_seq TO agro_operator;
COMMIT;
