-- Redash query export
-- id: 23125
-- name: ebu_base_mom_v5
-- created_at: 2026-06-15T11:00:21.880Z
-- updated_at: 2026-06-17T10:10:41.483Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--CREATE OR REPLACE  VIEW analytics_team.ebu_base_mom_v5 AS

drop table analytics_team.ebu_base_mom_v5_table ;
create tableanalytics_team.ebu_base_mom_v5_table as 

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
),

aum_last_day AS (
    SELECT
        user_id,
        DATE_TRUNC('month', updated_at::date)::date AS aum_month,
        MAX(updated_at::date) AS last_date_in_month
    FROM analytics_team.rms_client_security_limit_history
    GROUP BY 1, 2
),
aum_monthly AS (
    SELECT
        h.user_id,
        l.aum_month,
       h.total_aum
       -- h.total_invested,
       -- h.pnl
    FROM aum_last_day l
    JOIN analytics_team.rms_client_security_limit_history h
      ON h.user_id = l.user_id
     AND h.updated_at::date = l.last_date_in_month
)

SELECT
c.months,
c.user_id,
c.last_trade_date_asof,
c.ebu_base_type,
c.new_ebu_base,

a.total_aum
--a.total_invested,a.pnl
FROM classified c
LEFT JOIN aum_monthly a
ON a.user_id = c.user_id
AND a.aum_month = TO_DATE(c.months, 'yyyy-mm')
WHERE c.ebu_base_type IS NOT NULL
