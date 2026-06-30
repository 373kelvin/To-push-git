-- Redash query export
-- id: 21700
-- name: AOP final data with ftd added
-- created_at: 2026-03-30T10:16:11.586Z
-- updated_at: 2026-03-31T16:32:01.204Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--create or replace view analytics_team.vw_finance_aop_achieved_25_27 as 

create or replace view analytics_team.vw_finance_aop_achieved as 


(
WITH

-- Step 1: Current trading day rank
current_trade_day AS (
    SELECT MAX(rnk) AS current_trade_day
    FROM analytics_team.prt_trading_days_rnk
    WHERE mnth    = TO_CHAR(CURRENT_DATE, 'yyyy-mm')
    AND trade_dt <= CURRENT_DATE
),

-- Step 2: CMTD cutoff date per month
cmtd_cutoff AS (
    SELECT 
       t.mnth,
       t.trade_dt AS cmtd_till_date
    FROM analytics_team.prt_trading_days_rnk t
    INNER JOIN current_trade_day cr
        ON t.rnk = cr.current_trade_day
    WHERE t.mnth BETWEEN '2025-03' AND '2027-03'
),

ftd_cutoff AS (
    SELECT 
       t.mnth,
       t.trade_dt AS ftd_till_date
    FROM analytics_team.prt_trading_days_rnk t
    INNER JOIN current_trade_day cr
        ON t.rnk = cr.current_trade_day - 1  -- ← only change
    WHERE t.mnth BETWEEN '2025-03' AND '2027-03'
),

-- Step 3: Trading days per month
trading_days AS (
    SELECT
        mnth AS month,
        MAX(rnk) AS trading_days,
        (SELECT current_trade_day FROM current_trade_day) AS current_trade_day
    FROM analytics_team.prt_trading_days_rnk
    WHERE mnth BETWEEN '2025-03' AND '2027-03'
    GROUP BY 1
),

-- Step 4: New Traded pre-aggregated
new_traded_base AS (
    SELECT
        a.user_id,
        b.channel,
        MIN(DATE(order_date)) AS first_trade_dt
    FROM analytics_team.user_wise_orders_daily_v2 a
    JOIN analytics_team.user_level_channel_new_attribution b
        ON a.user_id = b.user_id
    GROUP BY 1, 2
    HAVING MIN(DATE(order_date)) >= '2025-03-01'  
       AND MIN(DATE(order_date)) <  '2027-04-01'
),

-- Step 5: Base Achieved Metrics
achieved AS (

    -- IR
    SELECT
        b.channel,
        'IR' AS metric,
        DATE_TRUNC('month', DATE(readiness_date)) AS month,
        NULL AS aop,
        COUNT(DISTINCT a.user_id) AS achieved_number,
        COUNT(DISTINCT CASE
            WHEN DATE_PART('day', DATE(readiness_date)) <= DATE_PART('day', CURRENT_DATE)
            THEN a.user_id END) AS cmtd,
        COUNT(DISTINCT CASE
            WHEN DATE_PART('day', DATE(readiness_date)) <= DATE_PART('day', CURRENT_DATE - 1)
            THEN a.user_id END) AS ftd
    FROM mf_paytmmoney.ir_users a
    JOIN analytics_team.user_level_channel_new_attribution b
        ON a.user_id = b.user_id
    WHERE financial_product = 'EQUITY'
      AND sub_product       = 'CASH'
      AND DATE(readiness_date) >= '2025-03-01'
      AND DATE(readiness_date) <  '2027-04-01'
    GROUP BY 1, 2, 3

    UNION ALL

    -- MTU
    SELECT
        b.channel,
        'MTU' AS metric,
        DATE_TRUNC('month', DATE(order_date)) AS month,
        NULL AS aop,
        COUNT(DISTINCT a.user_id) AS achieved_number,
        COUNT(DISTINCT CASE
            WHEN DATE(order_date) <= c.cmtd_till_date
            THEN a.user_id END) AS cmtd,
        COUNT(DISTINCT CASE
            WHEN DATE(order_date) <= f.ftd_till_date
            THEN a.user_id END) AS ftd
    FROM analytics_team.user_wise_orders_daily_v2 a
    JOIN analytics_team.user_level_channel_new_attribution b
    ON a.user_id = b.user_id
    LEFT JOIN cmtd_cutoff c
        ON TO_CHAR(DATE_TRUNC('month', DATE(order_date)), 'yyyy-mm') = c.mnth
    LEFT JOIN ftd_cutoff f
        ON TO_CHAR(DATE_TRUNC('month', DATE(order_date)), 'yyyy-mm') = f.mnth

    WHERE DATE(order_date) >= '2025-03-01'
      AND DATE(order_date) <  '2027-04-01'
    GROUP BY 1, 2, 3

    UNION ALL

    -- Orders
    SELECT
        b.channel,
        'Orders' AS metric,
        DATE_TRUNC('month', DATE(order_date)) AS month,
        NULL AS aop,
        SUM(total_orders) AS achieved_number,
        SUM(CASE
            WHEN DATE(order_date) <= c.cmtd_till_date
            THEN total_orders ELSE 0 END) AS cmtd,
        SUM(CASE
            WHEN DATE(order_date) <= f.ftd_till_date
            THEN total_orders ELSE 0 END) AS ftd
    FROM analytics_team.user_wise_orders_daily_v2 a
    JOIN analytics_team.user_level_channel_new_attribution b
    ON a.user_id = b.user_id
    LEFT JOIN cmtd_cutoff c
        ON TO_CHAR(DATE_TRUNC('month', DATE(order_date)), 'yyyy-mm') = c.mnth
    LEFT JOIN ftd_cutoff f
        ON TO_CHAR(DATE_TRUNC('month', DATE(order_date)), 'yyyy-mm') = f.mnth
    WHERE DATE(order_date) >= '2025-03-01'
      AND DATE(order_date) <  '2027-04-01'
    GROUP BY 1, 2, 3

    UNION ALL

    -- Brokerage
    SELECT
        b.channel,
        'Brokerage' AS metric,
        DATE_TRUNC('month', DATE(order_date)) AS month,
        NULL AS aop,
        SUM(total_brokerage) AS achieved_number,
        SUM(CASE
            WHEN DATE(order_date) <= c.cmtd_till_date
            THEN total_brokerage ELSE 0 END) AS cmtd,
        SUM(CASE
            WHEN DATE(order_date) <= f.ftd_till_date
            THEN total_brokerage ELSE 0 END) AS ftd
    FROM analytics_team.user_wise_brokerage_daily_v2 a
    JOIN analytics_team.user_level_channel_new_attribution b
        ON a.user_id = b.user_id
    LEFT JOIN cmtd_cutoff c
        ON TO_CHAR(DATE_TRUNC('month', DATE(order_date)), 'yyyy-mm') = c.mnth
    LEFT JOIN ftd_cutoff f
    ON TO_CHAR(DATE_TRUNC('month', DATE(order_date)), 'yyyy-mm') = f.mnth
    WHERE DATE(order_date) >= '2025-03-01'
      AND DATE(order_date) <  '2027-04-01'
    GROUP BY 1, 2, 3

    UNION ALL

    -- New Traded
    SELECT
        a.channel,
        'New Traded' AS metric,
        DATE_TRUNC('month', first_trade_dt) AS month,
        NULL AS aop,
        COUNT(DISTINCT user_id) AS achieved_number,
        COUNT(DISTINCT CASE
            WHEN first_trade_dt <= c.cmtd_till_date
            THEN user_id END) AS cmtd,
        COUNT(DISTINCT CASE
        WHEN first_trade_dt <= f.ftd_till_date
        THEN user_id END) AS ftd
    FROM new_traded_base a
    LEFT JOIN cmtd_cutoff c
        ON TO_CHAR(DATE_TRUNC('month', first_trade_dt), 'yyyy-mm') = c.mnth
    LEFT JOIN ftd_cutoff f
        ON TO_CHAR(DATE_TRUNC('month', first_trade_dt), 'yyyy-mm') = f.mnth
    GROUP BY 1, 2, 3
),


ratio_metrics AS (
    SELECT 
        a.channel, 
        a.month,
        SUM(CASE WHEN a.metric = 'Orders'    THEN a.aop END) AS orders_aop,
        SUM(CASE WHEN a.metric = 'MTU'       THEN a.aop END) AS mtu_aop,
        SUM(CASE WHEN a.metric = 'Brokerage' THEN a.aop END) AS brokerage_aop,

        SUM(CASE WHEN b.metric = 'Orders'    THEN b.achieved_number END) AS orders,
        SUM(CASE WHEN b.metric = 'MTU'       THEN b.achieved_number END) AS mtu,
        SUM(CASE WHEN b.metric = 'Brokerage' THEN b.achieved_number END) AS brokerage,

        SUM(CASE WHEN b.metric = 'Orders'    THEN b.cmtd END) AS orders_cmtd,
        SUM(CASE WHEN b.metric = 'MTU'       THEN b.cmtd END) AS mtu_cmtd,
        SUM(CASE WHEN b.metric = 'Brokerage' THEN b.cmtd END) AS brokerage_cmtd,
        
        SUM(CASE WHEN b.metric = 'Orders'    THEN b.ftd END) AS orders_ftd,
        SUM(CASE WHEN b.metric = 'MTU'       THEN b.ftd END) AS mtu_ftd,
        SUM(CASE WHEN b.metric = 'Brokerage' THEN b.ftd END) AS brokerage_ftd

    FROM analytics_team.prt_temp_final_aop_2025_2027_v2 a
    LEFT JOIN achieved b
        ON  a.channel = b.channel
        AND a.metric  = b.metric
        AND DATE_TRUNC('month', a.month) = b.month
    WHERE a.metric IN ('Orders', 'MTU', 'Brokerage')
    GROUP BY 1, 2
),


derived_metrics AS (
SELECT channel, 'AOPU' AS metric, month,
NULLIF(orders_aop, 0)::FLOAT / NULLIF(mtu_aop, 0) AS aop,
NULLIF(orders, 0)::FLOAT / NULLIF(mtu, 0) AS achieved_number,
NULLIF(orders_cmtd, 0)::FLOAT / NULLIF(mtu_cmtd, 0) AS cmtd,
NULLIF(orders_ftd, 0)::FLOAT / NULLIF(mtu_ftd, 0) AS ftd
FROM ratio_metrics

UNION ALL

SELECT channel, 'ABPO' AS metric, month,
NULLIF(brokerage_aop, 0)::FLOAT / NULLIF(orders_aop, 0) AS aop,
NULLIF(brokerage, 0)::FLOAT / NULLIF(orders, 0) AS achieved_number,
NULLIF(brokerage_cmtd, 0)::FLOAT / NULLIF(orders_cmtd, 0) AS cmtd,
NULLIF(brokerage_ftd, 0)::FLOAT / NULLIF(orders_ftd, 0) AS ftd
FROM ratio_metrics

UNION ALL

SELECT channel, 'ARPU' AS metric, month,
NULLIF(brokerage_aop, 0)::FLOAT / NULLIF(mtu_aop, 0) AS aop,
NULLIF(brokerage, 0)::FLOAT / NULLIF(mtu, 0) AS achieved_number,
NULLIF(brokerage_cmtd, 0)::FLOAT / NULLIF(mtu_cmtd, 0) AS cmtd,
NULLIF(brokerage_ftd, 0)::FLOAT / NULLIF(mtu_ftd, 0) AS ftd
FROM ratio_metrics
),


achieved_final AS (
SELECT channel,metric, month,
CAST(aop AS FLOAT) AS aop,
CAST(achieved_number AS FLOAT) AS achieved_number,
CAST(cmtd AS FLOAT) AS cmtd,
CAST(ftd AS FLOAT) AS ftd
FROM achieved

UNION ALL

SELECT * FROM derived_metrics
)


SELECT a.channel ,a.metric, a.month::date, a.aop,
b.achieved_number AS achieved,
t.trading_days,
t.current_trade_day,
b.cmtd,
b.ftd

FROM analytics_team.prt_temp_final_aop_2025_2027_v2 a
LEFT JOIN achieved_final b
ON  a.channel = b.channel
AND a.metric  = b.metric
AND DATE_TRUNC('month', a.month) = b.month
LEFT JOIN trading_days t
ON TO_CHAR(DATE_TRUNC('month', a.month), 'yyyy-mm') = t.month

UNION ALL

-- Derived metrics (AOPU, ABPO, ARPU) — only where AOP exists
SELECT
b.channel,
b.metric, b.month::date,
b.aop,
b.achieved_number AS achieved,
t.trading_days,
t.current_trade_day,
b.cmtd,
b.ftd 
FROM achieved_final b
LEFT JOIN trading_days t
ON TO_CHAR(DATE_TRUNC('month', b.month), 'yyyy-mm') = t.month
WHERE b.metric IN ('AOPU', 'ABPO', 'ARPU')
AND   b.aop IS NOT NULL

ORDER BY 1, 2, 3
)
