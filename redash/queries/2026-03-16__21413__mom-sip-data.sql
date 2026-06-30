-- Redash query export
-- id: 21413
-- name: MoM SIP data
-- created_at: 2026-03-16T05:18:11.345Z
-- updated_at: 2026-03-16T05:18:52.319Z
-- tags: (none)
-- categories: mf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT 
    TO_CHAR(month, 'YYYY-MM') AS month,
    COUNT(DISTINCT initiated_sip) AS sip_initiated,
    COUNT(DISTINCT registered_sip) AS sip_registered,
    COUNT(DISTINCT CASE WHEN product_type = 'ES' THEN registered_sip END) AS es_stock,
    COUNT(DISTINCT CASE WHEN product_type = 'ETF' THEN registered_sip END) AS etf_stock,
    COUNT(DISTINCT CASE WHEN mandate_present = 'YES' THEN registered_sip END) AS mandate_registered,
    COUNT(DISTINCT CASE WHEN mandate_present = 'NO' THEN registered_sip END) AS non_mandate_registered
FROM (
    SELECT DATE_TRUNC('month', sip_inst_date) AS month, sip_id AS initiated_sip, 
           NULL AS registered_sip, NULL AS product_type, NULL AS mandate_present
    FROM vw_stock_sip_order_summary
    UNION ALL
    SELECT DATE_TRUNC('month', b.first_traded_date) AS month, NULL AS initiated_sip,
           b.sip_id AS registered_sip, b.product_type,
           CASE WHEN m.mandate_id IS NOT NULL THEN 'YES' ELSE 'NO' END AS mandate_present
    FROM (
        SELECT sip_id, client_id, product_type, MIN(order_date) AS first_traded_date
        FROM analytics_team.prt_order_sum_sip
        WHERE order_status = 'Traded'
        GROUP BY sip_id, client_id, product_type
    ) b
    LEFT JOIN pm_mandates.mandate_entity m
        ON b.client_id = m.user_id
        AND m.client_origin = 22
        AND m.mandate_start_date <= b.first_traded_date
        AND (
            JSON_EXTRACT_PATH_TEXT(m.meta_data, 'deletedOn')::date IS NULL 
            OR JSON_EXTRACT_PATH_TEXT(m.meta_data, 'deletedOn')::date >= b.first_traded_date
        )
        AND (
            JSON_EXTRACT_PATH_TEXT(m.meta_data, 'pausedOn')::date IS NULL 
            OR JSON_EXTRACT_PATH_TEXT(m.meta_data, 'pausedOn')::date >= b.first_traded_date
        )
)
GROUP BY 1
ORDER BY 1 DESC;
