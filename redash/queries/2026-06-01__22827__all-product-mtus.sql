-- Redash query export
-- id: 22827
-- name: ALL Product MTU's
-- created_at: 2026-06-01T05:14:17.980Z
-- updated_at: 2026-06-01T05:15:19.849Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- Monthly Transacting Users (MTU) by product

SELECT
    DATE_TRUNC('month', order_date)::date  AS order_month,

    COUNT(DISTINCT CASE WHEN total_orders > 0 THEN user_id END) AS all_product_mtu,

    COUNT(DISTINCT CASE WHEN eq_orders > 0 THEN user_id END) AS eq_mtu,

    COUNT(DISTINCT CASE WHEN fo_orders > 0 THEN user_id END) AS fo_mtu,

    COUNT(DISTINCT CASE WHEN int_orders > 0 THEN user_id END) AS int_mtu,

    COUNT(DISTINCT CASE WHEN mtf_orders > 0 THEN user_id END) AS mtf_mtu,

    COUNT(DISTINCT CASE WHEN mtf_etf_orders > 0 THEN user_id END) AS mtf_etf_mtu,

    COUNT(DISTINCT CASE WHEN t5_orders > 0 THEN user_id END) AS t5_mtu

FROM analytics_team.user_wise_orders_daily_v2
GROUP BY 1
ORDER BY 1 desc;
