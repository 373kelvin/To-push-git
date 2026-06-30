-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-tbl_au_eq_kpi_monthly
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-tbl_au_eq_kpi_monthly
-- fetched_at: 2026-06-30 04:26:34
--
-- https://redash-mf.paytmmoney.com/queries/21953/source BY VIKASH

--  CREATE TABLE analytics_team.tbl_au_eq_kpi_monthly AS

truncate table analytics_team.tbl_au_eq_kpi_monthly;

insert into analytics_team.tbl_au_eq_kpi_monthly 

WITH orders AS (
    SELECT 
        DATE_TRUNC('month', order_date) AS month,
        
        -- Users
        COUNT(DISTINCT CASE WHEN eq_orders > 0 THEN user_id END) AS eq_users,
        COUNT(DISTINCT CASE WHEN int_orders > 0 THEN user_id END) AS intraday_users,
        COUNT(DISTINCT CASE WHEN t5_orders > 0 THEN user_id END) AS delivery_users,

        -- Orders
        SUM(eq_orders) AS eq_orders,
        SUM(int_orders) AS intraday_orders,
        SUM(t5_orders) AS delivery_orders

    FROM analytics_team.user_wise_orders_daily_v2
    GROUP BY 1
),

brokerage AS (
    SELECT 
        DATE_TRUNC('month', order_date) AS month,

        -- Brokerage
        SUM(eq_brokerage) AS eq_brokerage,
        SUM(int_brokerage) AS intraday_brokerage,
        SUM(t5_brokerage) AS delivery_brokerage

    FROM analytics_team.user_wise_brokerage_daily_v2
    GROUP BY 1
)

SELECT 
    o.month,

    -- Users
    o.eq_users,
    o.intraday_users,
    o.delivery_users,

    -- Orders
    o.eq_orders,
    o.intraday_orders,
    o.delivery_orders,

    -- Brokerage
    b.eq_brokerage,
    b.intraday_brokerage,
    b.delivery_brokerage

FROM orders o
LEFT JOIN brokerage b 
    ON o.month = b.month

ORDER BY o.month DESC;
