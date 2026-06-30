-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-tbl_au_mtf_kpi_monthly
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-tbl_au_mtf_kpi_monthly
-- fetched_at: 2026-06-30 04:27:20
--
-- CREATE TABLE analytics_team.tbl_au_mtf_kpi_monthly AS
-- (

truncate table analytics_team.tbl_au_mtf_kpi_monthly;

insert into analytics_team.tbl_au_mtf_kpi_monthly 

WITH mtf_orders AS (
    SELECT 
        a.client_id::varchar AS user_id,
        a.exch_order_no,
        a.txn_type,
        a.traded_qty,
        a.avg_traded_price,
        to_char(a.good_till_days_date, 'YYYY-MM') AS month
    FROM eq_summary.ORDER_SUMMARY a
    WHERE a.product_name = 'MTF'
      AND a.traded_qty > 0
      AND a.exch_order_no != 0
),

mtf_brokerage AS (
    SELECT 
        to_char(order_date, 'YYYY-MM') AS month,
        SUM(mtf_brokerage) AS brokerage
    FROM analytics_team.user_wise_brokerage_daily_v2
    GROUP BY 1
),

mtf_ir_base AS (
    SELECT  
        to_char(created_at, 'YYYY-MM') AS month,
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
        to_char(f.first_mtf_date, 'YYYY-MM') AS month,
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
        month,
        COUNT(DISTINCT user_id) AS mtf_traders,
        COUNT(DISTINCT exch_order_no) AS total_trades,
        SUM(traded_qty * avg_traded_price) AS turnover
    FROM mtf_orders
    GROUP BY 1
),

monthly_repeat AS (
    SELECT 
        month,
        COUNT(DISTINCT user_id) AS repeat_users
    FROM (
        SELECT user_id, month, COUNT(DISTINCT exch_order_no) AS trades
        FROM mtf_orders
        GROUP BY 1,2
    ) t
    WHERE trades > 1
    GROUP BY 1
),

funded_latest AS (
    SELECT
        u.user_id::varchar AS user_id,
        to_char(f.sauda_date, 'YYYY-MM') AS month,
        (f.mtfledbal * -1) AS funded_amount,
        ROW_NUMBER() OVER (
            PARTITION BY u.user_id, to_char(f.sauda_date, 'YYYY-MM')
            ORDER BY f.sauda_date DESC, f.sno DESC
        ) AS rnk
    FROM dbo.tbl_mtf_data f
    LEFT JOIN mf_paytmmoney.user_onboarding_details u 
        ON f.party_code = u.equity_ucc
    WHERE u.user_id IS NOT NULL
),

funded_book AS (
    SELECT 
        month,
        SUM(funded_amount) AS book_size
    FROM funded_latest
    WHERE rnk = 1
    GROUP BY 1
),

interest AS (
    SELECT 
        to_char(dpc_date, 'YYYY-MM') AS month,
        SUM(interest_charges) AS interest
    FROM dbo.STAGING_ACCRUAL_CHARGES_MTF
    GROUP BY 1
)

SELECT 
    t.month,

    ir.mtf_ir_users,

    COUNT(DISTINCT f.user_id) AS mtf_first_users,
    COUNT(DISTINCT CASE WHEN f.eq_flag = 'post_eq' THEN f.user_id END) AS mtf_post_eq_users,
    COUNT(DISTINCT CASE WHEN f.eq_flag = 'no_eq_or_same_day' THEN f.user_id END) AS mtf_no_eq_users,

    t.mtf_traders,
    mr.repeat_users,

    ROUND(t.total_trades / 1000.0, 2) AS mtf_total_trades_k,
    ROUND(t.total_trades * 1.0 / NULLIF(t.mtf_traders,0), 2) AS mtf_trades_per_user,
    ROUND(t.turnover / 10000000.0, 2) AS mtf_turnover_cr,
    ROUND((t.turnover / NULLIF(t.total_trades,0)) / 1000.0, 2) AS mtf_avg_ticket_size_k,
    ROUND(fb.book_size / 10000000.0, 2) AS mtf_book_size_cr,

    mb.brokerage,
    mb.brokerage / NULLIF(t.mtf_traders,0) AS mtf_arpu

FROM mtf_trading t
LEFT JOIN mtf_ir_base ir ON t.month = ir.month
LEFT JOIN first_trade_split f ON t.month = f.month
LEFT JOIN monthly_repeat mr ON t.month = mr.month
LEFT JOIN funded_book fb ON t.month = fb.month
LEFT JOIN interest i ON t.month = i.month
LEFT JOIN mtf_brokerage mb ON t.month = mb.month

GROUP BY 
    t.month, ir.mtf_ir_users, t.mtf_traders, t.total_trades,
    t.turnover, fb.book_size, i.interest, mr.repeat_users, mb.brokerage

ORDER BY t.month DESC
