-- Redash query export
-- id: 22959
-- name: New Query
-- created_at: 2026-06-10T04:53:25.255Z
-- updated_at: 2026-06-10T05:00:01.358Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT
a.user_id,
readiness_date::date,
MIN(b.order_date) AS first_trade
FROM mf_paytmmoney.ir_users a
LEFT JOIN analytics_team.user_wise_orders_daily_v2 b
ON a.user_id = b.user_id
AND b.total_orders > 0
WHERE a.readiness_date >= CURRENT_DATE - 2
AND financial_product = 'EQUITY'
AND sub_product = 'CASH'
AND readiness_date IS NOT NULL
GROUP BY 1, 2
