-- Redash query export
-- id: 21175
-- name: corr dec user details os & mf
-- created_at: 2026-02-20T05:24:24.249Z
-- updated_at: 2026-02-23T04:04:48.332Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH first_trade AS (

    SELECT client_id::text AS user_id,
           MIN(good_till_days_date) AS first_trade_date
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
    GROUP BY client_id

    UNION ALL

    SELECT pm_user_id:: text AS user_id,
           MIN(purchase_date) AS first_trade_date
    FROM mf_transaction.mf_transaction
    GROUP BY pm_user_id
),

user_first_trade AS (
    SELECT user_id,
           MIN(first_trade_date) AS first_trade_date
    FROM first_trade
    GROUP BY user_id
),

dec_users AS (
    SELECT user_id
    FROM user_first_trade
    WHERE first_trade_date >= '2025-12-01'
      AND first_trade_date <  '2026-01-01'
)

SELECT 
    d.user_id,

    MIN(m.purchase_date)::date AS mf_jan,

    MIN(CASE WHEN o.segment = 'E' 
             THEN o.good_till_days_date END)::date AS eq_jan,

    MIN(CASE WHEN o.segment = 'D' 
             THEN o.good_till_days_date END)::date AS fo_jan,

    MIN(CASE WHEN o.product = 'F' 
             THEN o.good_till_days_date END)::date AS mtf_jan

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
ORDER BY d.user_id;
