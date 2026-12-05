WITH period AS(
    SELECT TIMESTAMPTZ '2026-11-14 00:00:00+05:00' AS start, TIMESTAMPTZ '2026-11-19 00:00:00+05:00' AS end
), history AS(
    SELECT camera_id, old_status, new_status, changed_at,
        LEAD(changed_at) OVER camera_history AS next_change_time,
        ROW_NUMBER() OVER camera_history AS change_number
    FROM visionguard.camera_status_log
    WINDOW camera_history AS(
        PARTITION BY camera_id ORDER BY changed_at, log_id
    )
), intervals AS(
    SELECT camera_id, new_status AS current_status, changed_at AS start_time, next_change_time AS end_time
    FROM history
    UNION ALL

    SELECT h.camera_id, h.old_status, cam.created_at, h.changed_at
    FROM history AS h
    JOIN visionguard.camera AS cam ON cam.camera_id = h.camera_id
    WHERE h.change_number = 1
    UNION ALL

    SELECT cam.camera_id, cam.status, cam.created_at, NULL
    FROM visionguard.camera AS cam
    WHERE NOT EXISTS (
        SELECT 1
        FROM visionguard.camera_status_log AS h
        WHERE h.camera_id = cam.camera_id
    )
), time_clips AS(
    SELECT int.camera_id, int.current_status,
        GREATEST(int.start_time, p.start) AS start_time,
        LEAST(int.end_time, p.end) AS end_time
    FROM intervals AS int
    CROSS JOIN period AS p
), time_intervals AS(
    SELECT camera_id, current_status, end_time-start_time AS time_interval
    FROM time_clips
    WHERE start_time < end_time
), minutes_intervals AS(
    SELECT camera_id, current_status,
        date_part('day', time_interval)::numeric*1440 + date_part('hour', time_interval)::numeric*60 + date_part('minute', time_interval)::numeric + date_part('second', time_interval)::numeric/60 AS minutes
    FROM time_intervals
), minutes_sums AS(
    SELECT camera_id,
        ROUND(SUM(minutes), 2) AS minutes_sum,
        ROUND(SUM(CASE WHEN current_status = 'offline' THEN minutes ELSE 0 END), 2) AS minutes_offline,
        ROUND(SUM(CASE WHEN current_status = 'maintenance' THEN minutes ELSE 0 END), 2) AS minutes_maintenance
    FROM minutes_intervals
    GROUP BY camera_id
)
SELECT cam.camera_id, cam.name AS camera_name,
    stat.minutes_sum, stat.minutes_offline, stat.minutes_maintenance
FROM visionguard.camera AS cam
LEFT JOIN minutes_sums AS stat ON stat.camera_id = cam.camera_id
ORDER BY stat.minutes_offline DESC NULLS LAST, cam.camera_id;