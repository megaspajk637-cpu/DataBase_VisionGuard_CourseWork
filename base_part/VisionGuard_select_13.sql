WITH closing_history AS (
    SELECT h.alert_id, h.operator_id, h.changed_at,
    ROW_NUMBER() OVER (
        PARTITION BY h.alert_id
        ORDER BY h.changed_at DESC, h.history_id DESC
    ) AS rn
    FROM VisionGuard.alert_history h
    WHERE h.new_status = 'resolved'
), resolved_alerts AS (
    SELECT a.alert_id, h.operator_id,
    EXTRACT(DAY FROM (h.changed_at - a.created_at)) * 1440 + EXTRACT(HOUR FROM (h.changed_at - a.created_at)) * 60 + EXTRACT(MINUTE FROM (h.changed_at - a.created_at)) + EXTRACT(SECOND FROM (h.changed_at - a.created_at)) / 60.0 AS processing_minutes
    FROM VisionGuard.alert a
    JOIN closing_history h ON h.alert_id = a.alert_id AND h.rn = 1
    WHERE a.status = 'resolved'
)
SELECT o.operator_id, o.full_name, COUNT(r.alert_id) AS resolved_count,
    ROUND(AVG(r.processing_minutes), 2) AS avg_processing_minutes
FROM VisionGuard.Operator o
LEFT JOIN resolved_alerts r ON r.operator_id = o.operator_id
WHERE o.is_active = TRUE AND o.role = 'operator'
GROUP BY o.operator_id, o.full_name
ORDER BY resolved_count DESC, o.operator_id;
