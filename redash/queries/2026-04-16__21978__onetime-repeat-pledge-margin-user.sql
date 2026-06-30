-- Redash query export
-- id: 21978
-- name: onetime & repeat pledge margin user
-- created_at: 2026-04-16T16:10:41.205Z
-- updated_at: 2026-04-16T16:10:41.205Z
-- tags: (none)
-- categories: mtf
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
    month,
    CASE 
        WHEN pledge_count = 1 THEN 'one_time'
        ELSE 'repeat'
    END AS user_type,
    COUNT(DISTINCT client_id) AS users
FROM (
    SELECT 
        client_id,
        DATE_TRUNC('month', created_time)::DATE AS month,
        COUNT(*) AS pledge_count
    FROM eq_fo_margin_pledge.pledge_request
    WHERE internal_status = 7
      AND created_time >= '2025-04-01'
    GROUP BY 1,2
) t
GROUP BY 1,2
ORDER BY 1,2;
