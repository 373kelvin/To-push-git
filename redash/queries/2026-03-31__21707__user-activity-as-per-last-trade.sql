-- Redash query export
-- id: 21707
-- name: USER activity as per last trade
-- created_at: 2026-03-31T04:06:49.616Z
-- updated_at: 2026-03-31T14:12:14.934Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT
    a.user_id,
    a.first_trade_date,
    a.last_trade_date,
    a.cltv,

    -- FNO
    MAX(CASE 
        WHEN o.segment = 'D' 
        THEN CAST(o.good_till_days_date AS DATE) 
    END) AS fno_last_trade_dt,

    -- Equity (Intraday + Delivery, excluding MTF)
    MAX(CASE 
        WHEN o.segment = 'E' 
             AND o.product_name <> 'MTF'
        THEN CAST(o.good_till_days_date AS DATE) 
    END) AS equity_last_trade_dt,

    -- MTF separate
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
    a.last_trade_date,
    a.cltv
