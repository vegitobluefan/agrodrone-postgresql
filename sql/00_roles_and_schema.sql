
\getenv admin_password AGRO_ADMIN_PASSWORD
\getenv agronomist_password AGRO_AGRONOMIST_PASSWORD
\getenv engineer_password AGRO_ENGINEER_PASSWORD
\getenv operator_password AGRO_OPERATOR_PASSWORD
BEGIN;
SELECT format('CREATE ROLE %I NOLOGIN', r)
FROM unnest(ARRAY['agro_admin','agro_agronomist','agro_engineer','agro_operator']) r
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname=r)
\gexec
SELECT format(
    '%s ROLE %I LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS PASSWORD %L',
    CASE WHEN EXISTS (SELECT 1 FROM pg_roles WHERE rolname=demo) THEN 'ALTER' ELSE 'CREATE' END,
    demo, passwd)
FROM (VALUES
    ('agro_demo_admin', :'admin_password'), ('agro_demo_agronomist', :'agronomist_password'),
    ('agro_demo_engineer', :'engineer_password'), ('agro_demo_operator', :'operator_password')
) AS roles(demo, passwd)
\gexec
GRANT agro_admin TO agro_demo_admin;
GRANT agro_agronomist TO agro_demo_agronomist;
GRANT agro_engineer TO agro_demo_engineer;
GRANT agro_operator TO agro_demo_operator;
CREATE SCHEMA agro AUTHORIZATION agro_admin;
REVOKE ALL ON SCHEMA agro FROM PUBLIC;
COMMIT;
