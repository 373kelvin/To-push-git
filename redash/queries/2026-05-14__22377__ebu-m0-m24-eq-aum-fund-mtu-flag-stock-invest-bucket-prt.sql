-- Redash query export
-- id: 22377
-- name: EBU M0-M24 , (EQ_aum , fund , MTU ) flag , Stock invest bucket (PRT )
-- created_at: 2026-05-11T12:18:07.753Z
-- updated_at: 2026-05-14T07:31:03.109Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- parameters: start_date, end_date
WITH latest_funds AS (
    SELECT 
        b.user_id::varchar,
      
       
        a.vdt_running_bal AS funds
    FROM (
        SELECT ucc, vdt_running_bal
        FROM (
            SELECT 
                ucc, 
                vdt_running_bal,
                ROW_NUMBER() OVER (
                    PARTITION BY ucc 
                    ORDER BY vdt DESC, sno DESC
                ) AS rn
            FROM dbo.ledger_staging_new
            WHERE vdt_running_bal ~ '^-?[0-9]+(\.[0-9]+)?$'
        ) t
        WHERE rn = 1
    ) a
    LEFT JOIN mf_paytmmoney.user_onboarding_details b 
        ON a.ucc = b.equity_ucc
),

last_trade AS (
    SELECT 
        user_id::varchar AS user_id,
        MAX(order_date)::date AS last_trade_date
    FROM analytics_team.user_wise_orders_daily_v2
    WHERE total_orders > 0
    GROUP BY 1
)



SELECT 
    distinct u.user_id::varchar,
      eq_orders,
      COALESCE(fo_orders,0) as fo_orders,
        COALESCE(mtf_orders_90d, 0) + COALESCE(mtf_orders_after_90d, 0) AS mtf_orders,
        
--     CASE
--     WHEN COALESCE(eq_orders,0) = 0
--      AND COALESCE(fo_orders,0) = 0
--      AND (COALESCE(mtf_orders_90d,0) + COALESCE(mtf_orders_after_90d,0)) = 0
--         THEN 'NO_ORDERS'

--     /* 1st Priority = FNO */
--     WHEN COALESCE(fo_orders,0) >= (COALESCE(mtf_orders_90d,0) + COALESCE(mtf_orders_after_90d,0))
--      AND COALESCE(fo_orders,0) >= COALESCE(eq_orders,0)
--         THEN 'FNO'

--     /* 2nd Priority = MTF */
--     WHEN (COALESCE(mtf_orders_90d,0) + COALESCE(mtf_orders_after_90d,0)) >= COALESCE(eq_orders,0)
--         THEN 'MTF'

--     /* 3rd Priority = EQ */
--     ELSE 'EQ'
-- END AS product_bucket   ,


CASE
    WHEN COALESCE(fo_orders,0) > 0 THEN 'FNO'
    WHEN (COALESCE(mtf_orders_90d,0) + COALESCE(mtf_orders_after_90d,0)) > 0 THEN 'MTF'
    WHEN COALESCE(eq_orders,0) > 0 THEN 'EQ'
    ELSE 'NO_ORDERS'
END AS product_bucket,
        
        
        
    CASE 
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 0  THEN 'M0'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 1  THEN 'M1'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 2  THEN 'M2'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 3  THEN 'M3'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 4  THEN 'M4'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 5  THEN 'M5'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 6  THEN 'M6'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 7  THEN 'M7'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 8  THEN 'M8'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 9  THEN 'M9'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 10 THEN 'M10'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 11 THEN 'M11'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 12 THEN 'M12'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) BETWEEN 13 AND 24 THEN 'M13-24'
        ELSE 'M24+'
    END AS tenure,
   -- u.eq_aum,
    CASE WHEN u.eq_aum::FLOAT > 0 THEN 'YES' ELSE 'NO' END AS eq_aum_flag,
   -- u.cltv,
    CASE 
        WHEN u.cltv::FLOAT < 50                                THEN '<50'
        WHEN u.cltv::FLOAT >= 50  AND u.cltv::FLOAT < 200     THEN '50-200'
        WHEN u.cltv::FLOAT >= 200 AND u.cltv::FLOAT < 1000    THEN '200-1K'
        WHEN u.cltv::FLOAT >= 1000                             THEN '>1K'
        ELSE 'Unknown'
    END AS stock_inv_bucket,
    --f.funds,
    CASE WHEN f.funds::FLOAT > 0 THEN 'YES' ELSE 'NO' END AS funds_flag,
    CASE 
    WHEN DATE_TRUNC('month', lt.last_trade_date) = DATE_TRUNC('month', CURRENT_DATE)
    THEN 'MTU'
    ELSE 'NON-MTU'
END AS mtu_flag,
last_visited_date

    
FROM analytics_team.ever_traded_users_behavoiour4 u
LEFT JOIN latest_funds f
    ON u.user_id::varchar = f.user_id::varchar
LEFT JOIN last_trade lt
    ON u.user_id::varchar = lt.user_id
    
WHERE u.last_visited_date BETWEEN '{{start_date}}' AND '{{end_date}}'
 --where tenure in ('M0','M1','M2','M3','M4','M5','M6','M7','M8','M9')
 -- where tenure in ('M10','M11','M12')
   --where tenure in ('M13-24')
