WITH alert_series AS (
    SELECT a.alert_id, z.name AS zone_name, e.object_class,
        c.name AS camera_name, a.created_at,
        LAG(a.alert_id) OVER (PARTITION BY z.zone_id, e.object_class ORDER BY a.created_at, a.alert_id) AS prev_alert_id,
        LAG(c.name) OVER (PARTITION BY z.zone_id, e.object_class ORDER BY a.created_at, a.alert_id) AS prev_camera_name,
        LAG(a.created_at) OVER (PARTITION BY z.zone_id, e.object_class ORDER BY a.created_at, a.alert_id) AS prev_created_at
    FROM VisionGuard.Alert a
    JOIN VisionGuard.Detection_event e ON a.event_id = e.event_id
    JOIN VisionGuard.Camera_zone cz ON e.camera_zone_id = cz.camera_zone_id
    JOIN VisionGuard.Zone z ON cz.zone_id = z.zone_id
    JOIN VisionGuard.Camera c ON cz.camera_id = c.camera_id
    WHERE a.alert_source = 'automatic'
)
SELECT zone_name, object_class, prev_alert_id, alert_id, prev_camera_name, camera_name,
    prev_created_at, created_at, created_at - prev_created_at AS time_interval
FROM alert_series
WHERE created_at - prev_created_at <= INTERVAL '90 minutes'
ORDER BY zone_name, object_class, created_at, alert_id;