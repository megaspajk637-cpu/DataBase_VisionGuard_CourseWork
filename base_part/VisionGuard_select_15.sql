WITH shift_alerts AS (
    SELECT s.shift_id, s.operator_id, s.camera_id, s.ended_at,
    a.alert_id, a.critically, a.created_at,
    COALESCE((
        SELECT h.new_status
        FROM VisionGuard.alert_history h
        WHERE h.alert_id = a.alert_id AND h.changed_at <= s.ended_at
        ORDER BY h.changed_at DESC, h.history_id DESC
        LIMIT 1
    ), 'open') AS status_at_shift_end
    FROM VisionGuard.Shift s
    JOIN VisionGuard.Camera_zone cz ON cz.camera_id = s.camera_id
    JOIN VisionGuard.Detection_event e ON e.camera_zone_id = cz.camera_zone_id
    JOIN VisionGuard.alert a ON a.event_id = e.event_id
    WHERE s.ended_at IS NOT NULL AND a.created_at <= s.ended_at
)
SELECT sa.shift_id, o.full_name, c.name AS camera_name, sa.ended_at,
    sa.alert_id, sa.critically, sa.created_at, sa.status_at_shift_end
FROM shift_alerts sa
JOIN VisionGuard.Operator o ON o.operator_id = sa.operator_id
JOIN VisionGuard.Camera c ON c.camera_id = sa.camera_id
WHERE sa.status_at_shift_end IN ('open', 'acknowledged')
ORDER BY sa.ended_at, sa.shift_id,
    CASE sa.critically WHEN 'critical' THEN 1 WHEN 'high' THEN 2
    WHEN 'medium' THEN 3 ELSE 4 END,
    sa.created_at, sa.alert_id;
