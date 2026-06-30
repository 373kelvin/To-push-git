-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-tbl_au_t5_kpi_monthly
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-tbl_au_t5_kpi_monthly
-- fetched_at: 2026-06-30 04:27:32
--
-- https://redash-mf.paytmmoney.com/queries/22111/source#24480   BY VIKASH

--  CREATE TABLE analytics_team.tbl_au_t5_kpi_monthly AS

truncate table analytics_team.tbl_au_t5_kpi_monthly;

insert into analytics_team.tbl_au_t5_kpi_monthly 

WITH date_bounds AS (
    SELECT 
        DATE_TRUNC('month', DATEADD(month, -12, CURRENT_DATE)) AS start_date
),
base AS (
    SELECT 
        DATE_TRUNC('month', good_till_days_date)::date AS month,
        good_till_days_date::date AS trade_date,
        client_id,
        exch_order_no,
        traded_qty,
        avg_traded_price,
        txn_type
    FROM eq_summary.ORDER_SUMMARY
    WHERE product = 'T'
      AND traded_qty > 0
      AND exch_order_no != 0
      AND good_till_days_date >= (SELECT start_date FROM date_bounds)
),
month_spine AS (
    SELECT DISTINCT month FROM base
),
activity_cte AS (
    SELECT
        month,
        COUNT(DISTINCT client_id) AS mtu,
        COUNT(DISTINCT exch_order_no) AS total_orders,
        COUNT(DISTINCT CASE WHEN txn_type='B' THEN exch_order_no END) AS buy_orders,
        COUNT(DISTINCT CASE WHEN txn_type='S' THEN exch_order_no END) AS sell_orders,
        SUM(traded_qty * avg_traded_price) AS turnover,
        SUM(CASE WHEN txn_type='B' THEN traded_qty * avg_traded_price END) AS buy_turnover,
        SUM(CASE WHEN txn_type='S' THEN traded_qty * avg_traded_price END) AS sell_turnover
    FROM base
    GROUP BY 1
),
repeat_users_cte AS (
    SELECT month, COUNT(*) AS repeat_users
    FROM (
        SELECT month, client_id
        FROM base
        GROUP BY 1,2
        HAVING COUNT(DISTINCT exch_order_no) > 1
    ) t
    GROUP BY 1
),
first_time_users AS (
    SELECT 
        DATE_TRUNC('month', first_order_date)::date AS month,
        COUNT(DISTINCT client_id) AS new_users
    FROM (
        SELECT 
            client_id,
            MIN(good_till_days_date) AS first_order_date
        FROM eq_summary.ORDER_SUMMARY
        WHERE product = 'T'
          AND traded_qty > 0
          AND exch_order_no != 0
        GROUP BY 1
    ) t
    WHERE first_order_date >= (SELECT start_date FROM date_bounds)
    GROUP BY 1
),
brokerage_base AS (
    SELECT 
        DATE_TRUNC('month', a.good_till_days_date)::date AS month,
        a.client_id::varchar AS user_id,
        a.exch_order_no
    FROM eq_summary.ORDER_SUMMARY a
    WHERE product = 'T'
      AND traded_qty > 0
      AND exch_order_no != 0
      AND good_till_days_date >= (SELECT start_date FROM date_bounds)
),
brokerage_map AS (
    SELECT 
        vct.exchange_order_no,
        uod.user_id,
        SUM(vct.brokerage) AS brokerage
    FROM dbo.vw_cls_trade vct
    LEFT JOIN mf_paytmmoney.user_onboarding_details uod
        ON vct.ucc = uod.equity_ucc
    GROUP BY 1,2
),
brokerage_cte AS (
    SELECT 
        b.month,
        SUM(COALESCE(m.brokerage,0)) AS brokerage
    FROM brokerage_base b
    LEFT JOIN brokerage_map m
        ON b.exch_order_no = m.exchange_order_no
       AND b.user_id = m.user_id
    GROUP BY 1
),
t5_ucc_set AS (
    SELECT DISTINCT uod.equity_ucc AS party_code
    FROM eq_summary.order_summary os
    LEFT JOIN mf_paytmmoney.user_onboarding_details uod
        ON os.client_id::varchar = uod.user_id
    WHERE os.product = 'T'
      AND os.traded_qty > 0
),
interest_funded_cte AS (
    SELECT
        DATE_TRUNC('month', dpc_date)::date AS month,
        SUM(dpc_charges) AS interest,
        SUM(dpc_charges) * 365 / 0.18 AS funded_amount
    FROM analytics_team.user_dpc_charges_history
    WHERE party_code IN (SELECT party_code FROM t5_ucc_set)
      AND dpc_date >= (SELECT start_date FROM date_bounds)
    GROUP BY 1
),
user_last_trade AS (
    SELECT 
        client_id,
        MAX(good_till_days_date::date) AS last_trade_day
    FROM eq_summary.ORDER_SUMMARY
    WHERE product = 'T'
      AND traded_qty > 0
      AND exch_order_no != 0
    GROUP BY 1
),
month_end AS (
    SELECT 
        month,
        DATEADD(day, -1, DATEADD(month, 1, month)) AS month_end_day
    FROM month_spine
),
no_activity_30d AS (
    SELECT 
        me.month,
        COUNT(*) AS users_inactive_30d
    FROM month_end me
    JOIN user_last_trade u
      ON u.last_trade_day < DATEADD(day, -30, me.month_end_day)
    GROUP BY 1
)
SELECT
    ms.month,

    COALESCE(a.mtu,0) AS t5_ordering_users,
    COALESCE(f.new_users,0) AS t5_first_trade_users,
    COALESCE(r.repeat_users,0) AS t5_repeat_users,

    COALESCE(a.total_orders,0) AS t5_total_orders,
    COALESCE(a.buy_orders,0) AS t5_buy_orders,
    COALESCE(a.sell_orders,0) AS t5_sell_orders,

    COALESCE(a.turnover,0) AS t5_turnover,
    COALESCE(a.buy_turnover,0) AS t5_buy_turnover,
    COALESCE(a.sell_turnover,0) AS t5_sell_turnover,

    COALESCE(b.brokerage,0) AS t5_brokerage,
    COALESCE(ifc.interest,0) AS t5_interest_earned,
    COALESCE(ifc.funded_amount,0) AS t5_funded_amount,

    NULL::numeric AS t5_book_size,

    CASE WHEN a.mtu = 0 THEN NULL ELSE a.total_orders::numeric / a.mtu END AS t5_orders_per_user,
    CASE WHEN a.total_orders = 0 THEN NULL ELSE a.turnover::numeric / a.total_orders END AS t5_avg_ticket_size,
    CASE WHEN a.mtu = 0 THEN NULL ELSE b.brokerage::numeric / a.mtu END AS t5_arpu,

    COALESCE(na.users_inactive_30d,0) AS t5_no_activity_30d

FROM month_spine ms
LEFT JOIN activity_cte a ON ms.month = a.month
LEFT JOIN repeat_users_cte r ON ms.month = r.month
LEFT JOIN first_time_users f ON ms.month = f.month
LEFT JOIN brokerage_cte b ON ms.month = b.month
LEFT JOIN interest_funded_cte ifc ON ms.month = ifc.month
LEFT JOIN no_activity_30d na ON ms.month = na.month

ORDER BY ms.month DESC;
