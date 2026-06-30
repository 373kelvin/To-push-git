-- Redash query export
-- id: 22258
-- name: MOM user if MTU or Book size open
-- created_at: 2026-05-05T15:11:18.067Z
-- updated_at: 2026-05-05T15:11:38.665Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH book_size_users AS (
    SELECT 
        NPT_client_id::VARCHAR AS user_id,
        DATE_TRUNC('month', DATE(npt_archived_date))::date AS month
    FROM eq_mo_oms.net_position_table_archive sub
    LEFT JOIN mf_paytmmoney.user_onboarding_details u 
        ON sub.NPT_client_id = u.user_id
    WHERE 
        NPT_NET_QTY > 0
        AND NPT_Prod_id = 'F'
),

trading_users AS (
    SELECT 
        client_id::VARCHAR AS user_id,
        DATE_TRUNC('month', DATE(good_till_days_date))::date AS month
    FROM eq_summary.order_summary
    WHERE 
        product_name = 'MTF'
        AND traded_qty > 0
        
),

combined AS (
    SELECT user_id, month FROM book_size_users
    UNION
    SELECT user_id, month FROM trading_users
)

SELECT 
    month,
    COUNT(DISTINCT user_id) AS unique_mtf_users
FROM combined
WHERE month IS NOT NULL
GROUP BY 1
ORDER BY 1 DESC;
