-- Redash query export
-- id: 22277
-- name: EBU mtu bucketisation convert
-- created_at: 2026-05-07T07:28:24.851Z
-- updated_at: 2026-05-07T08:00:23.407Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH mtu_users AS (
    SELECT
        user_id,
        last_trade_date
    FROM analytics_team.ever_traded_users_behavoiour4
    WHERE DATE_TRUNC('month', last_trade_date) = DATE_TRUNC('month', CURRENT_DATE)
),
second_last_trade AS (
    SELECT
        client_id::varchar AS user_id,
        MAX(good_till_days_date)::date AS second_last_trade_date
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND good_till_days_date IS NOT NULL
      AND good_till_days_date::date < (
            SELECT MIN(last_trade_date) 
            FROM mtu_users
      )
    GROUP BY 1
),
base AS (
    SELECT
        m.user_id,
        CASE 
            WHEN s.second_last_trade_date IS NULL THEN '9. First Trade Ever'
            WHEN m.last_trade_date::date - s.second_last_trade_date <= 7 THEN '1. <=7 days'
            WHEN m.last_trade_date::date - s.second_last_trade_date BETWEEN 8 AND 15 THEN '2. 7-15 days'
            WHEN m.last_trade_date::date - s.second_last_trade_date BETWEEN 16 AND 30 THEN '3. 16-30 days'
            WHEN m.last_trade_date::date - s.second_last_trade_date BETWEEN 31 AND 60 THEN '4. 30-60 days'
            WHEN m.last_trade_date::date - s.second_last_trade_date BETWEEN 61 AND 180 THEN '5. 60-180 days'
            WHEN m.last_trade_date::date - s.second_last_trade_date BETWEEN 181 AND 360 THEN '6. 180-360 days'
            WHEN m.last_trade_date::date - s.second_last_trade_date BETWEEN 361 AND 730 THEN '7. 360-720 days'
            ELSE '8. >720 days'
        END AS ltd_bucket,
        e.fo_last_trade_date,
        e.eq_last_trade_date
    FROM mtu_users m
    LEFT JOIN second_last_trade s
        ON m.user_id = s.user_id
    LEFT JOIN analytics_team.ever_traded_users_behavoiour4 e
        ON m.user_id = e.user_id
),
etf_users AS (
    SELECT
        client_id::varchar AS user_id,
        MAX(good_till_days_date)::date AS etf_last_trade_date
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ETF'
      AND traded_qty > 0
    GROUP BY 1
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
final AS (
    SELECT
        b.ltd_bucket,
        COUNT(DISTINCT b.user_id) AS distinct_users,
        COUNT(DISTINCT CASE WHEN b.fo_last_trade_date IS NOT NULL THEN b.user_id END) AS fno_users,
        COUNT(DISTINCT CASE WHEN b.eq_last_trade_date IS NOT NULL THEN b.user_id END) AS eq_users,
        COUNT(DISTINCT CASE WHEN m.user_id IS NOT NULL THEN b.user_id END) AS mtf_users,
        COUNT(DISTINCT CASE WHEN e.user_id IS NOT NULL THEN b.user_id END) AS etf_users
    FROM base b
    LEFT JOIN mtf_users m ON b.user_id = m.user_id
    LEFT JOIN etf_users e ON b.user_id = e.user_id
    GROUP BY 1
)

-- Row 0: Total MTU summary
SELECT
    '0. MTU Users This Month' AS ltd_bucket,
    COUNT(DISTINCT b.user_id) AS distinct_users,
    COUNT(DISTINCT CASE WHEN b.fo_last_trade_date IS NOT NULL THEN b.user_id END) AS fno_users,
    COUNT(DISTINCT CASE WHEN b.eq_last_trade_date IS NOT NULL THEN b.user_id END) AS eq_users,
    COUNT(DISTINCT CASE WHEN m.user_id IS NOT NULL THEN b.user_id END) AS mtf_users,
    COUNT(DISTINCT CASE WHEN e.user_id IS NOT NULL THEN b.user_id END) AS etf_users
FROM base b
LEFT JOIN mtf_users m ON b.user_id = m.user_id
LEFT JOIN etf_users e ON b.user_id = e.user_id

UNION ALL

-- Rows 1-9: Bucket breakdown
SELECT * FROM final

ORDER BY 1;
