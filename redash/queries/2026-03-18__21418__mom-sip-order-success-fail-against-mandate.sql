-- Redash query export
-- id: 21418
-- name: MOM SIP order success fail against mandate
-- created_at: 2026-03-16T07:21:17.225Z
-- updated_at: 2026-03-18T11:58:13.734Z
-- tags: (none)
-- categories: mf, payments
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT 
    TO_CHAR(DATE_TRUNC('month', order_date), 'YYYY-MM') AS month,
    COUNT(distinct order_id) AS total_orders,
    COUNT(distinct CASE WHEN order_status = 'Traded' THEN order_id END) AS Success_Orders,
    COUNT(distinct CASE WHEN order_status = 'Rejected' THEN order_id END) AS Failure_Orders,
    COUNT(distinct CASE WHEN order_status = 'Traded' AND mandate_present = 'YES' THEN order_id END) AS mandate_success,
    COUNT(distinct CASE WHEN order_status = 'Rejected' AND mandate_present = 'YES' THEN order_id END) AS mandate_failures,
    COUNT(distinct CASE WHEN order_status = 'Traded' AND mandate_present = 'NO' THEN order_id END) AS non_mandate_success,
    COUNT(distinct CASE WHEN order_status = 'Rejected' AND mandate_present = 'NO' THEN order_id END) AS non_mandate_failures
FROM (
    SELECT DISTINCT
        o.order_id,
        o.order_date,
        o.order_status,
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
        and ( status = 'SUCCESS' or ( state = 'mandate_failed' 
        and (JSON_EXTRACT_PATH_TEXT(meta_data, 'deletedOn') is not null or JSON_EXTRACT_PATH_TEXT(meta_data, 'pausedOn' ) is not null) ))
    ) m ON o.client_id = m.user_id
        AND m.mandate_start_date <= o.order_date
        AND m.deleted_on >= o.order_date
        AND m.paused_on >= o.order_date
        WHERE o.order_date IS NOT NULL
)
GROUP BY 1
ORDER BY 1 DESC;
