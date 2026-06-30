-- Redash query export
-- id: 21446
-- name: web monthly orders & users 1.2v
-- created_at: 2026-03-17T10:14:38.126Z
-- updated_at: 2026-03-17T10:23:40.945Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT
    TO_CHAR(DATE_TRUNC('month', date(good_till_days_date)), 'FMMonth -YY') AS month,

    -- Orders
    COUNT(DISTINCT order_no) AS total_orders,

    COUNT(DISTINCT order_no) / COUNT(DISTINCT DATE_TRUNC('day', date(good_till_days_date))) AS avg_daily,

    COUNT(DISTINCT CASE WHEN segment = 'D' THEN order_no END) AS fno_orders,

    COUNT(DISTINCT CASE WHEN segment = 'D' THEN order_no END)/ COUNT(DISTINCT DATE_TRUNC('day', date(good_till_days_date))) AS fo_avg_daily,

    COUNT(DISTINCT CASE WHEN segment = 'D' AND product IN ('I','B','V') THEN order_no END) AS fo_intraday_orders,

    COUNT(DISTINCT CASE WHEN segment = 'D' AND product IN ('I','B','V') THEN order_no END)/ COUNT(DISTINCT DATE_TRUNC('day', date(good_till_days_date))) AS fo_intraday_avg_daily,

    COUNT(DISTINCT CASE WHEN segment = 'E' AND product IN ('I','B','V') THEN order_no END) AS intraday_orders,

    COUNT(DISTINCT CASE WHEN segment = 'E' AND product IN ('I','B','V') THEN order_no END) / COUNT(DISTINCT DATE_TRUNC('day', date(good_till_days_date))) AS intraday_avg_daily,

    COUNT(DISTINCT CASE WHEN segment = 'E' AND product NOT IN ('I','B','V') THEN order_no END) AS delivery_orders,

    COUNT(DISTINCT CASE WHEN segment = 'E' AND product NOT IN ('I','B','V') THEN order_no  END) / COUNT(DISTINCT DATE_TRUNC('day', date(good_till_days_date))) AS delivery_avg_daily,

    COUNT(DISTINCT DATE_TRUNC('day', date(good_till_days_date))) AS trading_days,

    -- Users
    COUNT(DISTINCT client_id) AS total_traded_users,

    COUNT(DISTINCT CASE WHEN segment = 'D' THEN client_id END) AS fno_users,

    COUNT(DISTINCT CASE WHEN segment = 'E' AND product IN ('I','B','V') THEN client_id END) AS intraday_users,

    COUNT(DISTINCT CASE WHEN segment = 'E' AND product NOT IN ('I','B','V') THEN client_id END) AS delivery_users

FROM eq_summary.order_summary

WHERE date(good_till_days_date) >= '2022-03-01'
AND traded_qty > 0
AND lower(platform_name) LIKE '%web%'

GROUP BY DATE_TRUNC('month', date(good_till_days_date))

ORDER BY DATE_TRUNC('month', date(good_till_days_date)) DESC;
