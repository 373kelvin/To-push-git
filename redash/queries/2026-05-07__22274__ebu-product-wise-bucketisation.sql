-- Redash query export
-- id: 22274
-- name: EBU product wise bucketisation
-- created_at: 2026-05-07T06:30:54.581Z
-- updated_at: 2026-05-07T06:30:54.581Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH base AS (
    SELECT
        user_id,
        CASE 
            WHEN CURRENT_DATE::date - last_trade_date::date <= 7 THEN '1. <=7 days'
            WHEN CURRENT_DATE::date - last_trade_date::date BETWEEN 8 AND 15 THEN '2. 7-15 days'
            WHEN CURRENT_DATE::date - last_trade_date::date BETWEEN 16 AND 30 THEN '3. 16-30 days'
            WHEN CURRENT_DATE::date - last_trade_date::date BETWEEN 31 AND 60 THEN '4. 30-60 days'
            WHEN CURRENT_DATE::date - last_trade_date::date BETWEEN 61 AND 180 THEN '5. 60-180 days'
            WHEN CURRENT_DATE::date - last_trade_date::date BETWEEN 181 AND 360 THEN '6. 180-360 days'
            WHEN CURRENT_DATE::date - last_trade_date::date BETWEEN 361 AND 730 THEN '7. 360-720 days'
            ELSE '8. >720 days'
        END AS ltd_bucket,
        fo_last_trade_date,
        eq_last_trade_date
    FROM analytics_team.ever_traded_users_behavoiour4
),
mtf_users AS (
    SELECT
        client_id AS user_id,
        MAX(good_till_days_date)::date AS mtf_last_trade_date
    FROM eq_summary.order_summary
    WHERE product_name = 'MTF'
      AND traded_qty > 0
      AND good_till_days_date IS NOT NULL
    GROUP BY 1
),
etf_users AS (
    SELECT
        client_id::varchar AS user_id,
        MAX(good_till_days_date)::date AS etf_last_trade_date
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ETF'
      AND traded_qty > 0
    GROUP BY 1
)
SELECT
    b.ltd_bucket,
    COUNT(DISTINCT b.user_id) AS distinct_users,
    COUNT(DISTINCT CASE
        WHEN b.fo_last_trade_date IS NOT NULL
        THEN b.user_id
    END) AS fno_users,
    COUNT(DISTINCT CASE
        WHEN b.eq_last_trade_date IS NOT NULL
        THEN b.user_id
    END) AS eq_users,
    COUNT(DISTINCT CASE
        WHEN m.user_id IS NOT NULL
        THEN b.user_id
    END) AS mtf_users,
    COUNT(DISTINCT CASE
        WHEN e.user_id IS NOT NULL
        THEN b.user_id
    END) AS etf_users
FROM base b
LEFT JOIN mtf_users m
    ON b.user_id = m.user_id
LEFT JOIN etf_users e
    ON b.user_id = e.user_id
GROUP BY 1
ORDER BY 1;
