-- Где индекс снизился между последовательными облётами одной зоны? Поиск участков для перепроверки.
-- Параметр drop (0.15). Ожидаются только падения строго больше порога; качество обеих оценок видно.
WITH series AS (
    SELECT field_code,zone_code,captured_at,observation_id,flight_code,ndvi,quality,
           lag(ndvi) OVER chronology AS previous_ndvi,
           lag(flight_code) OVER chronology AS previous_flight,
           lag(quality) OVER chronology AS previous_quality
    FROM agro.v_observation_full
    WINDOW chronology AS (PARTITION BY zone_id ORDER BY captured_at,observation_id)
)
SELECT field_code,zone_code,captured_at AT TIME ZONE 'UTC' AS captured_utc,
       previous_flight,flight_code,previous_ndvi,ndvi,previous_ndvi-ndvi AS ndvi_drop,previous_quality,quality
FROM series WHERE previous_ndvi-ndvi > :'drop'::numeric
ORDER BY ndvi_drop DESC,field_code,zone_code,captured_at,observation_id;
