WITH rule_versions AS (
    SELECT rule_id, rule_key, version, min_confidence, priority, critically,
    LAG(min_confidence) OVER w AS previous_confidence,
    LAG(priority) OVER w AS previous_priority,
    LAG(critically) OVER w AS previous_critically
    FROM VisionGuard.Detection_rule
    WINDOW w AS (PARTITION BY rule_key ORDER BY version)
)
SELECT rule_id, rule_key, version,
    previous_confidence, min_confidence,
    min_confidence - previous_confidence AS confidence_change,
    previous_priority, priority,
    priority - previous_priority AS priority_change,
    previous_critically, critically,
    CASE WHEN previous_critically IS NULL THEN 'Первая версия'
    WHEN previous_critically = critically THEN 'Без изменений'
    ELSE 'Изменена' END AS criticality_change
FROM rule_versions
ORDER BY rule_key, version;
