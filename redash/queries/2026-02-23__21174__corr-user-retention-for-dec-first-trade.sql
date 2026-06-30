-- Redash query export
-- id: 21174
-- name: corr user retention for dec first trade
-- created_at: 2026-02-20T05:24:20.910Z
-- updated_at: 2026-02-23T04:05:07.716Z
-- tags: (none)
-- categories: retention, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH first_trade AS (

    -- EQ first trade
    SELECT 
        client_id::text AS user_id,
        MIN(good_till_days_date) AS first_trade_date
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
    GROUP BY client_id

    UNION ALL

    -- MF first trade
    SELECT 
        pm_user_id::text AS user_id,
        MIN(purchase_date) AS first_trade_date
    FROM mf_transaction.mf_transaction
    GROUP BY pm_user_id
),

user_first_trade AS (
    SELECT 
        user_id,
        MIN(first_trade_date) AS first_trade_date
    FROM first_trade
    GROUP BY user_id
),

dec_users AS (
    SELECT user_id
    FROM user_first_trade
    WHERE first_trade_date >= '2025-12-01'
      AND first_trade_date <  '2026-01-01'
),

user_products AS (
    SELECT 
        d.user_id,

        MAX(CASE WHEN m.pm_user_id IS NOT NULL THEN 1 ELSE 0 END) AS mf_flag,
        MAX(CASE WHEN o.segment = 'E' THEN 1 ELSE 0 END) AS eq_flag,
        MAX(CASE WHEN o.segment = 'D' THEN 1 ELSE 0 END) AS fo_flag,
        MAX(CASE WHEN o.product = 'F' THEN 1 ELSE 0 END) AS mtf_flag

    FROM dec_users d

    LEFT JOIN mf_transaction.mf_transaction m
           ON d.user_id = m.pm_user_id
           AND m.purchase_date >= '2026-01-01'
           AND m.purchase_date <  '2026-02-01'

    LEFT JOIN eq_summary.order_summary o
           ON d.user_id = o.client_id
           AND o.traded_qty > 0
           AND o.good_till_days_date >= '2026-01-01'
           AND o.good_till_days_date <  '2026-02-01'

    GROUP BY d.user_id
),

product_counts AS (
    SELECT 
        user_id,
        (mf_flag + eq_flag + fo_flag + mtf_flag) AS total_products
    FROM user_products
)

SELECT
    COUNT(*) AS total_dec_users,
    SUM(CASE WHEN total_products = 0 THEN 1 ELSE 0 END) AS zero_product,
    SUM(CASE WHEN total_products = 1 THEN 1 ELSE 0 END) AS exactly_1_product,
    SUM(CASE WHEN total_products = 2 THEN 1 ELSE 0 END) AS exactly_2_product,
    SUM(CASE WHEN total_products = 3 THEN 1 ELSE 0 END) AS exactly_3_product,
    SUM(CASE WHEN total_products = 4 THEN 1 ELSE 0 END) AS exactly_4_product,
    SUM(CASE WHEN total_products >= 1 THEN 1 ELSE 0 END) AS retention
FROM product_counts;
