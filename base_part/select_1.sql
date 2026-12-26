SELECT z.zone_id, z.name AS zone_name, z.zone_type
FROM visionguard.zone AS Z
WHERE z.is_active AND NOT EXISTS(
    SELECT 1
    FROM visionguard.camera_zone AS cam_z
    JOIN visionguard.camera AS cam ON cam.camera_id = cam_z.camera_id
    WHERE cam_z.zone_id = z.zone_id AND cam_z.is_active AND cam.status = 'online'
)
ORDER BY z.zone_id;