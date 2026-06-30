-- Redash query export
-- id: 21980
-- name: New Query
-- created_at: 2026-04-16T17:27:40.284Z
-- updated_at: 2026-04-16T17:27:40.284Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
    DATE_TRUNC('month', pr.created_time)::DATE AS month,

    CASE 
        WHEN sm.sm_segment = 'D' THEN 'FNO'
        WHEN sm.sm_segment = 'E' THEN 'EQUITY'
        ELSE 'OTHER'
    END AS product,

    COUNT(DISTINCT pr.client_id) AS users,
    COUNT(DISTINCT pr.request_id) AS requests

FROM eq_fo_margin_pledge.pledge_request pr

JOIN eq_fo_margin_pledge.pledge_transaction pt
ON pr.request_id = pt.pledge_request_id

JOIN eq_mo_oms.security_master sm
ON pt.security_id = sm.sm_scrip_code

WHERE pr.internal_status = 7
AND pr.created_time >= '2025-04-01'

GROUP BY 1,2
ORDER BY 1,2;
