-- Redash query export
-- id: 22282
-- name: New Query
-- created_at: 2026-05-07T08:03:17.092Z
-- updated_at: 2026-05-07T08:03:17.092Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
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
-- Last month same day segment wise last trade per user
last_month_trade AS (
    SELECT
        client_id::varchar AS user_id,
        MAX(good_till_days_date)::date AS last_trade_as_of_last_month,
        -- FNO
        MAX(CASE 
            WHEN segment = 'D' 
            THEN good_till_days_date::date 
        END) AS fno_last_trade_date,
        -- Equity (excluding MTF)
        MAX(CASE 
            WHEN segment = 'E' 
             AND (product_name IS NULL OR product_name <> 'MTF')
            THEN good_till_days_date::date 
        END) AS eq_last_trade_date,
        -- MTF
        MAX(CASE 
            WHEN product_name = 'MTF' 
            THEN good_till_days_date::date 
        END) AS mtf_last_trade_date,
        -- ETF
        MAX(CASE 
            WHEN exch_instrument_type = 'ETF' 
            THEN good_till_days_date::date 
        END) AS etf_last_trade_date
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND good_till_days_date IS NOT NULL
      AND good_till_days_date::date < (CURRENT_DATE - INTERVAL '1 month')::date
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
    LEFT JOIN second_last_trade s ON m.user_id = s.user_id
    LEFT JOIN analytics_team.ever_traded_users_behavoiour4 e ON m.user_id = e.user_id
),
-- Same users bucketed as of last month same day using derived segment dates
base_last_month AS (
    SELECT
        m.user_id,
        CASE 
            WHEN l.last_trade_as_of_last_month IS NULL THEN '9. First Trade Ever'
            WHEN (CURRENT_DATE - INTERVAL '1 month')::date - l.last_trade_as_of_last_month <= 7 THEN '1. <=7 days'
            WHEN (CURRENT_DATE - INTERVAL '1 month')::date - l.last_trade_as_of_last_month BETWEEN 8 AND 15 THEN '2. 7-15 days'
            WHEN (CURRENT_DATE - INTERVAL '1 month')::date - l.last_trade_as_of_last_month BETWEEN 16 AND 30 THEN '3. 16-30 days'
            WHEN (CURRENT_DATE - INTERVAL '1 month')::date - l.last_trade_as_of_last_month BETWEEN 31 AND 60 THEN '4. 30-60 days'
            WHEN (CURRENT_DATE - INTERVAL '1 month')::date - l.last_trade_as_of_last_month BETWEEN 61 AND 180 THEN '5. 60-180 days'
            WHEN (CURRENT_DATE - INTERVAL '1 month')::date - l.last_trade_as_of_last_month BETWEEN 181 AND 360 THEN '6. 180-360 days'
            WHEN (CURRENT_DATE - INTERVAL '1 month')::date - l.last_trade_as_of_last_month BETWEEN 361 AND 730 THEN '7. 360-720 days'
            ELSE '8. >720 days'
        END AS ltd_bucket,
        l.fno_last_trade_date,
        l.eq_last_trade_date,
        l.mtf_last_trade_date,
        l.etf_last_trade_date
    FROM mtu_users m
    LEFT JOIN last_month_trade l ON m.user_id = l.user_id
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
final_current AS (
    -- Row 0: summary
    SELECT
        '0. MTU Users This Month' AS ltd_bucket,
        'Current Month' AS period,
        COUNT(DISTINCT b.user_id) AS distinct_users,
        COUNT(DISTINCT CASE WHEN b.fo_last_trade_date IS NOT NULL THEN b.user_id END) AS fno_users,
        COUNT(DISTINCT CASE WHEN b.eq_last_trade_date IS NOT NULL THEN b.user_id END) AS eq_users,
        COUNT(DISTINCT CASE WHEN m.user_id IS NOT NULL THEN b.user_id END) AS mtf_users,
        COUNT(DISTINCT CASE WHEN e.user_id IS NOT NULL THEN b.user_id END) AS etf_users
    FROM base b
    LEFT JOIN mtf_users m ON b.user_id = m.user_id
    LEFT JOIN etf_users e ON b.user_id = e.user_id

    UNION ALL

    -- Rows 1-9: bucket breakdown
    SELECT
        b.ltd_bucket,
        'Current Month' AS period,
        COUNT(DISTINCT b.user_id) AS distinct_users,
        COUNT(DISTINCT CASE WHEN b.fo_last_trade_date IS NOT NULL THEN b.user_id END) AS fno_users,
        COUNT(DISTINCT CASE WHEN b.eq_last_trade_date IS NOT NULL THEN b.user_id END) AS eq_users,
        COUNT(DISTINCT CASE WHEN m.user_id IS NOT NULL THEN b.user_id END) AS mtf_users,
        COUNT(DISTINCT CASE WHEN e.user_id IS NOT NULL THEN b.user_id END) AS etf_users
    FROM base b
    LEFT JOIN mtf_users m ON b.user_id = m.user_id
    LEFT JOIN etf_users e ON b.user_id = e.user_id
    GROUP BY 1, 2
),
final_last_month AS (
    -- Row 0: summary
    SELECT
        '0. MTU Users This Month' AS ltd_bucket,
        'Last Month Same Day' AS period,
        COUNT(DISTINCT b.user_id) AS distinct_users,
        COUNT(DISTINCT CASE WHEN b.fno_last_trade_date IS NOT NULL THEN b.user_id END) AS fno_users,
        COUNT(DISTINCT CASE WHEN b.eq_last_trade_date IS NOT NULL THEN b.user_id END) AS eq_users,
        COUNT(DISTINCT CASE WHEN b.mtf_last_trade_date IS NOT NULL THEN b.user_id END) AS mtf_users,
        COUNT(DISTINCT CASE WHEN b.etf_last_trade_date IS NOT NULL THEN b.user_id END) AS etf_users
    FROM base_last_month b

    UNION ALL

    -- Rows 1-9: bucket breakdown
    SELECT
        b.ltd_bucket,
        'Last Month Same Day' AS period,
        COUNT(DISTINCT b.user_id) AS distinct_users,
        COUNT(DISTINCT CASE WHEN b.fno_last_trade_date IS NOT NULL THEN b.user_id END) AS fno_users,
        COUNT(DISTINCT CASE WHEN b.eq_last_trade_date IS NOT NULL THEN b.user_id END) AS eq_users,
        COUNT(DISTINCT CASE WHEN b.mtf_last_trade_date IS NOT NULL THEN b.user_id END) AS mtf_users,
        COUNT(DISTINCT CASE WHEN b.etf_last_trade_date IS NOT NULL THEN b.user_id END) AS etf_users
    FROM base_last_month b
    GROUP BY 1, 2
)

SELECT * FROM final_current
UNION ALL
SELECT * FROM final_last_month
ORDER BY period DESC, ltd_bucket;
