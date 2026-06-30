-- Redash query export
-- id: 21479
-- name: SIP  mandate retention
-- created_at: 2026-03-18T09:27:01.757Z
-- updated_at: 2026-03-19T04:23:29.262Z
-- tags: (none)
-- categories: retention, mf, payments
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT 
    TO_CHAR(f.first_month, 'YYYY-MM') AS first_month,
    TO_CHAR(DATE_TRUNC('month', o.order_date), 'YYYY-MM') AS trade_month,
    COUNT(DISTINCT o.client_id) AS users,
    COUNT(distinct order_id) AS orders
FROM 

-- get first trade month per user
(
    SELECT 
        client_id,
        MIN(DATE_TRUNC('month', order_date)) AS first_month
    FROM analytics_team.vw_sip_order_with_mandate
    WHERE order_status = 'Traded'
      AND mandate_success = 'YES'
    --  AND order_date >= '2023-01-01'
    GROUP BY client_id
) f

LEFT JOIN analytics_team.vw_sip_order_with_mandate o
    ON f.client_id = o.client_id
    AND o.order_status = 'Traded'
    AND mandate_success = 'YES'
    AND o.order_date >= f.first_month

GROUP BY 1,2
ORDER BY 1,2;
