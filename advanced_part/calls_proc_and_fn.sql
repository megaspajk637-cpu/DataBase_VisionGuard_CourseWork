-- Функции 1. fn_event_rate(cur_camera, from_d, to_d)
SELECT * from VisionGuard.fn_event_rate(1, '2026-11-16 00:24:00.911+05:00', '2026-11-16 20:00:00.911+05:00');

-- 2. fn_top_classes(days)
SELECT * from VisionGuard.fn_top_classes(40);

-- 3. fn_operator_avg_response(cur_operator_id)
SELECT VisionGuard.fn_operator_avg_response(1);
SELECT VisionGuard.fn_operator_avg_response(8);
SELECT VisionGuard.fn_operator_avg_response(13); -- выведет NULL, так как оператор с id = 13 не оставил ни одного комментария 
SELECT VisionGuard.fn_operator_avg_response(10); -- выведет NULL, так как оператор с id = 10 не оставил ни одного комментария (не активен - is_active = FALSE)

-- Процедуры 1. proc_resolve_alert(alert, operator, comment)
CALL VisionGuard.proc_resolve_alert(4, 3, 'Закрываю тревогу для теста');
CALL VisionGuard.proc_resolve_alert(10, 3, '');
-- CALL VisionGuard.proc_resolve_alert(5, 300, ''); -- выведет ошибку "Оператор с ID 300 не найден", т.к. такой оператор не существует в базе

SELECT a.alert_id, a.status, a.closed_at, ac.comment_id, ac.comment_text, ac.created_at AS comment_created_at
FROM VisionGuard.Alert AS a
LEFT JOIN VisionGuard.alert_comment AS ac ON ac.alert_id = a.alert_id
WHERE a.alert_id = 4 OR a.alert_id = 10
ORDER BY ac.created_at DESC;

-- 2. proc_recalc_daily_stats(date)
CALL VisionGuard.proc_recalc_daily_stats('2026-11-18');

SELECT *
FROM VisionGuard.Camera_day_statistics
WHERE statistics_date = '2026-11-18'
ORDER BY camera_id;
