-- Redash query export
-- id: 21426
-- name: New Query
-- created_at: 2026-03-16T11:40:38.906Z
-- updated_at: 2026-03-16T11:40:38.906Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH ir AS (

SELECT
    b.channel,
    DATE_TRUNC('month', a.readiness_date) AS month,
    COUNT(DISTINCT a.user_id) AS ir
FROM mf_paytmmoney.ir_users a
LEFT JOIN analytics_team.user_level_channel_new_attribution b
ON a.user_id = b.user_id
WHERE a.financial_product = 'EQUITY'
AND a.sub_product = 'CASH'
GROUP BY 1,2

),

orders_data AS (

SELECT
    b.channel,
    DATE_TRUNC('month', a.good_till_days_date) AS month,
    COUNT(DISTINCT a.client_id) AS mtu,
    COUNT(DISTINCT a.exch_order_no) AS orders
FROM eq_summary.order_summary a
LEFT JOIN analytics_team.user_level_channel_new_attribution b
ON a.client_id = b.user_id
WHERE a.status = 'Traded'
AND a.traded_qty >= 1
GROUP BY 1,2

),

brokerage_data AS (

SELECT
    b.channel,
    DATE_TRUNC('month', a.order_date) AS month,
    SUM(a.brokerage) AS brokerage,
    COUNT(DISTINCT a.order_date) AS trading_days
FROM analytics_team.user_wise_brokerage_daily a
LEFT JOIN analytics_team.user_level_channel_new_attribution b
ON a.user_id = b.user_id
GROUP BY 1,2

),

combined_metrics AS (

SELECT
    COALESCE(i.channel,o.channel,b.channel) AS channel,
    COALESCE(i.month,o.month,b.month) AS month,
    i.ir,
    o.mtu,
    o.orders,
    b.brokerage,
    b.trading_days
FROM ir i
FULL JOIN orders_data o
ON i.channel=o.channel AND i.month=o.month
FULL JOIN brokerage_data b
ON COALESCE(i.channel,o.channel)=b.channel
AND COALESCE(i.month,o.month)=b.month

),

metrics_unpivot AS (

SELECT channel, month, 'IR' AS metric, ir AS achieved_number, trading_days FROM combined_metrics
UNION ALL
SELECT channel, month, 'MTU', mtu, trading_days FROM combined_metrics
UNION ALL
SELECT channel, month, 'Orders', orders, trading_days FROM combined_metrics
UNION ALL
SELECT channel, month, 'Brokerage', brokerage, trading_days FROM combined_metrics

)

SELECT
a.channel,
a.metric,
a.month,
a.aop,
m.achieved_number,
m.trading_days,
(m.achieved_number / NULLIF(m.trading_days,0)) *
EXTRACT(day FROM LAST_DAY(a.month)) AS cmtd_as_per_current_trading_days

FROM analytics_team.pml_aop_fy_2026_27 a
LEFT JOIN metrics_unpivot m
ON a.channel=m.channel
AND a.metric=m.metric
AND a.month=m.month

ORDER BY 1,2,3;
