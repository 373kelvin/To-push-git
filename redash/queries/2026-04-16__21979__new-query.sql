-- Redash query export
-- id: 21979
-- name: New Query
-- created_at: 2026-04-16T17:27:33.847Z
-- updated_at: 2026-04-16T17:27:33.847Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH orders AS (
    SELECT DISTINCT 
        security_id,
        segment
    FROM eq_summary.order_summary
    WHERE good_till_days_date >= '2025-04-01'
)

SELECT 
    DATE_TRUNC('month', pr.created_time)::DATE AS month,

    CASE 
        WHEN o.segment = 'D' THEN 'FNO'
        WHEN o.segment = 'E' THEN 'EQUITY'
        ELSE 'OTHER'
    END AS product,

    COUNT(DISTINCT pr.client_id) AS users,
    COUNT(DISTINCT pr.request_id) AS requests

FROM eq_fo_margin_pledge.pledge_request pr

JOIN eq_fo_margin_pledge.pledge_transaction pt
    ON pr.request_id = pt.pledge_request_id

LEFT JOIN orders o
    ON pt.security_id = o.security_id

WHERE pr.internal_status = 7
  AND pr.created_time >= '2025-04-01'

GROUP BY 1,2
ORDER BY 1,2;
