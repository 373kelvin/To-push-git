-- Redash query export
-- id: 21305
-- name: 2.0 ebu_base v4 final cld , gg result with last trade of ( MW)till 2020
-- created_at: 2026-03-04T12:31:09.519Z
-- updated_at: 2026-04-08T10:24:50.055Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
create or replace   view analytics_team.ebu_base_mom_v4 as

WITH

user_monthly_trades AS (
    SELECT
        client_id                                                AS user_id,
        DATE_TRUNC('month', exch_order_time::DATE)::DATE         AS trade_month,
        MAX(exch_order_time::DATE)                               AS last_trade_in_month
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
     -- AND exch_order_time::DATE >= '2023-01-01'  -- ⚙️ change lookback if needed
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


    SELECT '2020-01-01'::DATE AS target_month UNION ALL
    SELECT '2020-02-01'::DATE UNION ALL
    SELECT '2020-03-01'::DATE UNION ALL
    SELECT '2020-04-01'::DATE UNION ALL
    SELECT '2020-05-01'::DATE UNION ALL
    SELECT '2020-06-01'::DATE UNION ALL
    SELECT '2020-07-01'::DATE UNION ALL
    SELECT '2020-08-01'::DATE UNION ALL
    SELECT '2020-09-01'::DATE UNION ALL
    SELECT '2020-10-01'::DATE UNION ALL
    SELECT '2020-11-01'::DATE UNION ALL
    SELECT '2020-12-01'::DATE UNION ALL
    
    SELECT '2021-01-01'::DATE UNION ALL
    SELECT '2021-02-01'::DATE UNION ALL
    SELECT '2021-03-01'::DATE UNION ALL
    SELECT '2021-04-01'::DATE UNION ALL
    SELECT '2021-05-01'::DATE UNION ALL
    SELECT '2021-06-01'::DATE UNION ALL
    SELECT '2021-07-01'::DATE UNION ALL
    SELECT '2021-08-01'::DATE UNION ALL
    SELECT '2021-09-01'::DATE UNION ALL
    SELECT '2021-10-01'::DATE UNION ALL
    SELECT '2021-11-01'::DATE UNION ALL
    SELECT '2021-12-01'::DATE UNION ALL
    
    SELECT '2022-01-01'::DATE UNION ALL
    SELECT '2022-02-01'::DATE UNION ALL
    SELECT '2022-03-01'::DATE UNION ALL
    SELECT '2022-04-01'::DATE UNION ALL
    SELECT '2022-05-01'::DATE UNION ALL
    SELECT '2022-06-01'::DATE UNION ALL
    SELECT '2022-07-01'::DATE UNION ALL
    SELECT '2022-08-01'::DATE UNION ALL
    SELECT '2022-09-01'::DATE UNION ALL
    SELECT '2022-10-01'::DATE UNION ALL
    SELECT '2022-11-01'::DATE UNION ALL
    SELECT '2022-12-01'::DATE UNION ALL
    
    SELECT '2023-01-01'::DATE UNION ALL
    SELECT '2023-02-01'::DATE UNION ALL
    SELECT '2023-03-01'::DATE UNION ALL
    SELECT '2023-04-01'::DATE UNION ALL
    SELECT '2023-05-01'::DATE UNION ALL
    SELECT '2023-06-01'::DATE UNION ALL
    SELECT '2023-07-01'::DATE UNION ALL
    SELECT '2023-08-01'::DATE UNION ALL
    SELECT '2023-09-01'::DATE UNION ALL
    SELECT '2023-10-01'::DATE UNION ALL
    SELECT '2023-11-01'::DATE UNION ALL
    SELECT '2023-12-01'::DATE UNION ALL
    
    SELECT '2024-01-01'::DATE UNION ALL
    SELECT '2024-02-01'::DATE UNION ALL
    SELECT '2024-03-01'::DATE UNION ALL
    
    SELECT '2024-04-01'::DATE UNION ALL
    SELECT '2024-05-01'::DATE UNION ALL
    SELECT '2024-06-01'::DATE UNION ALL
    SELECT '2024-07-01'::DATE UNION ALL
    SELECT '2024-08-01'::DATE UNION ALL
    SELECT '2024-09-01'::DATE UNION ALL
    SELECT '2024-10-01'::DATE UNION ALL
    SELECT '2024-11-01'::DATE UNION ALL
    SELECT '2024-12-01'::DATE UNION ALL
    
    SELECT '2025-01-01'::DATE UNION ALL
    SELECT '2025-02-01'::DATE UNION ALL
    SELECT '2025-03-01'::DATE UNION ALL
    SELECT '2025-04-01'::DATE UNION ALL
    SELECT '2025-05-01'::DATE UNION ALL
    SELECT '2025-06-01'::DATE UNION ALL
    SELECT '2025-07-01'::DATE UNION ALL
    SELECT '2025-08-01'::DATE UNION ALL
    SELECT '2025-09-01'::DATE UNION ALL
    SELECT '2025-10-01'::DATE UNION ALL
    SELECT '2025-11-01'::DATE UNION ALL
    SELECT '2025-12-01'::DATE UNION ALL
    
    SELECT '2026-01-01'::DATE UNION ALL
    SELECT '2026-02-01'::DATE UNION ALL
    SELECT '2026-03-01'::DATE UNION ALL
    SELECT '2026-04-01'::DATE  -- ⚙️ add new month here each month
),

-- ✅ Full user x month spine with trade data where it exists
-- This ensures every month has a row so window can carry forward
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
    -- ⚙️ remove for full population run
   -- WHERE ft.user_id = 1000042515
),

-- ✅ Window now runs over full spine — carries last trade forward across gaps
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

        END AS ebu_base_type

    FROM user_month_running_last rl
    JOIN first_trades ft ON rl.user_id = ft.user_id
)

SELECT
    months,
    user_id,
    last_trade_date_asof,
    ebu_base_type
FROM classified
WHERE ebu_base_type IS NOT NULL
--and user_id = 1000042515
--and user_id = 26951024
--ORDER BY user_id, months DESC;
