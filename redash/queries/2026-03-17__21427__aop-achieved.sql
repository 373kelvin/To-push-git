-- Redash query export
-- id: 21427
-- name: AOP achieved
-- created_at: 2026-03-16T11:41:12.499Z
-- updated_at: 2026-03-17T05:28:02.908Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH achieved AS (

-- IR
SELECT
    b.channel,
    'IR' AS metric,
    DATE_TRUNC('month', readiness_date) AS month,
    COUNT(DISTINCT a.user_id) AS achieved_number
FROM mf_paytmmoney.ir_users a
LEFT JOIN analytics_team.user_level_channel_new_attribution b
ON a.user_id = b.user_id
WHERE financial_product = 'EQUITY'
AND sub_product = 'CASH'
GROUP BY 1,2,3

UNION ALL

-- MTU
SELECT
    b.channel,
    'MTU' AS metric,
    DATE_TRUNC('month', good_till_days_date) AS month,
    COUNT(DISTINCT client_id) AS achieved_number
FROM eq_summary.order_summary a
LEFT JOIN analytics_team.user_level_channel_new_attribution b
ON a.client_id = b.user_id
WHERE status = 'Traded'
AND traded_qty >= 1
GROUP BY 1,2,3

UNION ALL

-- Orders
SELECT
    b.channel,
    'Orders' AS metric,
    DATE_TRUNC('month', good_till_days_date) AS month,
    COUNT(DISTINCT exch_order_no) AS achieved_number
FROM eq_summary.order_summary a
LEFT JOIN analytics_team.user_level_channel_new_attribution b
ON a.client_id = b.user_id
WHERE status = 'Traded'
AND traded_qty >= 1
GROUP BY 1,2,3

UNION ALL

-- Brokerage
SELECT
    b.channel,
    'Brokerage' AS metric,
    DATE_TRUNC('month', order_date) AS month,
    SUM(brokerage) AS achieved_number
FROM analytics_team.user_wise_brokerage_daily a
LEFT JOIN analytics_team.user_level_channel_new_attribution b
ON a.user_id = b.user_id
GROUP BY 1,2,3

),

trading_days AS (

SELECT
DATE_TRUNC('month', order_date) AS month,
COUNT(DISTINCT order_date) AS trading_days
FROM analytics_team.user_wise_brokerage_daily
GROUP BY 1

)

SELECT
a.channel,
a.metric,
a.month,
a.aop,
b.achieved_number,
t.trading_days,



FROM analytics_team.pml_aop_fy_2026_27 a

LEFT JOIN achieved b
ON a.channel = b.channel
AND a.metric = b.metric
AND a.month = b.month

LEFT JOIN trading_days t
ON a.month = t.month

ORDER BY 1,2,3;
