-- Redash query export
-- id: 21415
-- name: MOM SIP data - prt vw  ( no fan out )
-- created_at: 2026-03-16T05:32:00.898Z
-- updated_at: 2026-03-16T05:32:47.040Z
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
    FROM analytics_team.prt_order_sum_sip

    UNION ALL

    SELECT DATE_TRUNC('month', first_traded_date) AS month, NULL AS initiated_sip,
           sip_id AS registered_sip, product_type, mandate_present
    FROM (
        SELECT DISTINCT 
            b.sip_id, 
            b.product_type, 
            b.first_traded_date,
            CASE WHEN m.user_id IS NOT NULL THEN 'YES' ELSE 'NO' END AS mandate_present
        FROM (
            SELECT sip_id, client_id, product_type, MIN(order_date) AS first_traded_date
            FROM analytics_team.prt_order_sum_sip
            WHERE order_status = 'Traded'
            GROUP BY sip_id, client_id, product_type
        ) b
        LEFT JOIN (
            SELECT 
                user_id,
                mandate_start_date,
                COALESCE(JSON_EXTRACT_PATH_TEXT(meta_data, 'deletedOn')::date, '2099-12-31'::date) AS deleted_on,
                COALESCE(JSON_EXTRACT_PATH_TEXT(meta_data, 'pausedOn')::date, '2099-12-31'::date) AS paused_on
            FROM pm_mandates.mandate_entity
            WHERE client_origin = 22
        ) m ON b.client_id = m.user_id
            AND m.mandate_start_date <= b.first_traded_date
            AND m.deleted_on >= b.first_traded_date
            AND m.paused_on >= b.first_traded_date
    )
)
GROUP BY 1
ORDER BY 1 DESC;
