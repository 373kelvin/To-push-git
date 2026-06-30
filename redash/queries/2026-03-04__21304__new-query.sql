-- Redash query export
-- id: 21304
-- name: New Query
-- created_at: 2026-03-04T11:54:52.096Z
-- updated_at: 2026-03-04T11:54:52.096Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH user_first_trades AS (
    SELECT 
        user_id,
        MIN(first_trade_date)::DATE AS first_trade_date
    FROM analytics_team.user_wise_onboarding
    WHERE first_trade_date IS NOT NULL
    GROUP BY user_id
),

user_monthly_trades AS (
    SELECT
        client_id AS user_id,
        DATE_TRUNC('month', exch_order_time::DATE)::DATE AS trade_month,
        MAX(exch_order_time::DATE) AS last_trade_in_month
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
     -- AND client_id = 1000042515  -- 👈 remove for full run
    GROUP BY 1, 2
),

month_numbers AS (
    SELECT 0 AS m UNION ALL SELECT 1 UNION ALL SELECT 2
    UNION ALL SELECT 3 UNION ALL SELECT 4 UNION ALL SELECT 5
    UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8
    UNION ALL SELECT 9 UNION ALL SELECT 10 UNION ALL SELECT 11
    UNION ALL SELECT 12 UNION ALL SELECT 13 UNION ALL SELECT 14
    UNION ALL SELECT 15 UNION ALL SELECT 16 UNION ALL SELECT 17
    UNION ALL SELECT 18 UNION ALL SELECT 19 UNION ALL SELECT 20
    UNION ALL SELECT 21 UNION ALL SELECT 22 UNION ALL SELECT 23
    UNION ALL SELECT 24 UNION ALL SELECT 25 UNION ALL SELECT 26
    UNION ALL SELECT 27 UNION ALL SELECT 28 UNION ALL SELECT 29
    UNION ALL SELECT 30 UNION ALL SELECT 31 UNION ALL SELECT 32
    UNION ALL SELECT 33 UNION ALL SELECT 34 UNION ALL SELECT 35
    UNION ALL SELECT 36
),

user_months AS (
    SELECT 
        a.user_id,
        ADD_MONTHS(DATE_TRUNC('month', a.first_trade_date)::DATE, b.m)::DATE AS trade_month_date,
        CASE 
            WHEN b.m <= 6 THEN 'M' || b.m
            ELSE 'M6+'
        END AS m_label
    FROM user_first_trades a
    CROSS JOIN month_numbers b
    WHERE ADD_MONTHS(DATE_TRUNC('month', a.first_trade_date)::DATE, b.m) <= CURRENT_DATE
     -- AND a.user_id = 1000042515  -- 👈 remove for full run
),

-- ✅ Key fix: join trade data onto the FULL month spine first
-- so every month has a row, traded or not
-- then run the window across all months
user_month_asof AS (
    SELECT
        um.user_id,
        um.trade_month_date,
        um.m_label,
        mt.last_trade_in_month,  -- NULL if no trade this month
        -- Window runs over full spine → correctly carries last trade forward
        -- even across months with no trading activity
        MAX(mt.last_trade_in_month) OVER (
            PARTITION BY um.user_id
            ORDER BY um.trade_month_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        ) AS last_trade_date_asof
    FROM user_months um
    LEFT JOIN user_monthly_trades mt
           ON um.user_id = mt.user_id
          AND mt.trade_month = um.trade_month_date  -- ✅ equality only
),

ebu_base AS (
    SELECT 
        ma.user_id,
        TO_CHAR(ma.trade_month_date, 'YYYY-MM') AS months,
        ma.last_trade_date_asof,  -- keep for debugging
        CASE
            -- M0: month of first trade
            WHEN ma.trade_month_date = DATE_TRUNC('month', ft.first_trade_date)::DATE 
            THEN 'M0'

            -- M1-M6: within first 6 months
            WHEN ma.trade_month_date <= ADD_MONTHS(DATE_TRUNC('month', ft.first_trade_date)::DATE, 6) 
            THEN ma.m_label

            -- DORMANT: last trade before this month was > 12 months ago OR never traded
            WHEN ma.last_trade_date_asof < ADD_MONTHS(ma.trade_month_date, -12)
                 OR ma.last_trade_date_asof IS NULL
            THEN 'dormant'

            -- REPEAT: last trade within prev month + not a new user
            WHEN ma.last_trade_date_asof >= ADD_MONTHS(ma.trade_month_date, -1)
                 AND ft.first_trade_date < ADD_MONTHS(ma.trade_month_date, -3)
            THEN 'repeat'

            -- REACT: everything else
            ELSE 'react'

        END AS ebu_base_type

    FROM user_month_asof ma
    JOIN user_first_trades ft ON ma.user_id = ft.user_id
)

SELECT 
    user_id,
    months,
    last_trade_date_asof,  -- 👈 shows what last trade is being seen per month
    ebu_base_type
FROM ebu_base
where user_id = 1000042515 
--where user_id =1000045423
ORDER BY user_id, months DESC;
