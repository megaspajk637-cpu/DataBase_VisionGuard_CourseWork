-- 1 представление для просмотра и анализа тревог с информацией об ответственных операторах, взяли обычное представление, т.к. данные о тревогах и их статусах должны быть актуальными при каждом обращении

CREATE VIEW visionguard.alert_work_queue AS
SELECT a.alert_id, a.event_id, a.rule_id, a.operator_id, o.full_name AS operator_name, a.critically, a.status, a.created_at, a.closed_at, a.alert_source
FROM visionguard.alert AS a
LEFT JOIN visionguard.operator AS o ON o.operator_id = a.operator_id;


-- 2 представление для просмотра текущих дежурств и распредееления операторов по камерам, взяли обычное, т.к. инф о текущих сменах должна быть актуальной при каждом обращении

CREATE VIEW visionguard.active_shifts AS
SELECT s.shift_id, o.operator_id, o.full_name AS operator_name, c.name, c.location, c.status, s.started_at, CURRENT_TIMESTAMP - s.started_at AS shift_duration
FROM visionguard.shift AS s
INNER JOIN visionguard.operator AS o ON o.operator_id = s.operator_id
INNER JOIN visionguard.camera AS c ON c.camera_id = s.camera_id
WHERE s.ended_at IS NULL;


-- 3 представление для просмотра актуальных настроек правил тревог без их исторических версий, обычное представлене, т.к. инф об изменении правил должна быть актуальной при каждом обращении

CREATE VIEW visionguard.active_detection_rules AS
SELECT rule_id, rule_key, version, object_class, zone_type, min_confidence, critically, priority, valid_from
FROM visionguard.detection_rule
WHERE valid_to IS NULL;


-- 4 представление для просмотра нагрузки операторов и результатов обрабокт тревог, взяли для разнообразия материализованное представление, можно использовать, например, для отчета, не обязательно каждый раз обновлять представление + улучшит быстродействие

CREATE MATERIALIZED VIEW visionguard.mv_operator_statistics AS
SELECT o.operator_id, o.full_name, COUNT(a.alert_id) AS total_alerts, 
    SUM(CASE WHEN a.status = 'resolved' THEN 1 ELSE 0 END) AS resolved_alerts,
    SUM(CASE WHEN a.status IN ('open', 'acknowledged') THEN 1 ELSE 0 END) AS unresolved_alerts,
    CASE WHEN COUNT(a.alert_id) > 0 THEN SUM(CASE WHEN a.status = 'resolved' THEN 1 ELSE 0 END) * 100.0 / COUNT(a.alert_id)
        ELSE 0
        END AS resolution_rate,
    AVG(a.closed_at - a.created_at) AS avg_resolution_time
FROM visionguard.operator AS o
LEFT JOIN visionguard.alert AS a ON o.operator_id = a.operator_id
GROUP BY o.operator_id;

--если надо обновить, то REFRESH MATERIALIZED VIEW visionguard.mv_operator_statistics;


-- 5 представления для просмотра частоты срабатывания правил детекции и сравнение их различных версий, снова взяли материализованное представление, т.к. инф о частоте срабатывания может быть нужна для периодичного анализа и не обязательно каждый раз обновлять представление + улучшит быстродействие 

CREATE MATERIALIZED VIEW visionguard.mv_rule_statistics AS
SELECT r.rule_id, r.rule_key, r.version, r.critically, r.priority, COUNT(a.alert_id) AS total_alerts, AVG(e.confidence) AS avg_confidence,
    MAX(a.created_at) AS last_triggered_at
FROM visionguard.detection_rule AS r
LEFT JOIN visionguard.alert AS a ON r.rule_id = a.rule_id AND a.alert_source = 'automatic'
LEFT JOIN visionguard.detection_event AS e ON a.event_id = e.event_id
GROUP BY r.rule_id;

-- если надо обновить, то REFRESH MATERIALIZED VIEW visionguard.mv_rule_statistics;

