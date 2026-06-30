-- Redash query export
-- id: 21706
-- name: New Query
-- created_at: 2026-03-30T20:14:12.519Z
-- updated_at: 2026-03-30T20:17:32.562Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT
    a.user_id,
    a.first_trade_date,
    a.last_trade_date,

    -- FNO
    MAX(CASE 
        WHEN o.segment = 'D' 
        THEN CAST(o.good_till_days_date AS DATE) 
    END) AS fno_last_trade_dt,

    -- Intraday
    MAX(CASE 
        WHEN o.segment = 'E' AND o.product IN ('I','B','V') 
        THEN CAST(o.good_till_days_date AS DATE) 
    END) AS intraday_last_trade_dt,

    -- Delivery
    MAX(CASE 
        WHEN o.segment = 'E' AND o.product NOT IN ('I','B','V','F') 
        THEN CAST(o.good_till_days_date AS DATE) 
    END) AS delivery_last_trade_dt,

    -- MTF
    MAX(CASE 
        WHEN o.product_name = 'MTF' 
        THEN CAST(o.good_till_days_date AS DATE) 
    END) AS mtf_last_trade_dt

FROM analytics_team.ever_traded_users_behavoiour4 a

LEFT JOIN eq_summary.order_summary o
    ON a.user_id = o.client_id
    AND o.traded_qty > 0
    AND o.good_till_days_date IS NOT NULL

GROUP BY
    a.user_id,
    a.first_trade_date,
    a.last_trade_date
