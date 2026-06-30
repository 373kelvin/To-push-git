-- Redash query export
-- id: 21696
-- name: New Query
-- created_at: 2026-03-30T07:42:04.538Z
-- updated_at: 2026-03-30T07:42:04.538Z
-- tags: (none)
-- categories: funnel, mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT
    a.user_id,
    a.first_trade_date,
    a.last_trade_date,
    a.last_visited_date,
    a.eq_orders,
    a.fo_orders,
    a.mtf_orders_90d,
    a.mtf_orders_after_90d,
    a.cltv,
    a.user_type,
    a.stage,
    a.ledger,
    a.last_funds_added_amt,
    a.first_mf_transacted,
    a.last_mf_transacted,
    a.mf_aum,
    a.mf_txncted,
    a.active_sip,
    b.product_flag
FROM analytics_team.ever_traded_users_behavoiour4 a
LEFT JOIN (
    SELECT
        o.client_id,
        CASE
            WHEN o.segment = 'D'                                        THEN 'FNO'
            WHEN o.segment = 'E' AND o.product IN ('I','B','V')         THEN 'Intraday'
            WHEN o.segment = 'E' AND o.product NOT IN ('I','B','V','F') THEN 'Delivery'
            WHEN o.product_name = 'MTF'                                 THEN 'MTF'
        END AS product_flag,
        ROW_NUMBER() OVER (PARTITION BY o.client_id ORDER BY o.good_till_days_date DESC) AS rn
    FROM eq_summary.order_summary o
    INNER JOIN analytics_team.ever_traded_users_behavoiour4 u
        ON o.client_id = u.user_id
        AND CAST(o.good_till_days_date AS DATE) = u.last_trade_date
    WHERE o.traded_qty > 0
      AND o.good_till_days_date IS NOT NULL
) b ON b.client_id = a.user_id AND b.rn = 1

limit 1000
