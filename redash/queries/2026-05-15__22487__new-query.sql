-- Redash query export
-- id: 22487
-- name: New Query
-- created_at: 2026-05-15T06:16:32.170Z
-- updated_at: 2026-05-15T06:16:32.170Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
    brokerage_type,
    
    COUNT(DISTINCT CASE WHEN brokerage_amount > 0 THEN user_id END) AS user_count,
    
    SUM(brokerage_amount) AS total_brokerage

FROM (

    SELECT 
        user_id,
        'fno_brokerage' AS brokerage_type,
        SUM(fno_brokerage) AS brokerage_amount
    FROM analytics_team.user_wise_brokerage_daily_v2
    WHERE order_date BETWEEN '2026-03-01' AND '2026-03-31'
    GROUP BY 1

    UNION ALL

    SELECT 
        user_id,
        'eq_brokerage',
        SUM(eq_brokerage)
    FROM analytics_team.user_wise_brokerage_daily_v2
    WHERE order_date BETWEEN '2026-03-01' AND '2026-03-31'
    GROUP BY 1

    UNION ALL

    SELECT 
        user_id,
        'mtf_brokerage',
        SUM(mtf_brokerage)
    FROM analytics_team.user_wise_brokerage_daily_v2
    WHERE order_date BETWEEN '2026-03-01' AND '2026-03-31'
    GROUP BY 1

    UNION ALL

    SELECT 
        user_id,
        'mtf_interest',
        SUM(mtf_interest)
    FROM analytics_team.user_wise_brokerage_daily_v2
    WHERE order_date BETWEEN '2026-03-01' AND '2026-03-31'
    GROUP BY 1

    UNION ALL

    SELECT 
        user_id,
        'etf_brokerage',
        SUM(etf_brokerage)
    FROM analytics_team.user_wise_brokerage_daily_v2
    WHERE order_date BETWEEN '2026-03-01' AND '2026-03-31'
    GROUP BY 1

    UNION ALL

    SELECT 
        user_id,
        'int_brokerage',
        SUM(int_brokerage)
    FROM analytics_team.user_wise_brokerage_daily_v2
    WHERE order_date BETWEEN '2026-03-01' AND '2026-03-31'
    GROUP BY 1

    UNION ALL

    SELECT 
        user_id,
        't5_brokerage',
        SUM(t5_brokerage)
    FROM analytics_team.user_wise_brokerage_daily_v2
    WHERE order_date BETWEEN '2026-03-01' AND '2026-03-31'
    GROUP BY 1

) a

GROUP BY 1
ORDER BY total_brokerage DESC;
