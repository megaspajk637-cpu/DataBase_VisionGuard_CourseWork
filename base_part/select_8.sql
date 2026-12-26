WITH ranked_alerts AS (
    SELECT 
        a.alert_id,
        COALESCE(o.full_name, 'Не назначен') AS operator_name,
        a.critically,
        a.status,
        a.created_at,
        ROW_NUMBER() OVER (
            PARTITION BY COALESCE(a.operator_id, -1) 
            ORDER BY 
                CASE a.critically 
                    WHEN 'critical' THEN 1 
                    WHEN 'high' THEN 2 
                    WHEN 'medium' THEN 3 
                    WHEN 'low' THEN 4 
                END,
                a.created_at ASC
        ) as rn
    FROM VisionGuard.Alert a
    LEFT JOIN VisionGuard.Operator o ON o.operator_id = a.operator_id
    WHERE a.status IN ('open', 'acknowledged')
)
SELECT alert_id, operator_name, critically, status, created_at
FROM ranked_alerts
WHERE rn <= 3
ORDER BY CASE WHEN operator_name = 'Не назначен' THEN 1 ELSE 0 END, operator_name, rn;