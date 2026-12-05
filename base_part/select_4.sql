WITH dates AS(
    SELECT DATE '2026-11-16' AS first_day, DATE '2026-11-18' AS last_day,
        'Asia/Yekaterinburg'::text AS time_zone
), day_events AS(
    SELECT cam_zone.camera_id,
        (event.captured_at AT TIME ZONE d.time_zone)::date AS event_date,
        COUNT(*) AS event_count,
        COUNT(*) FILTER(WHERE event.object_class = 'person') AS people_count,
        COUNT(*) FILTER(WHERE event.object_class = 'car') AS car_count,
        ROUND(AVG(event.confidence), 3) AS avg_confidence
    FROM visionguard.detection_event AS event
    JOIN visionguard.camera_zone AS cam_zone ON cam_zone.camera_zone_id = event.camera_zone_id
    CROSS JOIN dates AS d
    WHERE event.captured_at >= (d.first_day::timestamp AT TIME ZONE d.time_zone) AND event.captured_at < ((d.last_day + 1)::timestamp AT TIME ZONE d.time_zone)
    GROUP BY cam_zone.camera_id, event_date
), day_alerts AS(
    SELECT cam_zone.camera_id,
        (al.created_at AT TIME ZONE d.time_zone)::date AS alert_date,
        COUNT(*) AS alert_count
    FROM visionguard.alert AS al
    JOIN visionguard.detection_event AS event ON event.event_id = al.event_id
    JOIN visionguard.camera_zone AS cam_zone ON cam_zone.camera_zone_id = event.camera_zone_id
    CROSS JOIN dates AS d
    WHERE al.created_at >= (d.first_day::timestamp AT TIME ZONE d.time_zone) AND al.created_at < ((d.last_day + 1)::timestamp AT TIME ZONE d.time_zone)
    GROUP BY cam_zone.camera_id, alert_date
), camera_day AS(
    SELECT cam.camera_id, cam.name AS camera_name,
           d.first_day + s.series_day AS statistic_date
    FROM visionguard.camera AS cam
    CROSS JOIN dates AS d
    CROSS JOIN LATERAL generate_series(0, d.last_day-d.first_day) AS s(series_day)
    WHERE (cam.created_at AT TIME ZONE d.time_zone)::date <= d.first_day + s.series_day
), actual_statistics AS(
    SELECT cam_d.camera_id, cam_d.camera_name, cam_d.statistic_date,
        CASE 
            WHEN event.event_count IS NULL THEN 0 ELSE event.event_count END AS event_count,
        CASE 
            WHEN al.alert_count IS NULL THEN 0 ELSE al.alert_count END AS alert_count,
        CASE 
            WHEN event.people_count IS NULL THEN 0 ELSE event.people_count END AS people_count,
        CASE 
            WHEN event.car_count IS NULL THEN 0 ELSE event.car_count END AS car_count,
        event.avg_confidence
    FROM camera_day AS cam_d
    LEFT JOIN day_events AS event ON event.camera_id = cam_d.camera_id AND event.event_date = cam_d.statistic_date
    LEFT JOIN day_alerts AS al ON al.camera_id = cam_d.camera_id AND al.alert_date = cam_d.statistic_date
)
SELECT
    stat.camera_name, stat.statistic_date,
    CASE 
        WHEN table_stat.camera_id IS NULL THEN 'Статистика отсутствует' ELSE 'Значения расходятся' END AS statistic_check,
    table_stat.event_count AS table_events, stat.event_count AS actual_events,
    table_stat.alert_count AS table_alerts, stat.alert_count AS actual_alerts,
    table_stat.people_count AS table_peoples, stat.people_count AS actual_peoples,
    table_stat.car_count AS table_cars, stat.car_count AS actual_cars,
    table_stat.average_confidence AS table_confidence, stat.avg_confidence AS actual_confidence
FROM actual_statistics AS stat
LEFT JOIN visionguard.camera_day_statistics AS table_stat ON table_stat.camera_id = stat.camera_id AND table_stat.statistics_date = stat.statistic_date
WHERE table_stat.camera_id IS NULL OR ROW(table_stat.event_count, table_stat.alert_count, table_stat.people_count, table_stat.car_count, table_stat.average_confidence) 
    IS DISTINCT FROM ROW(stat.event_count, stat.alert_count, stat.people_count, stat.car_count, stat.avg_confidence)
ORDER BY stat.statistic_date, stat.camera_id;