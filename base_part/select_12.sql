
WITH history_chain AS (
    SELECT 
        history_id,
        alert_id,
        old_status,
        new_status,
        changed_at,
        LAG(new_status) OVER (PARTITION BY alert_id ORDER BY changed_at, history_id) AS prev_new_status
    FROM VisionGuard.alert_history
),
broken_chain AS (
    SELECT alert_id, 'Разрыв цепочки: old_status не равен предыдущему new_status' AS error_type
    FROM history_chain
    WHERE prev_new_status IS NOT NULL AND old_status <> prev_new_status
    UNION ALL
    SELECT a.alert_id, 'Расхождение: текущий статус Alert не совпадает с последним в истории' AS error_type
    FROM VisionGuard.Alert a
    JOIN (
        SELECT alert_id, new_status 
        FROM (SELECT alert_id, new_status, ROW_NUMBER() OVER(PARTITION BY alert_id ORDER BY changed_at DESC, history_id DESC) as rn 
        FROM VisionGuard.alert_history) sub 
        WHERE rn = 1
    ) last_h ON a.alert_id = last_h.alert_id
    WHERE a.status <> last_h.new_status
)
SELECT b.alert_id, b.error_type, a.status AS current_alert_status
FROM broken_chain b
JOIN VisionGuard.Alert a ON b.alert_id = a.alert_id
ORDER BY b.alert_id, b.error_type;