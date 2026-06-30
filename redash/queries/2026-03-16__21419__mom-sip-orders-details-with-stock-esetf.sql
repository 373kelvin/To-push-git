-- Redash query export
-- id: 21419
-- name: MOM SIP orders details with stock ES/ETF
-- created_at: 2026-03-16T07:32:30.375Z
-- updated_at: 2026-03-16T07:32:30.375Z
-- tags: (none)
-- categories: mf
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
    TO_CHAR(DATE_TRUNC('month', order_date), 'YYYY-MM') AS month,
    COUNT(*) AS sip_initiated,
    COUNT(CASE WHEN order_status = 'Traded' THEN 1 END) AS sip_registered,
    COUNT(CASE WHEN order_status = 'Traded' AND product_type = 'ES' THEN 1 END) AS es_stock,
    COUNT(CASE WHEN order_status = 'Traded' AND product_type = 'ETF' THEN 1 END) AS etf_stock,
    COUNT(CASE WHEN order_status = 'Traded' AND mandate_present = 'YES' THEN 1 END) AS mandate_registered,
    COUNT(CASE WHEN order_status = 'Traded' AND mandate_present = 'NO' THEN 1 END) AS non_mandate_registered
FROM (
    SELECT DISTINCT
        o.sip_id,
        o.order_date,
        o.order_status,
        o.product_type,
        CASE WHEN m.user_id IS NOT NULL THEN 'YES' ELSE 'NO' END AS mandate_present
    FROM analytics_team.prt_order_sum_sip o
    LEFT JOIN (
        SELECT 
            user_id,
            mandate_start_date,
            COALESCE(JSON_EXTRACT_PATH_TEXT(meta_data, 'deletedOn')::date, '2099-12-31'::date) AS deleted_on,
            COALESCE(JSON_EXTRACT_PATH_TEXT(meta_data, 'pausedOn')::date, '2099-12-31'::date) AS paused_on
        FROM pm_mandates.mandate_entity
        WHERE client_origin = 22
    ) m ON o.client_id = m.user_id
        AND m.mandate_start_date <= o.order_date
        AND m.deleted_on >= o.order_date
        AND m.paused_on >= o.order_date
    WHERE o.order_date IS NOT NULL
)
GROUP BY 1
ORDER BY 1 DESC;
