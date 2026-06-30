-- Redash query export
-- id: 22268
-- name: New Query
-- created_at: 2026-05-07T04:26:10.852Z
-- updated_at: 2026-05-07T04:26:10.852Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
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
    END AS latest_product_flag,
    
    CASE 
    WHEN fno_orders > 0 AND cltv >= 100 THEN 'FNO_GT100' 
    WHEN fno_orders <= 0 AND mtf_orders > 0 AND cltv >= 100 THEN 'MTF_GT100' 
    WHEN fno_orders <= 0 AND mtf_orders <= 0 AND equity_orders > 0 AND cltv >= 100 THEN 'EQ_GT100'
    
    WHEN fno_orders > 0 AND cltv < 100 THEN 'FNO_LT100' 
    WHEN fno_orders <= 0 AND mtf_orders > 0 AND cltv < 100 THEN 'MTF_LT100' 
    WHEN fno_orders <= 0 AND mtf_orders <= 0 AND equity_orders > 0 AND cltv < 100 THEN 'EQ_LT100'
END AS cohort,

to_char(first_trade_date, 'yyyy-mm') as ftm,

CASE 
    WHEN first_trade_date IS NULL THEN NULL
    ELSE 'M' || DATEDIFF(month, first_trade_date, CURRENT_DATE)
END AS Tenure,

CASE 
    WHEN first_trade_date IS NULL THEN NULL

    WHEN DATEDIFF(month, first_trade_date, CURRENT_DATE) = 0 THEN 'M0'
    WHEN DATEDIFF(month, first_trade_date, CURRENT_DATE) = 1 THEN 'M1'
    WHEN DATEDIFF(month, first_trade_date, CURRENT_DATE) = 2 THEN 'M2'
    WHEN DATEDIFF(month, first_trade_date, CURRENT_DATE) = 3 THEN 'M3'

    WHEN DATEDIFF(month, first_trade_date, CURRENT_DATE) BETWEEN 4 AND 6 THEN 'M4-M6'
    WHEN DATEDIFF(month, first_trade_date, CURRENT_DATE) BETWEEN 7 AND 12 THEN 'M7-M12'
    WHEN DATEDIFF(month, first_trade_date, CURRENT_DATE) BETWEEN 13 AND 24 THEN 'M13-M24'

    ELSE 'M24+'
END AS Bucketization,

current_date::date - last_trade_date::date as LTD,
CASE 
    WHEN LTD <= 7 THEN '<=7 days'
    WHEN LTD BETWEEN 8 AND 15 THEN '7-15 days'
    WHEN LTD BETWEEN 16 AND 30 THEN '16-30 days'
    WHEN LTD BETWEEN 31 AND 60 THEN '30-60 days'
    WHEN LTD BETWEEN 61 AND 180 THEN '60-180 days'
    WHEN LTD BETWEEN 181 AND 360 THEN '180-360 days'
    WHEN LTD BETWEEN 361 AND 730 THEN '360-720 days'
    ELSE '>720 days'
END AS LTD_bucket,
current_date::date - last_visited_date::date as LVD,
CASE 
    WHEN LVD <= 7 THEN '<=7 days'
    WHEN LVD BETWEEN 8 AND 15 THEN '7-15 days'
    WHEN LVD BETWEEN 16 AND 30 THEN '16-30 days'
    WHEN LVD BETWEEN 31 AND 60 THEN '30-60 days'
    WHEN LVD BETWEEN 61 AND 180 THEN '60-180 days'
    WHEN LVD BETWEEN 181 AND 360 THEN '180-360 days'
    WHEN LVD BETWEEN 361 AND 730 THEN '360-720 days'
    ELSE '>720 days'
END AS LVD_bucket,
case when to_char(last_trade_date,'yyyy-mm') = to_char(current_date,'yyyy-mm') then 'MTU' else 'NON-MTU' end as mtu_nonmtu,
case when LTD > 730 then 'dormant' end as dormant
FROM analytics_team.ever_traded_users_behavoiour4 a

LEFT JOIN eq_summary.order_summary o
    ON a.user_id = o.client_id
    AND o.traded_qty > 0
    AND o.good_till_days_date IS NOT NULL
    -- where dormant is not null  -- only dormant users will come
    -- where dormant is null  -- dormant users will not come

GROUP BY
    a.user_id,
    a.first_trade_date,
    a.last_trade_date,
    a.cltv,
    a.last_visited_date
    limit 100
