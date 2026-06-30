-- Redash query export
-- id: 21172
-- name: first tradeDEC ,product-wise retention  for jan 2026
-- created_at: 2026-02-20T04:08:07.154Z
-- updated_at: 2026-02-20T04:08:07.154Z
-- tags: (none)
-- categories: retention, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH dec_users AS (
    SELECT client_id AS user_id
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
    GROUP BY client_id
    HAVING MIN(good_till_days_date) >= '2025-12-01'
       AND MIN(good_till_days_date) <  '2026-01-01'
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
    SUM(CASE WHEN total_products = 1 THEN 1 ELSE 0 END) AS exactly_1_product,
    SUM(CASE WHEN total_products = 2 THEN 1 ELSE 0 END) AS exactly_2_product,
    SUM(CASE WHEN total_products = 3 THEN 1 ELSE 0 END) AS exactly_3_product,
    SUM(CASE WHEN total_products = 4 THEN 1 ELSE 0 END) AS exactly_4_product,
    SUM(CASE WHEN total_products = 0 THEN 1 ELSE 0 END) AS zero_product,
    sum(case when total_products >= 1 THEN 1 ELSE 0 END) as retention

FROM product_counts;
