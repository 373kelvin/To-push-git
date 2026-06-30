-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-tbl_au_eq_kpi_daily
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-tbl_au_eq_kpi_daily
-- fetched_at: 2026-06-30 04:26:28
--
-- https://redash-mf.paytmmoney.com/queries/21952/source

--  CREATE TABLE analytics_team.tbl_au_eq_kpi_daily AS

truncate table analytics_team.tbl_au_eq_kpi_daily;

insert into analytics_team.tbl_au_eq_kpi_daily 

WITH base AS (
    SELECT 
        order_date::date AS order_day,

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
        order_date::date AS order_day,

        -- Brokerage
        SUM(eq_brokerage) AS eq_brokerage,
        SUM(int_brokerage) AS intraday_brokerage,
        SUM(t5_brokerage) AS delivery_brokerage

    FROM analytics_team.user_wise_brokerage_daily_v2
    GROUP BY 1
),

final AS (
    SELECT 
        b.order_day,

        -- Users
        b.eq_users,
        b.intraday_users,
        b.delivery_users,

        -- Orders
        b.eq_orders,
        b.intraday_orders,
        b.delivery_orders,

        -- Brokerage
        br.eq_brokerage,
        br.intraday_brokerage,
        br.delivery_brokerage

    FROM base b
    LEFT JOIN brokerage br
        ON b.order_day = br.order_day
)

SELECT 
    order_day,

    -- Current Day Metrics
    eq_users,
    intraday_users,
    delivery_users,

    eq_orders,
    intraday_orders,
    delivery_orders,

    eq_brokerage,
    intraday_brokerage,
    delivery_brokerage,

    -- DOD %
    ROUND(
        100.0 * (eq_users - LAG(eq_users) OVER (ORDER BY order_day))
        / NULLIF(LAG(eq_users) OVER (ORDER BY order_day), 0),
        2
    ) AS eq_users_dod_pct,

    ROUND(
        100.0 * (eq_orders - LAG(eq_orders) OVER (ORDER BY order_day))
        / NULLIF(LAG(eq_orders) OVER (ORDER BY order_day), 0),
        2
    ) AS eq_orders_dod_pct,

    ROUND(
        100.0 * (eq_brokerage - LAG(eq_brokerage) OVER (ORDER BY order_day))
        / NULLIF(LAG(eq_brokerage) OVER (ORDER BY order_day), 0),
        2
    ) AS eq_brokerage_dod_pct

FROM final
ORDER BY order_day DESC;
