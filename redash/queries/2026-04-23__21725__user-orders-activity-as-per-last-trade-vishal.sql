-- Redash query export
-- id: 21725
-- name: USER orders , activity as per last trade vishal
-- created_at: 2026-03-31T14:05:42.974Z
-- updated_at: 2026-04-23T09:20:12.968Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT
    a.user_id,
    a.first_trade_date,
    a.last_trade_date,
    a.last_visited_date,
    a.cltv,

    -- FNO last trade date
    MAX(CASE 
        WHEN o.segment = 'D' 
        THEN CAST(o.good_till_days_date AS DATE) 
    END) AS fno_last_trade_dt,

    -- FNO orders
    COUNT(DISTINCT CASE 
        WHEN o.segment = 'D' 
        THEN o.exch_order_no 
    END) AS fno_orders,

    -- Equity last trade date (excluding MTF)
    MAX(CASE 
        WHEN o.segment = 'E' 
             AND o.product_name <> 'MTF'
        THEN CAST(o.good_till_days_date AS DATE) 
    END) AS equity_last_trade_dt,

    -- Equity orders
    COUNT(DISTINCT CASE 
        WHEN o.segment = 'E' 
             AND ( o.product_name is null or o.product_name <> 'MTF')
        THEN o.exch_order_no 
    END) AS equity_orders,

    -- MTF last trade date
    MAX(CASE    
        WHEN o.product_name = 'MTF' 
        THEN CAST(o.good_till_days_date AS DATE) 
    END) AS mtf_last_trade_dt,

    -- MTF orders
    COUNT(DISTINCT CASE    
        WHEN o.product_name = 'MTF' 
        THEN o.exch_order_no 
    END) AS mtf_orders,
    
    
    CASE
        WHEN MAX(o.good_till_days_date) = MAX(CASE 
                WHEN o.segment = 'D' 
                THEN o.good_till_days_date 
             END)
            THEN 'FNO'
        WHEN MAX(o.good_till_days_date) = MAX(CASE 
                WHEN o.product_name = 'MTF' 
                THEN o.good_till_days_date 
             END)
            THEN 'MTF'
        WHEN MAX(o.good_till_days_date) = MAX(CASE 
                WHEN o.segment = 'E' 
                and ( o.product_name is null or o.product_name <> 'MTF')
                THEN o.good_till_days_date 
             END)
            THEN 'Equity'
        ELSE 'no_trade'
    END AS latest_product_flag

FROM analytics_team.ever_traded_users_behavoiour4 a

LEFT JOIN eq_summary.order_summary o
    ON a.user_id = o.client_id
    AND o.traded_qty > 0
    AND o.good_till_days_date IS NOT NULL

GROUP BY
    a.user_id,
    a.first_trade_date,
    a.last_trade_date,
    a.cltv,
    a.last_visited_date
