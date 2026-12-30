-- 1. закрыть сообщение, при необходимости добавить комментарий
DROP PROCEDURE IF EXISTS VisionGuard.proc_resolve_alert(BIGINT, BIGINT, TEXT);
CREATE OR REPLACE PROCEDURE VisionGuard.proc_resolve_alert(cur_alert_id BIGINT, cur_operator_id BIGINT, comment TEXT)
LANGUAGE plpgsql
AS $$
DECLARE
    cur_status VARCHAR(12); -- нужна для проверки корректности статуса
BEGIN
    -- проверка корректности входных данных (существование оператора и тревоги, нужный статус тревоги)
    SELECT a.status INTO cur_status
    FROM VisionGuard.Alert AS a
    WHERE a.alert_id = cur_alert_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Тревога с ID % не найдена', cur_alert_id;
    END IF;
    IF cur_status = 'open' THEN
        RAISE EXCEPTION
            'Нельзя закрыть тревогу со статусом open';
    END IF;
    -- если статус = acknowledged, то закрываем тревогу, если статус = resolved, то "перезакрываем тревогу" с уточнениями

    IF NOT EXISTS (
        SELECT 1
        FROM VisionGuard.Operator AS o
        WHERE o.operator_id = proc_resolve_alert.cur_operator_id 
        -- не проверяем, совпадает ли переданный оператор с начазначенным на тревогу, 
        -- так как в случае форс-мажора (например, недоступности назначенного оператора, is_active = False) должно быть возможно закрыть тревогу другим оператором
        -- (при дальнейшей разработке базы данных нужно предусмотреть проверку прав на передачу управления обновлениями статуса тревоги)
    ) THEN
        RAISE EXCEPTION 'Оператор с ID % не найден', proc_resolve_alert.cur_operator_id;
    END IF;

    -- назначаем оператора и закрываем тревогу
    IF cur_status = 'resolved' AND comment IS NOT NULL AND length(trim(comment)) > 0 -- если тревога уже закрыта, возможно обновление только с добавлением комментария с уточнением
    THEN
        UPDATE VisionGuard.Alert AS a
        SET operator_id = proc_resolve_alert.cur_operator_id
        WHERE a.alert_id = proc_resolve_alert.cur_alert_id;
        INSERT INTO VisionGuard.Alert_comment (operator_id, alert_id, comment_text)
        VALUES (proc_resolve_alert.cur_operator_id, proc_resolve_alert.cur_alert_id, comment);
    ELSIF cur_status  = 'acknowledged'
    THEN
        UPDATE VisionGuard.Alert AS a
        SET operator_id = proc_resolve_alert.cur_operator_id, status = 'resolved', closed_at = CURRENT_TIMESTAMP
        WHERE a.alert_id = proc_resolve_alert.cur_alert_id;
        -- добавляем комментарий, если он передан
        IF comment IS NOT NULL AND length(trim(comment)) > 0
        THEN
            INSERT INTO VisionGuard.Alert_comment (operator_id, alert_id, comment_text)
            VALUES (proc_resolve_alert.cur_operator_id, proc_resolve_alert.cur_alert_id, comment);
        END IF;
    END IF;
END;
$$;

-- 2. пересчитать статистику за день в Camera_day_statistics
DROP PROCEDURE IF EXISTS VisionGuard.proc_recalc_daily_stats(DATE);
CREATE OR REPLACE PROCEDURE VisionGuard.proc_recalc_daily_stats(cur_date DATE)
LANGUAGE plpgsql
AS $$
BEGIN
    DELETE FROM VisionGuard.Camera_day_statistics -- удаляет старую статистику, чтобы избежать дубликатов
    -- Новая статистичка не сохранится, если вставка завершится ошибкой и транзакция откатится, тогда в базе останется старая статистика
    WHERE statistics_date = cur_date;
    INSERT INTO VisionGuard.Camera_day_statistics (
        camera_id,
        statistics_date,
        event_count,
        alert_count,
        people_count,
        car_count,
        average_confidence,
        calculated_at
    )
    SELECT
        c.camera_id,
        cur_date,
        COUNT(de.event_id),
        COUNT(a.alert_id),
        COUNT(CASE
            WHEN de.object_class = 'person' THEN 1
        END),
        COUNT(CASE
            WHEN de.object_class = 'car' THEN 1
        END),
        AVG(de.confidence),
        CURRENT_TIMESTAMP
    FROM VisionGuard.Camera AS c
    LEFT JOIN VisionGuard.Camera_zone AS cz ON cz.camera_id = c.camera_id
    LEFT JOIN VisionGuard.Detection_event AS de ON de.camera_zone_id = cz.camera_zone_id
    AND de.captured_at >= cur_date AND de.captured_at < cur_date + 1
    LEFT JOIN VisionGuard.Alert AS a ON a.event_id = de.event_id
    GROUP BY c.camera_id;
END;
$$;
