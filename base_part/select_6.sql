SELECT m.model_key,
    COUNT(e.event_id) AS event_count,
    AVG(e.confidence) AS avg_confidence,
    AVG(e.detected_at - e.captured_at) AS avg_processing_time,
    RANK() OVER (ORDER BY AVG(e.confidence) DESC) AS model_rank
FROM VisionGuard.ML_model m
JOIN VisionGuard.Detection_event e ON m.model_id = e.model_id
GROUP BY m.model_key
ORDER BY model_rank;