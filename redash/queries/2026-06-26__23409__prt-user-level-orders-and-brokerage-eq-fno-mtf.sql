-- Redash query export
-- id: 23409
-- name: PRT User level orders and brokerage ( EQ , FNO , MTF )
-- created_at: 2026-06-26T11:16:08.159Z
-- updated_at: 2026-06-26T11:18:08.615Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- parameters: select_start_date, select_end_date
SELECT 
    a.client_id,
    DATE(a.exchange_order_creation_time) AS days,
     b.brokerage,
    COUNT(DISTINCT a.exch_order_no) AS orders,
    

    -- FO segment
    COUNT(DISTINCT CASE 
        WHEN a.segment = 'D' 
        THEN a.exch_order_no 
    END) AS fo_orders,

    -- EQ segment
    COUNT(DISTINCT CASE 
        WHEN a.segment = 'E'  and product not in ('F')
        THEN a.exch_order_no 
    END ) AS eq_orders,

    -- MTF segment
    COUNT(DISTINCT CASE 
        WHEN a.segment = 'E' 
         AND a.product = 'F' 
        THEN a.exch_order_no 
    END) AS mtf_orders

FROM eq_summary.order_summary a
LEFT JOIN analytics_team.user_wise_brokerage_daily b
    ON a.client_id = b.user_id
   AND DATE(a.exchange_order_creation_time) = b.order_date

WHERE DATE(a.exchange_order_creation_time) BETWEEN '{{select_start_date}}'
                                                AND '{{select_end_date}}'
                                                AND a.traded_qty > 0

GROUP BY 
    1,2,3
