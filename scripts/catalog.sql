
WITH relations AS (
    SELECT c.oid,c.relname FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='agro' AND c.relkind='r'
), attributes AS (
    SELECT r.relname AS relation,a.attname AS name,format_type(a.atttypid,a.atttypmod) AS type,
           a.attnum AS position,NOT a.attnotnull AS nullable,
           EXISTS (SELECT 1 FROM pg_constraint k WHERE k.conrelid=r.oid AND k.contype='p'
                   AND a.attnum=ANY(k.conkey)) AS pk,
           EXISTS (SELECT 1 FROM pg_constraint k WHERE k.conrelid=r.oid AND k.contype='f'
                   AND a.attnum=ANY(k.conkey)) AS fk,
           EXISTS (SELECT 1 FROM pg_constraint k WHERE k.conrelid=r.oid AND k.contype='u'
                   AND k.conkey=ARRAY[a.attnum]) AS uk
    FROM relations r JOIN pg_attribute a ON a.attrelid=r.oid
    WHERE a.attnum>0 AND NOT a.attisdropped
), links AS (
    SELECT p.relname AS parent,c.relname AS child,k.conname AS name,
           ARRAY(SELECT a.attname FROM unnest(k.conkey) WITH ORDINALITY AS u(col,pos)
                 JOIN pg_attribute a ON a.attrelid=c.oid AND a.attnum=u.col ORDER BY u.pos) AS columns,
           ARRAY(SELECT a.attname FROM unnest(k.confkey) WITH ORDINALITY AS u(col,pos)
                 JOIN pg_attribute a ON a.attrelid=p.oid AND a.attnum=u.col ORDER BY u.pos) AS parent_columns,
           EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid=c.oid
                   AND a.attnum=ANY(k.conkey) AND NOT a.attnotnull) AS optional,
           EXISTS (SELECT 1 FROM pg_constraint u WHERE u.conrelid=c.oid AND u.contype IN ('u','p')
                   AND u.conkey <@ k.conkey) AS single_child,
           EXISTS (SELECT 1 FROM pg_constraint u WHERE u.conrelid=c.oid AND u.contype='p'
                   AND k.conkey <@ u.conkey) AS identifying
    FROM pg_constraint k JOIN relations c ON c.oid=k.conrelid JOIN relations p ON p.oid=k.confrelid
    WHERE k.contype='f'
)
SELECT json_build_object(
    'relations', (SELECT coalesce(json_agg(relname ORDER BY relname),'[]') FROM relations),
    'attributes', (SELECT coalesce(json_agg(a ORDER BY relation,position),'[]') FROM attributes a),
    'links', (SELECT coalesce(json_agg(l ORDER BY parent,child,name),'[]') FROM links l)
);
