-- Redash query export
-- id: 21976
-- name: Margin Pledge - First Pledge retention
-- created_at: 2026-04-16T14:22:18.321Z
-- updated_at: 2026-04-16T14:57:45.331Z
-- tags: (none)
-- categories: retention, mtf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT 
    c.cohort_month,
    DATE_TRUNC('month', p.created_time)::DATE AS activity_month,

    DATEDIFF(
        month,
        c.cohort_month,
        DATE_TRUNC('month', p.created_time)
    ) AS month_number,

    COUNT(DISTINCT p.client_id) AS users

FROM eq_fo_margin_pledge.pledge_request p


JOIN (
    SELECT 
        client_id,
        MIN(DATE_TRUNC('month', created_time))::DATE AS cohort_month
    FROM eq_fo_margin_pledge.pledge_request
    WHERE internal_status = 7
      AND created_time >= '2025-04-01'
    GROUP BY 1
) c
    ON p.client_id = c.client_id

WHERE p.internal_status = 7
  AND p.created_time >= '2025-04-01'

GROUP BY 1,2,3
ORDER BY 1,3;
