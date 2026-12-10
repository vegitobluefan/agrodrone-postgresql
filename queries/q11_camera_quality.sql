-- У каких аппаратов чаще была нужна пересъёмка? Приоритет ТО камеры.
-- Без параметров. Ожидается 9 аппаратов; всего 72 уникальных кадра с хотя бы одним смазанным фрагментом.
WITH frame_quality AS (
    SELECT i.image_id,f.drone_id,bool_or(o.quality='смазан / пересъёмка') AS redo
    FROM agro.flight f JOIN agro.image_record i USING(flight_id)
    LEFT JOIN agro.observation o USING(image_id) GROUP BY i.image_id,f.drone_id
), stats AS (
    SELECT drone_id,count(*) AS frames,count(*) FILTER (WHERE redo) AS redo_frames
    FROM frame_quality GROUP BY drone_id
), calibration AS (
    SELECT drone_id,max(performed_on) AS last_camera_calibration
    FROM agro.drone_maintenance WHERE work_type='Калибровка камеры' GROUP BY drone_id
)
SELECT d.drone_code,d.status,coalesce(s.frames,0) AS frames,coalesce(s.redo_frames,0) AS redo_frames,
       round(100.0*s.redo_frames/nullif(s.frames,0),1) AS redo_pct,c.last_camera_calibration
FROM agro.drone d LEFT JOIN stats s USING(drone_id) LEFT JOIN calibration c USING(drone_id)
ORDER BY redo_pct DESC NULLS LAST,d.drone_code;
