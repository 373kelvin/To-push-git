-- Redash query export
-- id: 21448
-- name: web monthly Brokerage & users
-- created_at: 2026-03-17T11:01:11.582Z
-- updated_at: 2026-03-17T11:59:18.295Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT
TO_CHAR(DATE_TRUNC('month', date(a.good_till_days_date)), 'FMMonth -YY') AS month,

SUM(COALESCE(b.brokerage,0) + COALESCE(c.brokerage,0)) AS total_brokerage,

SUM(CASE WHEN a.segment = 'D' THEN COALESCE(c.brokerage,0) 
    END) AS fno_brokerage,

SUM(CASE  WHEN a.segment = 'E' AND a.product IN ('I','B','V')  THEN COALESCE(b.brokerage,0)
    END) AS intraday_brokerage,

SUM(CASE WHEN a.segment = 'E' AND a.product NOT IN ('I','B','V') THEN COALESCE(b.brokerage,0)
    END) AS delivery_brokerage,
    
    
--COUNT(DISTINCT DATE_TRUNC('day', date(a.good_till_days_date))) AS trading_days,
    
COUNT(DISTINCT a.client_id) AS total_users,

COUNT(DISTINCT CASE WHEN a.segment = 'D' THEN a.client_id END) AS fno_users,

COUNT(DISTINCT CASE WHEN a.segment = 'E' AND a.product IN ('I','B','V') THEN a.client_id END) AS intraday_users,

COUNT(DISTINCT CASE WHEN a.segment = 'E' AND a.product NOT IN ('I','B','V') THEN a.client_id END) AS delivery_users

FROM eq_summary.order_summary a

LEFT JOIN dbo.vw_cls_trade b
ON a.exch_order_no = b.exchange_order_no

LEFT JOIN dbo.vw_cls_trade_fno c
ON a.exch_order_no = c.exchange_order_no

WHERE date(a.good_till_days_date) >= '2022-03-01'
AND a.traded_qty > 0
AND lower(a.platform_name) LIKE '%web%'

GROUP BY DATE_TRUNC('month', date(a.good_till_days_date))

ORDER BY DATE_TRUNC('month', date(a.good_till_days_date)) DESC;
