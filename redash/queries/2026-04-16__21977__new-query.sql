-- Redash query export
-- id: 21977
-- name: New Query
-- created_at: 2026-04-16T16:08:30.095Z
-- updated_at: 2026-04-16T16:08:30.095Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
    CASE 
        WHEN pledge_months = 1 THEN 'one_time'
        ELSE 'repeat'
    END AS user_type,
    COUNT(DISTINCT client_id) AS users
FROM (
    SELECT 
        client_id,
        COUNT(DISTINCT DATE_TRUNC('month', created_time)) AS pledge_months
    FROM eq_fo_margin_pledge.pledge_request
    WHERE internal_status = 7
      AND created_time >= '2025-04-01'
    GROUP BY 1
) t
GROUP BY 1;
