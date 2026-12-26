WITH suitable_rules AS (
    SELECT e.event_id, e.detected_at, e.object_class, e.confidence,
    z.name AS zone_name, r.rule_id, r.rule_key, r.priority,
    ROW_NUMBER() OVER (
        PARTITION BY e.event_id
        ORDER BY r.priority DESC, r.rule_id
    ) AS rn
    FROM VisionGuard.Detection_event e
    JOIN VisionGuard.Camera_zone cz ON cz.camera_zone_id = e.camera_zone_id
    JOIN VisionGuard.Zone z ON z.zone_id = cz.zone_id
    JOIN VisionGuard.Detection_rule r
    ON r.object_class = e.object_class
    AND r.zone_type = z.zone_type
    AND e.confidence >= r.min_confidence
    AND r.valid_from <= e.detected_at
    AND (r.valid_to IS NULL OR e.detected_at < r.valid_to)
)
SELECT s.event_id, s.detected_at, s.object_class, s.zone_name, s.confidence,
    s.rule_id AS expected_rule_id, s.rule_key AS expected_rule_key,
    s.priority AS expected_priority,
    a.alert_id, a.rule_id AS actual_rule_id,
    actual_rule.priority AS actual_priority,
    CASE WHEN a.alert_id IS NULL THEN 'Нет автоматической тревоги'
    ELSE 'Выбрано неверное правило' END AS problem
FROM suitable_rules s
LEFT JOIN VisionGuard.alert a
    ON a.event_id = s.event_id AND a.alert_source = 'automatic'
LEFT JOIN VisionGuard.Detection_rule actual_rule ON actual_rule.rule_id = a.rule_id
WHERE s.rn = 1
    AND (a.alert_id IS NULL OR a.rule_id <> s.rule_id)
ORDER BY s.event_id;
