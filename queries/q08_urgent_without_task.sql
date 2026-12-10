-- Какие срочные наблюдения остались без поручения? Очередь для постановки задач.
-- Без параметров. Ожидается 48 срочных наблюдений из 160.
SELECT rank() OVER (ORDER BY v.ndvi) AS ndvi_rank,
       v.field_code,v.zone_code,v.flight_code,v.file_path,v.ndvi,v.quality,v.issue
FROM agro.v_observation_full v
WHERE v.control_priority='срочно'
  AND NOT EXISTS (SELECT 1 FROM agro.task_observation l WHERE l.observation_id=v.observation_id)
ORDER BY ndvi_rank,v.captured_at,v.observation_id;
