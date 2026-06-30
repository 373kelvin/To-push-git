-- Redash query export
-- id: 22513
-- name: EBU (ETF_aum , fund , MTU ) flag , Stock invest bucket (PRT )
-- created_at: 2026-05-15T11:24:30.206Z
-- updated_at: 2026-05-15T11:37:42.633Z
-- tags: (none)
-- categories: mtf, mf, eq_trading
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
),

-- NEW: ETF AUM per user
etf_aum AS (
    SELECT 
        user_id::varchar AS user_id,
        SUM(COALESCE(holding_quantity, 0) * COALESCE(close_price, 0)) AS etf_aum
    FROM analytics_team.rms_client_security_limit_master
    WHERE isin LIKE 'INF%'
      AND holding_quantity > 0
    GROUP BY 1
),

-- NEW: ETF orders per user
etf_orders AS (
    SELECT 
        client_id::varchar AS user_id,
        COUNT(DISTINCT exch_order_no) AS etf_orders
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ETF'
      AND traded_qty > 0
    GROUP BY 1
)


SELECT 
    DISTINCT u.user_id::varchar,
    COALESCE(eo.etf_orders,0) as etf_orders  ,                                                        -- replaced eq_orders
    COALESCE(fo_orders, 0)                                          AS fo_orders,
    COALESCE(mtf_orders_90d, 0) + COALESCE(mtf_orders_after_90d, 0) AS mtf_orders,

    -- CASE
    --     WHEN COALESCE(fo_orders, 0) > 0                                                         THEN 'FNO'
    --     WHEN (COALESCE(mtf_orders_90d, 0) + COALESCE(mtf_orders_after_90d, 0)) > 0             THEN 'MTF'
    --     WHEN COALESCE(eo.etf_orders, 0) > 0                                                     THEN 'ETF'  -- replaced EQ → ETF
    --     ELSE 'NO_ORDERS'
    -- END AS product_bucket,

    CASE 
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 0   THEN 'M0'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 1   THEN 'M1'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 2   THEN 'M2'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 3   THEN 'M3'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 4   THEN 'M4'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 5   THEN 'M5'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 6   THEN 'M6'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 7   THEN 'M7'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 8   THEN 'M8'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 9   THEN 'M9'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 10  THEN 'M10'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 11  THEN 'M11'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) = 12  THEN 'M12'
        WHEN DATEDIFF('month', DATE_TRUNC('month', u.first_trade_date), DATE_TRUNC('month', CURRENT_DATE)) BETWEEN 13 AND 24 THEN 'M13-24'
        ELSE 'M24+'
    END AS tenure,

    CASE WHEN ea.etf_aum > 0 THEN 'YES' ELSE 'NO' END AS etf_aum_flag,    -- replaced eq_aum_flag

    CASE 
        WHEN u.cltv::FLOAT < 50                                 THEN '<50'
        WHEN u.cltv::FLOAT >= 50  AND u.cltv::FLOAT < 200      THEN '50-200'
        WHEN u.cltv::FLOAT >= 200 AND u.cltv::FLOAT < 1000     THEN '200-1K'
        WHEN u.cltv::FLOAT >= 1000                              THEN '>1K'
        ELSE 'Unknown'
    END AS stock_inv_bucket,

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
LEFT JOIN etf_aum ea                                                        -- NEW join
    ON u.user_id::varchar = ea.user_id
LEFT JOIN etf_orders eo                                                     -- NEW join
    ON u.user_id::varchar = eo.user_id

WHERE u.last_visited_date BETWEEN '{{start_date}}' AND '{{end_date}}'
