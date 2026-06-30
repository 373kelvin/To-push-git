-- Redash query export
-- id: 23064
-- name: EBU BASE v4 + new base
-- created_at: 2026-06-12T09:10:28.799Z
-- updated_at: 2026-06-12T10:09:13.172Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--CREATE OR REPLACE  VIEW analytics_team.ebu_base_mom_v4 AS

WITH

user_monthly_trades AS (
    SELECT
        client_id                                                AS user_id,
        DATE_TRUNC('month', exch_order_time::DATE)::DATE         AS trade_month,
        MAX(exch_order_time::DATE)                               AS last_trade_in_month
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
    GROUP BY 1, 2
),

first_trades AS (
    SELECT 
        user_id,
        DATE_TRUNC('month', MIN(first_trade_date::DATE))::DATE   AS first_trade_date
    FROM analytics_team.user_wise_onboarding
    WHERE first_trade_date IS NOT NULL
    GROUP BY 1
),

month_spine AS (
    SELECT DATEADD('month', ROW_NUMBER() OVER () - 1, '2020-01-01'::DATE) AS target_month
    FROM pg_catalog.pg_class
    LIMIT 100
),

-- ✅ Full user x month spine with trade data where it exists
user_spine AS (
    SELECT
        ft.user_id,
        ms.target_month                 AS trade_month,
        umt.last_trade_in_month
    FROM first_trades ft
    CROSS JOIN month_spine ms
    LEFT JOIN user_monthly_trades umt
           ON ft.user_id = umt.user_id
          AND umt.trade_month = ms.target_month
    WHERE ms.target_month >= ft.first_trade_date
      AND ms.target_month <= DATE_TRUNC('month', CURRENT_DATE)::DATE  -- ✅ caps at current month automatically
),

-- ✅ Window runs over full spine — carries last trade forward across gaps
user_month_running_last AS (
    SELECT
        user_id,
        trade_month,
        MAX(last_trade_in_month) OVER (
            PARTITION BY user_id
            ORDER BY trade_month
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        ) AS last_trade_date_asof
    FROM user_spine
),

classified AS (
    SELECT
        TO_CHAR(rl.trade_month, 'yyyy-mm')                       AS months,
        rl.user_id,
        rl.last_trade_date_asof,

        CASE
            -- M0: first trade month
            WHEN ft.first_trade_date = rl.trade_month
            THEN 'M0'

            -- M1-M6: within first 6 months
            WHEN ft.first_trade_date = ADD_MONTHS(rl.trade_month, -1) THEN 'M1'
            WHEN ft.first_trade_date = ADD_MONTHS(rl.trade_month, -2) THEN 'M2'
            WHEN ft.first_trade_date = ADD_MONTHS(rl.trade_month, -3) THEN 'M3'
            WHEN ft.first_trade_date = ADD_MONTHS(rl.trade_month, -4) THEN 'M4'
            WHEN ft.first_trade_date = ADD_MONTHS(rl.trade_month, -5) THEN 'M5'
            WHEN ft.first_trade_date = ADD_MONTHS(rl.trade_month, -6) THEN 'M6'

            -- DORMANT: last trade > 12 months ago or never traded before
            WHEN rl.last_trade_date_asof < ADD_MONTHS(rl.trade_month, -12)
                 OR rl.last_trade_date_asof IS NULL
            THEN 'dormant'

            -- REPEAT: last trade within prev month + not new user
            WHEN rl.last_trade_date_asof >= ADD_MONTHS(rl.trade_month, -1)
                 AND ft.first_trade_date < ADD_MONTHS(rl.trade_month, -6)
            THEN 'repeat'

            -- REACT: everything else
            ELSE 'react'

        END AS ebu_base_type,
        
         CASE
            -- M0: first trade month
            WHEN ft.first_trade_date = rl.trade_month
            THEN 'NEW'

           

            -- REPEAT: last trade within prev month + not new user
            WHEN rl.last_trade_date_asof >= ADD_MONTHS(rl.trade_month, -1)
                -- AND ft.first_trade_date < ADD_MONTHS(rl.trade_month, -6)
            THEN 'repeat'

            -- REACT: everything else
            ELSE 'react'

        END AS new_ebu_base

    FROM user_month_running_last rl
    JOIN first_trades ft ON rl.user_id = ft.user_id
)

SELECT
    months,
    user_id,
    last_trade_date_asof,
    ebu_base_type,
    new_ebu_base
    
FROM classified
WHERE ebu_base_type IS NOT NULL
