WITH days_statistic AS(
    SELECT
        camera_id, statistics_date, event_count,
        LAG(statistics_date) OVER camera_day AS prev_date,
        LAG(event_count) OVER camera_day AS prev_event_count
    FROM visionguard.camera_day_statistics
    WINDOW camera_day AS(
        PARTITION BY camera_id ORDER BY statistics_date
    )
), statistic_changes AS(
    SELECT camera_id, statistics_date, event_count, prev_event_count,
        event_count - prev_event_count AS count_change
    FROM days_statistic
    WHERE prev_date = statistics_date-1 AND event_count <> prev_event_count
), change_ranks AS(
    SELECT statistics_date, abs_change,
        ROW_NUMBER() OVER(
            PARTITION BY statistics_date ORDER BY abs_change DESC
        ) AS change_rank
    FROM(
        SELECT DISTINCT statistics_date, ABS(count_change) AS abs_change
        FROM statistic_changes
    )
), camera_ranks AS(
    SELECT
        cam_changes.*,
        cam_ranks.abs_change,
        cam_ranks.change_rank
    FROM statistic_changes AS cam_changes
    JOIN change_ranks AS cam_ranks ON cam_ranks.statistics_date = cam_changes.statistics_date AND cam_ranks.abs_change = ABS(cam_changes.count_change)
)
SELECT
    rank.statistics_date, cam.name AS camera_name, rank.prev_event_count, rank.event_count, rank.count_change, rank.abs_change
FROM camera_ranks AS rank
JOIN visionguard.camera AS cam ON cam.camera_id = rank.camera_id
ORDER BY rank.statistics_date, rank.change_rank, cam.camera_id;