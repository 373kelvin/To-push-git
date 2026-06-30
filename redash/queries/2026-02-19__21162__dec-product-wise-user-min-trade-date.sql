-- Redash query export
-- id: 21162
-- name: DEC product-wise user min trade date
-- created_at: 2026-02-19T08:08:41.094Z
-- updated_at: 2026-02-19T08:09:37.552Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH first_dec AS (
    
    SELECT user_id, MIN(trade_date)::date AS first_trade_dec
    FROM (

        SELECT user_id::varchar AS user_id, sip_start_date::date AS trade_date
        FROM mf_transaction.mf_user_sip
        WHERE date(sip_start_date) >= '2025-12-01'
          AND date(sip_start_date) < '2026-01-01'

        UNION ALL

     
        SELECT client_id::varchar AS user_id, good_till_days_date::date AS trade_date
        FROM eq_summary.order_summary
        WHERE date(good_till_days_date) >= '2025-12-01'
          AND date(good_till_days_date) < '2026-01-01'
          AND traded_qty > 0
    ) t
    GROUP BY user_id
),

mf_jan AS (
    SELECT user_id::varchar AS user_id, MIN(sip_start_date)::date AS mf_jan
    FROM mf_transaction.mf_user_sip
    WHERE status = 'ACTIVE'
      AND date(sip_start_date) >= '2026-01-01'
      AND date(sip_start_date) < '2026-02-01'
    GROUP BY user_id
),

eq_jan AS (
    SELECT client_id::varchar AS user_id, MIN(good_till_days_date)::date AS eq_jan
    FROM eq_summary.order_summary
    WHERE segment = 'E'
      AND traded_qty > 0
      AND date(good_till_days_date) >= '2026-01-01'
      AND date(good_till_days_date) < '2026-02-01'
    GROUP BY client_id
),

fo_jan AS (
    SELECT client_id::varchar AS user_id, MIN(good_till_days_date)::date AS fo_jan
    FROM eq_summary.order_summary
    WHERE segment = 'D'
      AND traded_qty > 0
      AND date(good_till_days_date) >= '2026-01-01'
      AND date(good_till_days_date) < '2026-02-01'
    GROUP BY client_id
),

mtf_jan AS (
    SELECT client_id::varchar AS user_id, MIN(good_till_days_date)::date AS mtf_jan
    FROM eq_summary.order_summary
    WHERE product = 'F'
      AND traded_qty > 0
      AND date(good_till_days_date) >= '2026-01-01'
      AND date(good_till_days_date) < '2026-02-01'
    GROUP BY client_id
)

SELECT 
    f.user_id,
    mf.mf_jan,
    eq.eq_jan,
    fo.fo_jan,
    mtf.mtf_jan
FROM first_dec f
LEFT JOIN mf_jan mf ON f.user_id = mf.user_id
LEFT JOIN eq_jan eq ON f.user_id = eq.user_id
LEFT JOIN fo_jan fo ON f.user_id = fo.user_id
LEFT JOIN mtf_jan mtf ON f.user_id = mtf.user_id
ORDER BY f.user_id;
