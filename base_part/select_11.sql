SELECT a.alert_id, o.full_name AS operator_name, a.critically, a.status, COALESCE((SELECT MAX(changed_at) FROM VisionGuard.alert_history WHERE alert_id = a.alert_id), a.created_at) AS last_status_change
FROM VisionGuard.Alert a
JOIN VisionGuard.Operator o ON a.operator_id = o.operator_id
WHERE a.status IN ('acknowledged', 'resolved') AND NOT EXISTS (
      SELECT 1 
      FROM VisionGuard.alert_comment 
      WHERE alert_id = a.alert_id
  )
ORDER BY CASE a.critically
    WHEN 'critical' THEN 1
    WHEN 'high' THEN 2
    WHEN 'medium' THEN 3
    WHEN 'low' THEN 4
END,
last_status_change DESC;