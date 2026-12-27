-- 1. интенсивность событий (обнаружения объекта моделью) на камере за интервал времени
DROP FUNCTION IF EXISTS VisionGuard.fn_event_rate(BIGINT, TIMESTAMPTZ, TIMESTAMPTZ);
CREATE OR REPLACE FUNCTION VisionGuard.fn_event_rate(cur_camera_id BIGINT, from_d TIMESTAMPTZ, to_d TIMESTAMPTZ)
RETURNS NUMERIC
LANGUAGE plpgsql
AS $$
BEGIN
    IF from_d >= to_d THEN RETURN NULL; -- проверка корректности дат (если конец меньше или равен начала, возвращаем NULL)
    END IF;
    RETURN (
        SELECT COUNT(*)::NUMERIC
        FROM VisionGuard.Detection_event AS de
        JOIN VisionGuard.Camera_zone AS cz ON cz.camera_zone_id = de.camera_zone_id
        WHERE cz.camera_id = cur_camera_id AND de.detected_at >= from_d AND de.detected_at < to_d
    ) / (EXTRACT(DAY FROM (to_d - from_d)) * 86400
        + EXTRACT(HOUR FROM (to_d - from_d)) * 3600
        + EXTRACT(MINUTE FROM (to_d - from_d)) * 60
        + EXTRACT(SECOND FROM (to_d - from_d)));
END;
$$;

-- 2. топ классов объектов за N дней с количеством событий и средней уверенностью модели (таблица)
DROP FUNCTION IF EXISTS VisionGuard.fn_top_classes(INTEGER);
CREATE OR REPLACE FUNCTION VisionGuard.fn_top_classes(days INTEGER)
RETURNS TABLE (object_class VARCHAR(100), event_count BIGINT, avg_confidence NUMERIC)
LANGUAGE sql
AS $$
    SELECT de.object_class, COUNT(*) AS event_count, AVG(de.confidence)
    FROM VisionGuard.Detection_event AS de
    WHERE de.detected_at >= CURRENT_TIMESTAMP - (days || ' days')::INTERVAL
    GROUP BY de.object_class
    ORDER BY event_count DESC;
$$;

-- 3. среднее время от появления тревоги до первого комментария оператора по назначенным ему тревогам
DROP FUNCTION IF EXISTS VisionGuard.fn_operator_avg_response(BIGINT);
CREATE OR REPLACE FUNCTION VisionGuard.fn_operator_avg_response(cur_operator_id BIGINT)
RETURNS INTERVAL
LANGUAGE sql
AS $$
    SELECT AVG(first_comment.commented_at - a.created_at)
    FROM VisionGuard.alert AS a
    JOIN (
        SELECT ac.alert_id, MIN(ac.created_at) AS commented_at
        FROM VisionGuard.alert_comment AS ac
        WHERE ac.operator_id = cur_operator_id
        GROUP BY ac.alert_id
    ) AS first_comment ON first_comment.alert_id = a.alert_id
    WHERE a.operator_id = cur_operator_id;
$$;
