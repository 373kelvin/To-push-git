-- Redash query export
-- id: 23380
-- name: failure ir never traded query
-- created_at: 2026-06-25T06:01:16.704Z
-- updated_at: 2026-06-25T07:19:39.694Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH base AS (
SELECT DISTINCT
user_id::varchar AS pml_user_id,
MIN(readiness_date::date) AS readiness_date
FROM mf_paytmmoney.ir_users
WHERE financial_product = 'EQUITY'
AND sub_product = 'CASH'
and readiness_date is not null 
GROUP BY 1
),

trade_dates AS (
SELECT user_id,
MIN(order_date) AS first_trade,
MAX(order_date) AS last_trade
FROM analytics_team.user_wise_orders_daily_v2
GROUP BY 1
)

SELECT
b.pml_user_id AS user_id,
b.readiness_date,
COUNT(CASE WHEN os.traded_qty > 0 THEN 1 END) AS success_orders,
COUNT(CASE WHEN os.traded_qty < 1  THEN 1 END) AS failure_orders,

CASE WHEN COUNT(CASE WHEN os.traded_qty > 0 THEN 1 END) > 0 THEN 1 ELSE 0
END AS mtu_flag,

td.first_trade,
td.last_trade,

MAX(CASE WHEN os.traded_qty < 1 THEN os.good_till_days_date::date END) AS last_failed_order_date,
MAX(CASE WHEN os.traded_qty < 1 THEN os.symbol END) AS symbol_name_last_failed
FROM base b

LEFT JOIN eq_summary.order_summary os
ON os.client_id::varchar = b.pml_user_id

LEFT JOIN trade_dates td 
ON b.pml_user_id = td.user_id::varchar

GROUP BY b.pml_user_id, b.readiness_date, td.first_trade, td.last_trade
HAVING SUM(CASE WHEN os.traded_qty > 0 THEN 1 ELSE 0 END) = 0
ORDER BY b.pml_user_id
limit 100
