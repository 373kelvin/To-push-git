-- Redash query export
-- id: 22488
-- name: New Query
-- created_at: 2026-05-15T06:16:35.311Z
-- updated_at: 2026-05-15T06:16:35.311Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
    order_type,
    
    COUNT(DISTINCT CASE WHEN order_count > 0 THEN user_id END) AS user_count,
    
    SUM(order_count) AS total_orders

FROM (

    SELECT 
        user_id,
        'eq_orders' AS order_type,
        SUM(eq_orders) AS order_count
    FROM analytics_team.user_wise_orders_daily_v2
    WHERE order_date BETWEEN '2026-03-01' AND '2026-03-31'
    GROUP BY 1

    UNION ALL

    SELECT 
        user_id,
        'fo_orders',
        SUM(fo_orders)
    FROM analytics_team.user_wise_orders_daily_v2
    WHERE order_date BETWEEN '2026-03-01' AND '2026-03-31'
    GROUP BY 1

    UNION ALL

    SELECT 
        user_id,
        'int_orders',
        SUM(int_orders)
    FROM analytics_team.user_wise_orders_daily_v2
    WHERE order_date BETWEEN '2026-03-01' AND '2026-03-31'
    GROUP BY 1

    UNION ALL

    SELECT 
        user_id,
        'mtf_orders',
        SUM(mtf_orders)
    FROM analytics_team.user_wise_orders_daily_v2
    WHERE order_date BETWEEN '2026-03-01' AND '2026-03-31'
    GROUP BY 1

    UNION ALL

    SELECT 
        user_id,
        'mtf_etf_orders',
        SUM(mtf_etf_orders)
    FROM analytics_team.user_wise_orders_daily_v2
    WHERE order_date BETWEEN '2026-03-01' AND '2026-03-31'
    GROUP BY 1

    UNION ALL

    SELECT 
        user_id,
        't5_orders',
        SUM(t5_orders)
    FROM analytics_team.user_wise_orders_daily_v2
    WHERE order_date BETWEEN '2026-03-01' AND '2026-03-31'
    GROUP BY 1

) a

GROUP BY 1
ORDER BY total_orders DESC;
