WITH first_ack AS (
    SELECT 
        alert_id,
        MIN(changed_at) AS first_ack_time
    FROM VisionGuard.alert_history 
    WHERE new_status = 'acknowledged'
    GROUP BY alert_id
), reaction_times AS (
    SELECT 
        a.alert_id,
        a.critically,
        a.created_at,
        fa.first_ack_time,
        EXTRACT(MINUTE FROM (fa.first_ack_time - a.created_at)) + EXTRACT(SECOND FROM (fa.first_ack_time - a.created_at)) / 60.0 + EXTRACT(HOUR FROM (fa.first_ack_time - a.created_at)) * 60.0 AS reaction_minutes
    FROM VisionGuard.Alert a
    JOIN first_ack fa ON a.alert_id = fa.alert_id
)
SELECT critically, ROUND(AVG(reaction_minutes)::numeric, 2) AS avg_reaction_minutes, COUNT(*) AS total_alerts,
    SUM(
        CASE
            WHEN critically = 'critical' AND reaction_minutes > 1 THEN 1
            WHEN critically = 'high' AND reaction_minutes > 3 THEN 1
            WHEN critically = 'medium' AND reaction_minutes > 5 THEN 1
            WHEN critically = 'low' AND reaction_minutes > 10 THEN 1
            ELSE 0
        END
    ) AS overdue_alerts
FROM reaction_times
GROUP BY critically
ORDER BY 
    CASE critically 
        WHEN 'critical' THEN 1 
        WHEN 'high' THEN 2 
        WHEN 'medium' THEN 3 
        WHEN 'low' THEN 4 
    END;