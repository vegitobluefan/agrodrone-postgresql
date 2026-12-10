-- Где воздушная оценка и наземный акт расходятся по признакам водного стресса? Перепроверка измерений.
-- Параметр threshold (0.3). Неделя начинается в понедельник UTC. Сравниваются только пригодные фрагменты.
WITH weekly AS (
    SELECT field_id,date_trunc('week',captured_at AT TIME ZONE 'UTC')::date AS week_start,
           avg(ndvi) AS mean_ndvi,count(*) AS observations
    FROM agro.v_observation_full WHERE quality='пригоден для анализа' GROUP BY 1,2
)
SELECT f.field_code,g.act_code,g.inspection_date,w.week_start,g.condition,
       round(w.mean_ndvi,3) AS mean_ndvi,w.observations,
       CASE WHEN g.condition='внешние признаки водного стресса'
            THEN 'земля: признаки стресса, воздух: NDVI не ниже порога'
            ELSE 'земля: развитие соответствует фазе, воздух: NDVI ниже порога' END AS discrepancy
FROM agro.ground_inspection g JOIN weekly w
  ON w.field_id=g.field_id AND w.week_start=date_trunc('week',g.inspection_date::timestamp)::date
JOIN agro.field f ON f.field_id=g.field_id
WHERE (g.condition='внешние признаки водного стресса' AND w.mean_ndvi >= :'threshold'::numeric)
   OR (g.condition='развитие соответствует фазе' AND w.mean_ndvi < :'threshold'::numeric)
ORDER BY g.inspection_date,g.act_code;
