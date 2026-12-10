-- Где NDVI ниже порога? Выбор участков для проверки с учётом качества фрагмента.
-- Параметр threshold (0.3). Ожидается 191 наблюдение при 0.3 и 431 при 0.4.
\if :{?explain}
EXPLAIN (ANALYZE, BUFFERS)
\endif
SELECT field_code,zone_code,(captured_at AT TIME ZONE 'UTC')::date AS observation_date,
       drone_code,pilot,issue,quality,ndvi,flight_code,file_path
FROM agro.v_observation_full WHERE ndvi < :'threshold'::numeric
ORDER BY ndvi,captured_at,observation_id;

\if :{?explain}
\else

SELECT quality,count(*) AS below_threshold FROM agro.observation
WHERE ndvi < :'threshold'::numeric GROUP BY quality ORDER BY quality;
\endif
