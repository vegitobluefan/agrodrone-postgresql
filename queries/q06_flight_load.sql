-- Как распределяется загрузка дронов и пилотов? Планирование смен и доступности техники.
-- Без параметров. Ожидается 16 строк по 9 аппаратам и 7 пилотам.
WITH usage AS (
    SELECT CASE WHEN grouping(d.drone_code)=0 THEN 'дрон' ELSE 'пилот' END AS resource_type,
           coalesce(d.drone_code,p.full_name) AS resource,
           count(*) AS flights,count(*) FILTER (WHERE f.status='отменён') AS cancellations,
           round(100.0*count(*) FILTER (WHERE f.status='отменён')/count(*),1) AS cancelled_pct,
           round(avg(extract(epoch FROM f.end_ts-f.start_ts)/60),1) AS avg_duration_min
    FROM agro.flight f JOIN agro.drone d USING(drone_id) JOIN agro.pilot p USING(pilot_id)
    GROUP BY GROUPING SETS ((d.drone_code),(p.full_name))
)
SELECT *,rank() OVER (PARTITION BY resource_type ORDER BY flights DESC) AS load_rank
FROM usage ORDER BY resource_type,load_rank,resource;
