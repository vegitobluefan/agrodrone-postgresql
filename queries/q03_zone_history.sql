-- Какие полёты, снимки и обходы относятся к участку? Восстановление истории проверки зоны.
-- Параметры field_code (П-08) и zone_code (1А). Ожидаются последовательные кадры зоны и ближайший акт поля, если он имеется.
SELECT v.field_code,v.zone_code,v.captured_at AT TIME ZONE 'UTC' AS captured_utc,
       v.flight_code,v.file_path,v.drone_code,v.pilot,v.issue,v.ndvi,
       g.act_code,g.inspection_date,g.distance_days,g.condition
FROM agro.v_observation_full v
LEFT JOIN LATERAL (
    SELECT gi.act_code,gi.inspection_date,gi.condition,
           abs(gi.inspection_date-(v.captured_at AT TIME ZONE 'UTC')::date) AS distance_days
    FROM agro.ground_inspection gi WHERE gi.field_id=v.field_id
    ORDER BY distance_days,gi.inspection_date,gi.act_code LIMIT 1
) g ON true
WHERE v.field_code=:'field_code' AND v.zone_code=:'zone_code'
ORDER BY v.captured_at,v.observation_id;
