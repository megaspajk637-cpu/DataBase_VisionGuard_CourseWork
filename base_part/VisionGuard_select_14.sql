WITH shift_load AS (
    SELECT s.shift_id, s.operator_id, s.camera_id, s.started_at, s.ended_at,
    CAST(s.started_at AT TIME ZONE INTERVAL '+05:00' HOUR TO MINUTE AS DATE) AS shift_date,
    COUNT(e.event_id) AS event_count,
    EXTRACT(DAY FROM (s.ended_at - s.started_at)) * 24 + EXTRACT(HOUR FROM (s.ended_at - s.started_at)) + EXTRACT(MINUTE FROM (s.ended_at - s.started_at)) / 60.0 + EXTRACT(SECOND FROM (s.ended_at - s.started_at)) / 3600.0 AS duration_hours
    FROM VisionGuard.Shift s
    LEFT JOIN VisionGuard.Camera_zone cz ON cz.camera_id = s.camera_id
    LEFT JOIN VisionGuard.Detection_event e
    ON e.camera_zone_id = cz.camera_zone_id
    AND e.detected_at >= s.started_at
    AND e.detected_at < s.ended_at
    WHERE s.ended_at > s.started_at
    GROUP BY s.shift_id, s.operator_id, s.camera_id, s.started_at, s.ended_at
), ranked_shifts AS (
    SELECT *, event_count / duration_hours AS events_per_hour,
    ROW_NUMBER() OVER (
        PARTITION BY shift_date
        ORDER BY event_count / duration_hours DESC, shift_id
    ) AS rn
    FROM shift_load
)
SELECT r.shift_date, r.rn AS place, r.shift_id, o.full_name,
    c.name AS camera_name, r.started_at, r.ended_at, r.event_count,
    ROUND(r.duration_hours, 2) AS duration_hours,
    ROUND(r.events_per_hour, 2) AS events_per_hour
FROM ranked_shifts r
JOIN VisionGuard.Operator o ON o.operator_id = r.operator_id
JOIN VisionGuard.Camera c ON c.camera_id = r.camera_id
WHERE r.rn <= 3
ORDER BY r.shift_date, r.rn;
