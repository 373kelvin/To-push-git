-- Redash query export
-- id: 21177
-- name: CORR : first tradeDEC ,product-wise retention  for jan 2026
-- created_at: 2026-02-20T05:24:31.517Z
-- updated_at: 2026-02-23T04:03:41.937Z
-- tags: (none)
-- categories: retention, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH all_trades AS (

    SELECT 
        client_id::text AS user_id,
        good_till_days_date AS trade_date
    FROM eq_summary.order_summary
    WHERE traded_qty > 0

    UNION 

    SELECT 
        pm_user_id::text AS user_id,
        purchase_date AS trade_date
    FROM mf_transaction.mf_transaction
),

dec_users AS (
    SELECT user_id
    FROM all_trades
    GROUP BY user_id
    HAVING MIN(trade_date) >= '2025-12-01'
       AND MIN(trade_date) <  '2026-01-01'
)

SELECT COUNT(*) AS dec_first_trade_users
FROM dec_users;
