-- Каков уровень NDVI по полям и месяцам? Сравнение полей с достаточным числом наблюдений.
-- Параметр min_samples (10). Ожидаются группы полей за июль и август.
SELECT field_code,date_trunc('month',captured_at AT TIME ZONE 'UTC')::date AS month_utc,
       count(*) AS observations,round(avg(ndvi),3) AS average_ndvi,min(ndvi) AS minimum_ndvi
FROM agro.v_observation_full GROUP BY 1,2 HAVING count(*) >= :'min_samples'::integer ORDER BY 1,2;
