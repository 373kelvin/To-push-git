-- Redash query export
-- id: 22081
-- name: Post-Pledge Trades MTF, EQ, FO  Order, Brok
-- created_at: 2026-04-20T15:16:12.032Z
-- updated_at: 2026-04-21T07:19:24.555Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH pledge_users AS (
SELECT client_id AS user_id,
MIN(created_time) AS pledge_date
FROM eq_fo_margin_pledge.pledge_request
WHERE internal_status = 7
GROUP BY 1
),

post_pledge_trades AS (
SELECT o.client_id AS user_id, o.segment,o.product,o.product_name,o.good_till_days_date, o.exch_order_no
FROM eq_summary.order_summary o
JOIN pledge_users p
ON o.client_id = p.user_id
WHERE o.good_till_days_date > p.pledge_date
and traded_qty>0
)

SELECT CASE
WHEN t.segment = 'E' AND t.product_name = 'MTF' THEN 'MTF'
WHEN t.segment = 'E' AND t.product NOT IN ('F') THEN 'EQ'
WHEN t.segment = 'D' THEN 'FNO'
ELSE 'OTHER'
END AS product,

COUNT(Distinct t.exch_order_no) AS total_orders,

SUM(CASE WHEN t.segment = 'E' THEN eq.brokerage
WHEN t.segment = 'D' THEN fno.brokerage
ELSE 0
END) AS total_brokerage,

COUNT(DISTINCT t.user_id) AS users_traded

FROM post_pledge_trades t

LEFT JOIN dbo.vw_cls_trade eq
ON t.exch_order_no = eq.exchange_order_no
AND t.segment = 'E'

LEFT JOIN dbo.vw_cls_trade_fno fno
ON t.exch_order_no = fno.exchange_order_no
AND t.segment = 'D'

GROUP BY 1
ORDER BY 1;
