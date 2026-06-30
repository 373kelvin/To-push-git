-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-tbl_au_mtf_kpi_daily
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-tbl_au_mtf_kpi_daily
-- fetched_at: 2026-06-30 04:26:53
--
-- drop table analytics_team.tbl_au_mtf_kpi_daily;

-- CREATE TABLE analytics_team.tbl_au_mtf_kpi_daily AS
-- (

truncate table analytics_team.tbl_au_mtf_kpi_daily;

insert into analytics_team.tbl_au_mtf_kpi_daily 

WITH RECURSIVE date_series(day) AS (

    -- Anchor (DATE)
    SELECT MIN(dt)::date
    FROM (
        SELECT DATE(good_till_days_date) dt
        FROM eq_summary.ORDER_SUMMARY
        WHERE product_name = 'MTF'
          AND traded_qty > 0
          AND exch_order_no != 0

        UNION ALL

        SELECT DATE(created_at)
        FROM mf_paytmmoney.ir_users
        WHERE sub_product = 'MTF' AND status = 'ACTIVE'
    ) t

    UNION ALL

    -- Recursive (FORCED DATE)
    SELECT (day + INTERVAL '1 day')::date
    FROM date_series
    WHERE day < (
        SELECT MAX(dt)::date
        FROM (
            SELECT DATE(good_till_days_date) dt
            FROM eq_summary.ORDER_SUMMARY
            WHERE product_name = 'MTF'
              AND traded_qty > 0
              AND exch_order_no != 0

            UNION ALL

            SELECT DATE(created_at)
            FROM mf_paytmmoney.ir_users
            WHERE sub_product = 'MTF' AND status = 'ACTIVE'
        ) t
    )
),

date_base AS (
    SELECT day FROM date_series
),

mtf_orders AS (
    SELECT 
        a.client_id::varchar AS user_id,
        a.exch_order_no,
        a.txn_type,
        a.traded_qty,
        a.avg_traded_price,
        DATE(a.good_till_days_date) AS day
    FROM eq_summary.ORDER_SUMMARY a
    WHERE a.product_name = 'MTF'
      AND a.traded_qty > 0
      AND a.exch_order_no != 0
),

mtf_brokerage AS (
    SELECT 
        DATE(order_date) AS day,
        SUM(mtf_brokerage) AS brokerage
    FROM analytics_team.user_wise_brokerage_daily_v2
    GROUP BY 1
),

mtf_ir_base AS (
    SELECT  
        DATE(created_at) AS day,
        COUNT(DISTINCT user_id) AS mtf_ir_users
    FROM mf_paytmmoney.ir_users 
    WHERE sub_product = 'MTF' 
      AND status = 'ACTIVE'
    GROUP BY 1
),

first_trade_split AS (
    WITH first_mtf AS (
        SELECT client_id::varchar AS user_id,
               MIN(DATE(good_till_days_date)) AS first_mtf_date
        FROM eq_summary.order_summary
        WHERE traded_qty > 0 AND product_name = 'MTF'
        GROUP BY 1
    ),
    eq_trades AS (
        SELECT client_id::varchar AS user_id,
               MIN(DATE(good_till_days_date)) AS first_eq_date
        FROM eq_summary.order_summary
        WHERE traded_qty > 0 AND product_name <> 'MTF'
        GROUP BY 1
    )
    SELECT 
        f.user_id,
        f.first_mtf_date AS day,
        CASE 
            WHEN e.first_eq_date IS NOT NULL 
                 AND f.first_mtf_date > e.first_eq_date THEN 'post_eq'
            ELSE 'no_eq_or_same_day'
        END AS eq_flag
    FROM first_mtf f
    LEFT JOIN eq_trades e ON f.user_id = e.user_id
),

mtf_trading AS (
    SELECT 
        day,
        COUNT(DISTINCT user_id) AS mtf_traders,
        COUNT(DISTINCT exch_order_no) AS total_trades,
        SUM(traded_qty * avg_traded_price) AS turnover
    FROM mtf_orders
    GROUP BY 1
),

repeat_users AS (
    SELECT 
        day,
        COUNT(DISTINCT user_id) AS repeat_users
    FROM (
        SELECT user_id, day, COUNT(DISTINCT exch_order_no) AS trades
        FROM mtf_orders
        GROUP BY 1,2
    ) t
    WHERE trades > 1
    GROUP BY 1
),

funded_latest AS (
    SELECT
        u.user_id::varchar AS user_id,
        DATE(f.sauda_date) AS day,
        (f.mtfledbal * -1) AS funded_amount,
        ROW_NUMBER() OVER (
            PARTITION BY u.user_id, DATE(f.sauda_date)
            ORDER BY f.sauda_date DESC, f.sno DESC
        ) AS rnk
    FROM dbo.tbl_mtf_data f
    LEFT JOIN mf_paytmmoney.user_onboarding_details u 
        ON f.party_code = u.equity_ucc
    WHERE u.user_id IS NOT NULL
),

funded_book AS (
    SELECT 
        day,
        SUM(funded_amount) AS book_size
    FROM funded_latest
    WHERE rnk = 1
    GROUP BY 1
),

interest AS (
    SELECT 
        DATE(dpc_date) AS day,
        SUM(interest_charges) AS interest
    FROM dbo.STAGING_ACCRUAL_CHARGES_MTF
    GROUP BY 1
)

SELECT 
    d.day,

    ir.mtf_ir_users,

    COUNT(DISTINCT f.user_id) AS mtf_first_users,
    COUNT(DISTINCT CASE WHEN f.eq_flag = 'post_eq' THEN f.user_id END) AS mtf_post_eq_users,
    COUNT(DISTINCT CASE WHEN f.eq_flag = 'no_eq_or_same_day' THEN f.user_id END) AS mtf_no_eq_users,

    t.mtf_traders,
    r.repeat_users,

    ROUND(t.total_trades / 1000.0, 2) AS mtf_total_trades_k,
    ROUND(t.total_trades * 1.0 / NULLIF(t.mtf_traders,0), 2) AS mtf_trades_per_user,
    ROUND(t.turnover / 10000000.0, 2) AS mtf_turnover_cr,
    ROUND((t.turnover / NULLIF(t.total_trades,0)) / 1000.0, 2) AS mtf_avg_ticket_size_k,
    ROUND(fb.book_size / 10000000.0, 2) AS mtf_book_size_cr,

    mb.brokerage,
    mb.brokerage / NULLIF(t.mtf_traders,0) AS mtf_arpu

FROM date_base d
LEFT JOIN mtf_trading t ON d.day = t.day
LEFT JOIN mtf_ir_base ir ON d.day = ir.day
LEFT JOIN first_trade_split f ON d.day = f.day
LEFT JOIN repeat_users r ON d.day = r.day
LEFT JOIN funded_book fb ON d.day = fb.day
LEFT JOIN interest i ON d.day = i.day
LEFT JOIN mtf_brokerage mb ON d.day = mb.day

GROUP BY 
    d.day, ir.mtf_ir_users, t.mtf_traders, t.total_trades,
    t.turnover, fb.book_size, i.interest, r.repeat_users, mb.brokerage

ORDER BY d.day DESC;
